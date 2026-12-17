import '../../data/ble/generated/report.pb.dart' as pb;
import '../../domain/ethergallop_report.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/features/route/route_probe_logic.dart';

/// Owns ping and MTR commands, report matching, and route probe results.
class RouteProbeController extends ChangeNotifier {
  /// Creates a controller for the supplied client.
  RouteProbeController(this.client) {
    _lastRoute = client.report?.route;
    _lastConnection = client.report?.connection;
    _link = _lastConnection?.linkId;
    _wasConnected = connected;
    _lastError = client.errorMessage;
    client.addListener(_onClientChanged);
  }

  /// Client used to send probes and receive reports.
  final EtherGallopClient client;

  static const _historyLimit = 10;
  static const _reportPingLimit = 10000;

  final _pingStats = RouteProbeStats();
  final Map<int, RouteProbeStats> _mtrStats = {};
  final List<RoutePingResult> _pingHistory = [];
  final List<RoutePingResult> _pingReportHistory = [];
  bool _pingReportTruncated = false;

  bool _pingRunning = false;
  Timer? _pingInterval;
  bool _pingRequestPending = false;
  bool _pingResultReady = false;
  bool _stopPingAfterResult = false;
  bool _mtrRunning = false;
  String? _pingHost;
  String? _mtrHost;
  int? _previousRun;
  int? _mtrRun;
  int _generation = 0;
  int? _link;
  pb.Route? _lastRoute;
  pb.Connection? _lastConnection;
  bool _wasConnected = false;
  String? _lastError;
  bool _lost = false;
  bool _stopping = false;
  bool get canStopMtr => _mtrRunning && _mtrRun != null && !_stopping;
  bool get stopping => _stopping;
  String? error;

  int _lastMtrRound = -1;
  bool _disposed = false;

  /// True while the controller runs continuous ping.
  bool get pingRunning => _pingRunning;

  /// True when ping will stop after its in-flight result.
  bool get stopPingAfterResult => _stopPingAfterResult;

  /// True while the controller runs MTR.
  bool get mtrRunning => _mtrRunning;

  /// True when the client reports a probe that this controller does not own.
  bool get otherProbeActive =>
      client.report?.routeProbeActive == true && !_pingRunning && !_mtrRunning;

  /// True when the client has an active connection.
  bool get connected => client.status == DeviceStatus.connected;

  /// Ping summary statistics for the current run.
  RouteProbeStats get pingStats => _pingStats;

  /// Recent ping results for the route page.
  List<RoutePingResult> get pingHistory => _pingHistory;

  /// MTR statistics keyed by TTL.
  Map<int, RouteProbeStats> get mtrStats => _mtrStats;

  /// Host selected for the current ping run.
  String? get pingHost => _pingHost;

  /// Host selected for the current MTR run.
  String? get mtrHost => _mtrHost;

  /// Builds the route-probe portion of the CLI report, without its title.
  String get cliReport => buildRouteProbeCliReport(
    mtrStats: _mtrStats,
    mtrHost: _mtrHost,
    pingHistory: _pingReportHistory,
    pingHost: _pingHost,
    pingStats: _pingStats,
    pingReportTruncated: _pingReportTruncated,
    reportPingLimit: _reportPingLimit,
  );

  /// Starts continuous ping for [host] and clears prior ping results.
  Future<void> startPing(String host) async {
    if (!connected || _pingRunning || _mtrRunning || otherProbeActive) return;
    _pingRunning = true;
    _pingHost = host;
    _pingStats.clear();
    _pingHistory.clear();
    _pingReportHistory.clear();
    _pingReportTruncated = false;
    _previousRun = client.report?.route?.runId;
    _link = client.report?.connection?.linkId;
    error = null;
    _notifyListeners();
    await _sendPing();
  }

  /// Stops ping after the current request returns its report.
  void stopPing() {
    _stopPingAfterResult = true;
    _advancePing();
    _notifyListeners();
  }

  /// Starts MTR for [host] and clears prior hop results.
  Future<void> startMtr(String host) async {
    if (!connected || _pingRunning || _mtrRunning || otherProbeActive) return;
    _mtrRunning = true;
    _stopping = false;
    _previousRun = client.report?.route?.runId;
    _mtrRun = null;
    _link = client.report?.connection?.linkId;
    error = null;
    final generation = ++_generation;
    _mtrHost = host;
    _mtrStats.clear();
    _lastMtrRound = -1;
    _notifyListeners();
    final accepted = await client.startMtr(host);
    if (_disposed || accepted || generation != _generation) return;
    _mtrRunning = false;
    _notifyListeners();
  }

  /// The tester may deliver a final round after acknowledging Stop.
  Future<void> stopMtr() async {
    if (!canStopMtr) return;
    final generation = _generation;
    _stopping = true;
    _notifyListeners();
    final accepted = await client.stopRouteProbe();
    if (_disposed || generation != _generation || accepted) return;
    _stopping = false;
    _notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pingInterval?.cancel();
    client.removeListener(_onClientChanged);
    super.dispose();
  }

