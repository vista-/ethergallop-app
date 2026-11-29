import 'dart:async';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/capture/capture_session_controller.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client extends EtherGallopClient {
  CaptureStatus? statusValue;
  final startResult = Completer<bool>();
  final events = <String>[];
  int starts = 0;
  int stops = 0;
  int refreshes = 0;

  @override
  CaptureStatus? get captureStatus => statusValue;

  @override
  Future<bool> startCapture() {
    starts++;
    events.add('start');
    return startResult.future;
  }

  @override
  Future<bool> stopCapture() async {
    stops++;
    events.add('stop');
    return true;
  }

  @override
  Future<void> refreshCaptureStatus() async {
    refreshes++;
    events.add('refresh');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CaptureStatus _activeStatus() => const CaptureStatus(
  active: true,
  sessionId: 1,
  observed: 0,
  queued: 0,
  overflowDropped: 0,
  transmitted: 0,
  transportDiscarded: 0,
  queueDepth: 0,
  queueCapacity: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'background stops an active session and resume does not restart it',
    () async {
      final client = _Client()..statusValue = _activeStatus();
      final controller = CaptureSessionController(client);
      addTearDown(controller.dispose);

      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(Duration.zero);
      expect(client.stops, 1);
      expect(client.refreshes, 1);
      expect(client.events, ['stop', 'refresh']);

      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(client.starts, 0);
      expect(client.stops, 1);
    },
  );

  test('start that finishes in background is stopped before refresh', () async {
    final client = _Client();
    final controller = CaptureSessionController(client);
    addTearDown(controller.dispose);

    final starting = controller.startCapture();
    expect(client.starts, 1);
    expect(controller.busy, isTrue);
    controller.didChangeAppLifecycleState(AppLifecycleState.paused);
    client.startResult.complete(true);
    await starting;

    expect(client.stops, 1);
    expect(client.refreshes, 1);
    expect(client.events, ['start', 'stop', 'refresh']);
    expect(controller.busy, isFalse);

    controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(client.starts, 1);
    expect(client.stops, 1);
  });
}
