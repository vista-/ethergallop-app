import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';

/// Tracks the bounded wait for the tester's connectivity report.
class ConnectivityProgressController extends ChangeNotifier {
  /// Creates a progress controller for [client].
  ConnectivityProgressController(this.client) {
    client.addListener(_onClientChanged);
    _updateProgress();
  }

  static const _timeout = Duration(seconds: 8);

  /// Client that supplies connection state and reports.
  final EtherGallopClient client;

  bool _hasSeenReport = false;
  bool _initialProgressStarted = false;
  bool _pending = false;
  bool? _previousLinkUp;
  Timer? _timer;

  /// True while the controller waits for the first IPv4 report.
  bool get pending => _pending;

  @override
  void dispose() {
    client.removeListener(_onClientChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _onClientChanged() {
    _updateProgress();
    notifyListeners();
  }

  void _updateProgress() {
    final report = client.report;
    final connected = client.status == DeviceStatus.connected;
    if (!connected || report?.linkUp == false) {
      _pending = false;
      _initialProgressStarted = false;
      _cancelTimer();
      _previousLinkUp = report?.linkUp;
      if (report != null) _hasSeenReport = true;
      return;
    }
    if (report == null) {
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
    final dhcp = report.section('dhcp');
    if (dhcp?['valid'] == true) {
      _pending = false;
      _cancelTimer();
    } else if (_hasSeenReport &&
        _previousLinkUp == false &&
        report.linkUp == true) {
      _pending = true;
      _startTimer();
    }
    _hasSeenReport = true;
    _previousLinkUp = report.linkUp;
  }

  void _startTimer() {
    _cancelTimer();
    _timer = Timer(_timeout, () {
      _timer = null;
      _pending = false;
      notifyListeners();
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }
}
