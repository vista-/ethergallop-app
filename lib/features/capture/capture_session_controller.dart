import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';

/// Owns capture commands and stops an active session when the app backgrounds.
class CaptureSessionController extends ChangeNotifier
    with WidgetsBindingObserver {
  /// Creates an app lifecycle observer for capture commands.
  CaptureSessionController(this._client) {
    WidgetsBinding.instance.addObserver(this);
  }

  final EtherGallopClient _client;
  bool _operation = false;
  bool _backgrounded = false;
  bool _disposed = false;

  /// Returns whether a capture command is in progress.
  bool get busy => _operation;

  /// Refreshes capture status from the connected tester.
  Future<void> refreshCaptureStatus() => _client.refreshCaptureStatus();

  /// Starts capture unless a command is active or the app is backgrounded.
  Future<void> startCapture() async {
    if (_operation || _backgrounded) return;
    _setOperation(true);
    try {
      try {
        await _client.startCapture();
      } finally {
        // Stop a start request that completed after the app entered the background.
        if (_backgrounded) await _client.stopCapture();
      }
      await _client.refreshCaptureStatus();
    } finally {
      _setOperation(false);
    }
  }

  /// Stops capture unless another capture command is active.
  Future<void> stopCapture() async {
    if (_operation) return;
    _setOperation(true);
    try {
      await _client.stopCapture();
      await _client.refreshCaptureStatus();
    } finally {
      _setOperation(false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if (background && !_backgrounded) {
      _backgrounded = true;
      if (!_operation && _client.captureStatus?.active == true) {
        unawaited(stopCapture());
      }
    } else if (state == AppLifecycleState.resumed) {
      _backgrounded = false;
    }
  }

  void _setOperation(bool value) {
    _operation = value;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    super.dispose();
  }
}