  void _onClientChanged() {
    final report = client.report;
    final route = report?.route;
    final link = report?.connection?.linkId;
    final lost = report?.unavailable.contains(7) == true;
    if (_lastError == client.errorMessage &&
        _wasConnected == connected &&
        identical(_lastConnection, report?.connection) &&
        identical(route, _lastRoute) &&
        lost == _lost) {
      return;
    }
    _wasConnected = connected;
    _lastError = client.errorMessage;
    _lastConnection = report?.connection;
    _lost = lost;
    if (!connected ||
        link != _link ||
        lost ||
        (_lastRoute != null && route == null)) {
      _generation++;
      _pingInterval?.cancel();
      _pingRunning = _pingRequestPending = _pingResultReady =
          _stopPingAfterResult = _mtrRunning = _stopping = false;
      _pingStats.clear();
      _pingHistory.clear();
      _pingReportHistory.clear();
      _mtrStats.clear();
      _mtrHost = _pingHost = null;
      error = lost ? 'Route results unavailable.' : null;
    }
    _link = link;
    if (route != null &&
        !identical(route, _lastRoute) &&
        route.runId != _previousRun) {
      final target = observedText(route.target);
      if (_pingRunning &&
          !_pingResultReady &&
          route.mode == pb.Route_Mode.PING &&
          target == _pingHost &&
          !route.active) {
        _previousRun = route.runId;
        _recordPingResult(route);
        _pingResultReady = true;
      }
      if (_mtrRunning &&
          route.mode == pb.Route_Mode.MTR &&
          target == _mtrHost) {
        _mtrRun ??= route.runId;
        if (_mtrRun == route.runId) {
          if (route.round > 0 &&
              route.round > _lastMtrRound &&
              route.hops.isNotEmpty) {
            _lastMtrRound = route.round;
            _recordMtrRound(route);
          }
          if (!route.active) _mtrRunning = _stopping = false;
          if (route.errorCode != 0) error = 'MTR error ${route.errorCode}';
        }
      }
    }
    _lastRoute = route;
    _advancePing();
    _notifyListeners();
  }

  void _recordPingResult(pb.Route route) {
    final hop = route.hops.firstOrNull;
    final success = hop?.status == pb.Hop_Status.ECHO_REPLY;
    final rtt = success ? hop!.rttMs : null;
    final code = route.errorCode != 0 ? route.errorCode : hop?.errorCode ?? 0;
    _pingStats.record(rtt);
    _pingHistory.insert(
      0,
      RoutePingResult(
        number: _pingStats.sent,
        time: DateTime.now(),
        status: success
            ? 'Reply'
            : _pingStatus(hop?.status) + (code == 0 ? '' : ' ($code)'),
        responder: hop?.responder ?? '',
        rttMs: rtt,
      ),
    );
    if (_pingReportHistory.length < _reportPingLimit) {
      _pingReportHistory.add(_pingHistory.first);
    } else {
      _pingReportTruncated = true;
    }
    if (_pingHistory.length > _historyLimit) {
      _pingHistory.removeRange(_historyLimit, _pingHistory.length);
    }
  }

  void _recordMtrRound(pb.Route route) {
    final seen = <int>{};
    for (final hop in route.hops) {
      if (hop.ttl < 1 || hop.ttl > 30 || !seen.add(hop.ttl)) continue;
      final reply = const {
        pb.Hop_Status.ECHO_REPLY,
        pb.Hop_Status.TTL_EXCEEDED,
        pb.Hop_Status.DESTINATION_UNREACHABLE,
        pb.Hop_Status.ICMP_ERROR,
      }.contains(hop.status);
      final stats = _mtrStats.putIfAbsent(hop.ttl, RouteProbeStats.new);
      stats.record(reply ? hop.rttMs : null);
      if (hop.responder.isNotEmpty) stats.responder = hop.responder;
      if (hop.errorCode != 0) error = 'Hop ${hop.ttl} error ${hop.errorCode}';
    }
  }

  void _advancePing() {
    if (!_pingResultReady || _pingRequestPending || !_pingRunning) return;
    if (!_stopPingAfterResult && _pingInterval?.isActive == true) return;
    _pingResultReady = false;
    if (_stopPingAfterResult) {
      _pingInterval?.cancel();
      _stopPingAfterResult = false;
      _pingRunning = false;
      return;
    }
    unawaited(_sendPing());
  }

  Future<void> _sendPing() async {
    if (!_pingRunning || _pingRequestPending || _pingHost == null) return;
    _pingRequestPending = true;
    final generation = ++_generation;
    _pingInterval = Timer(const Duration(milliseconds: 500), _advancePing);
    final accepted = await client.ping(_pingHost!);
    if (_disposed || generation != _generation) return;
    _pingRequestPending = false;
    if (!accepted) {
      _pingInterval?.cancel();
      _pingRunning = false;
      _pingResultReady = false;
      _stopPingAfterResult = false;
      _notifyListeners();
      return;
    }
    _advancePing();
    _notifyListeners();
  }

  void _notifyListeners() {
    if (!_disposed) notifyListeners();
  }
}

String _pingStatus(pb.Hop_Status? status) => switch (status) {
  pb.Hop_Status.TIMEOUT => 'Request timed out',
  pb.Hop_Status.TTL_EXCEEDED => 'TTL exceeded',
  pb.Hop_Status.DESTINATION_UNREACHABLE => 'Destination unreachable',
  pb.Hop_Status.RESOLVE_ERROR => 'DNS resolution failed',
  pb.Hop_Status.SEND_ERROR => 'Probe send failed',
  pb.Hop_Status.ICMP_ERROR => 'ICMP error',
  _ => 'No reply',
};
