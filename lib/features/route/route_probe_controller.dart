import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/features/route/route_probe_logic.dart';

/// Owns ping and MTR commands, report matching, and route probe results.
class RouteProbeController extends ChangeNotifier {
  /// Creates a controller for the supplied client.
  RouteProbeController(this.client) {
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
  bool _pingRequestPending = false;
  bool _pingResultReady = false;
  bool _stopPingAfterResult = false;
  bool _mtrRunning = false;
  String? _pingHost;
  String? _mtrHost;
  int? _lastPingRevision;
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
    _pingRunning = true;
    _pingHost = host;
    _pingStats.clear();
    _pingHistory.clear();
    _pingReportHistory.clear();
    _pingReportTruncated = false;
    _lastPingRevision = client.report?.revision;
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
    _mtrRunning = true;
    _mtrHost = host;
    _mtrStats.clear();
    _lastMtrRound = -1;
    _notifyListeners();
    final accepted = await client.startMtr(host);
    if (_disposed || accepted) return;
    _mtrRunning = false;
    _notifyListeners();
  }

  /// Stops MTR when the client accepts the stop command.
  Future<void> stopMtr() async {
    if (await client.stopRouteProbe() && !_disposed) {
      _mtrRunning = false;
      _notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    client.removeListener(_onClientChanged);
    super.dispose();
  }

  void _onClientChanged() {
    if (!connected) {
      _pingRunning = false;
      _pingRequestPending = false;
      _pingResultReady = false;
      _stopPingAfterResult = false;
      _mtrRunning = false;
    }
    final report = client.report;
    if (report != null) {
      final routeProbe = report.section('routeProbe');
      // Accept one completed report per revision for the selected target.
      if (_pingRunning &&
          routeProbe?['mode'] == 'ping' &&
          routeProbe?['target'] == _pingHost &&
          routeProbe?['active'] != true &&
          _isNewRevision(report.revision, _lastPingRevision)) {
        _lastPingRevision = report.revision;
        _recordPingResult(routeProbe);
        _pingResultReady = true;
      }

      final round = routeProbe?['round'];
      // Count each increasing round once, even if the client repeats it.
      if (_mtrRunning &&
          routeProbe?['mode'] == 'mtr' &&
          routeProbe?['target'] == _mtrHost &&
          round is int &&
          round > _lastMtrRound) {
        _lastMtrRound = round;
        _recordMtrRound(routeProbe);
      }
    }
    _advancePing();
    _notifyListeners();
  }

  void _recordPingResult(Map<String, dynamic>? routeProbe) {
    final hops = routeProbe?['hops'];
    final hop = hops is List && hops.isNotEmpty && hops.first is Map
        ? Map<String, dynamic>.from(hops.first as Map)
        : const <String, dynamic>{};
    final success = hop['status'] == 'echoReply';
    final rtt = success && hop['rttMs'] is num
        ? (hop['rttMs'] as num).toDouble()
        : null;
    _pingStats.record(rtt);
    _pingHistory.insert(
      0,
      RoutePingResult(
        number: _pingStats.sent,
        time: DateTime.now(),
        status: success ? 'Reply' : _pingStatus(hop['status']),
        responder: _asString(hop['responder']),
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

  void _recordMtrRound(Map<String, dynamic>? routeProbe) {
    final hops = routeProbe?['hops'];
    if (hops is! List) return;
    for (final value in hops) {
      if (value is! Map) continue;
      final hop = Map<String, dynamic>.from(value);
      final ttl = hop['ttl'];
      if (ttl is! int || ttl < 1 || ttl > 128) continue;
      final status = hop['status'];
      final gotReply =
          status != 'timeout' &&
          status != 'sendError' &&
          status != 'resolveError';
      final rtt = gotReply && hop['rttMs'] is num
          ? (hop['rttMs'] as num).toDouble()
          : null;
      _mtrStats.putIfAbsent(ttl, RouteProbeStats.new).record(rtt);
      final responder = hop['responder'];
      if (responder is String && responder.isNotEmpty) {
        _mtrStats[ttl]!.responder = responder;
      }
    }
  }

  void _advancePing() {
    if (!_pingResultReady || _pingRequestPending || !_pingRunning) return;
    _pingResultReady = false;
    if (_stopPingAfterResult) {
      _stopPingAfterResult = false;
      _pingRunning = false;
      return;
    }
    unawaited(_sendPing());
  }

  Future<void> _sendPing() async {
    if (!_pingRunning || _pingRequestPending || _pingHost == null) return;
    _pingRequestPending = true;
    final accepted = await client.ping(_pingHost!);
    if (_disposed) return;
    _pingRequestPending = false;
    if (!accepted) {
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

bool _isNewRevision(int revision, int? previous) {
  if (previous == null) return true;
  // The firmware revision wraps at 32 bits. Half-range ordering rejects old reports.
  final difference = (revision - previous) & 0xffffffff;
  return difference > 0 && difference < 0x80000000;
}

String _asString(dynamic value) => value is String ? value : '';

String _pingStatus(dynamic status) => switch (status) {
  'timeout' => 'Request timed out',
  'ttlExceeded' => 'TTL exceeded',
  'destinationUnreachable' => 'Destination unreachable',
  'resolveError' => 'DNS resolution failed',
  'sendError' => 'Probe send failed',
  'icmpError' => 'ICMP error',
  _ => 'No reply',
};
