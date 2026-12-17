import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';

/// Watches Status sections and tracks the bounded wait for IP configuration.
class DashboardController extends ChangeNotifier {
  /// Creates a progress controller for [client].
  DashboardController(this.client) {
    client.addListener(_onClientChanged);
    _last = _visibleState;
    _updateProgress();
  }


  /// Client that supplies connection state and reports.
  final EtherGallopClient client;

  bool _hasSeenReport = false;
  bool _initialProgressStarted = false;
  bool _pending = false;
  bool? _previousLinkUp;
  Timer? _timer;
  Object? _linkEnableRequest;

  /// True while waiting for carrier or the IPv4 report.
  bool get pending => _pending;

  /// True while a link enable request is waiting for carrier.
  bool get waitingForCarrier => _linkEnableRequest != null;

  /// Sends a link command and keeps enable progress visible until carrier.
  Future<void> setLinkEnabled(bool enabled) async {
    if (waitingForCarrier || client.connectivityActionBusy) return;
    if (!enabled) {
      await client.setLinkEnabled(false);
      return;
    }

    final request = Object();
    _linkEnableRequest = request;
    _pending = true;
    _startTimer();
    notifyListeners();
    final accepted = await client.setLinkEnabled(true);
    if (!accepted && identical(_linkEnableRequest, request)) {
      _linkEnableRequest = null;
      _pending = false;
      _cancelTimer();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    client.removeListener(_onClientChanged);
    _linkEnableRequest = null;
    _timer?.cancel();
    super.dispose();
  }

  // Capture traffic, PTP ticks and route rounds do not affect these panels.
  late Record _last;
  Record get _visibleState {
    final report = client.report;
    return (
      client.status,
      client.errorMessage,
      client.connectivityActionBusy,
      client.diagnosticsRequested,
      report?.connection,
      report?.ipv4,
      report?.ipv6,
      report?.options,
      report?.lldp,
    );
  }

  void _onClientChanged() {
    final next = _visibleState;
    if (next == _last) return;
    _last = next;
    _updateProgress();
    notifyListeners();
  }

  void _updateProgress() {
    final report = client.report;
    final connected = client.status == DeviceStatus.connected;
    if (!connected || (report?.linkUp == false && !waitingForCarrier)) {
      _linkEnableRequest = null;
      _pending = false;
      _initialProgressStarted = false;
      _cancelTimer();
      _previousLinkUp = report?.linkUp;
      if (report?.connection != null) _hasSeenReport = true;
      return;
    }
    if (waitingForCarrier &&
        report?.connection?.enabled == true &&
        report?.linkUp == false) {
      _linkEnableRequest = null;
      _pending = false;
      _cancelTimer();
      return;
    }
    if (waitingForCarrier && report?.linkUp != true) return;
    if (report == null || report.connection == null) {
      if (!_initialProgressStarted) {
        _initialProgressStarted = true;
        _pending = true;
        _startTimer();
      }
      return;
    }
    if (_initialProgressStarted) {
      _initialProgressStarted = false;
      _pending = false;
      _cancelTimer();
    }
    final carrierArrived = waitingForCarrier;
    _linkEnableRequest = null;
    if (report.ipv4Configured || report.ipv6Configured) {
      _pending = false;
      _cancelTimer();
    } else if (carrierArrived || (_hasSeenReport && _previousLinkUp == false)) {
      _pending = true;
      _startTimer();
    }
    _hasSeenReport = true;
    _previousLinkUp = report.linkUp;
  }

  void _startTimer() {
    _cancelTimer();
    _timer = Timer(addressWait, () {
      _timer = null;
      _linkEnableRequest = null;
      _pending = false;
      notifyListeners();
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }
}
