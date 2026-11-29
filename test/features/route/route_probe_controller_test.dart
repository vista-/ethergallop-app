import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/route/route_probe_controller.dart';

class _Client extends EtherGallopClient {
  DeviceStatus currentStatus = DeviceStatus.connected;
  EtherGallopReport? reportValue;
  final pingResult = Completer<bool>();
  int pingCalls = 0;

  @override
  DeviceStatus get status => currentStatus;

  @override
  String? get errorMessage => null;

  @override
  EtherGallopReport? get report => reportValue;

  @override
  Future<bool> ping(String host) {
    pingCalls++;
    return pingResult.future;
  }

  @override
  Future<bool> startMtr(String host) async => true;

  @override
  Future<bool> stopRouteProbe() async => true;

  void publish(int revision, Map<String, dynamic> probe) {
    reportValue = EtherGallopReport(
      revision: revision,
      data: {'routeProbe': probe},
    );
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('ping ignores old reports and accepts a wrapped revision', () async {
    final client = _Client()
      ..reportValue = EtherGallopReport(
        revision: 0xffffffff,
        data: const {'routeProbe': null},
      );
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    final start = controller.startPing('192.0.2.1');
    controller.stopPing();
    client.publish(0xfffffffe, {
      'mode': 'ping',
      'target': '192.0.2.1',
      'active': false,
      'hops': const [],
    });
    client.publish(0, {
      'mode': 'ping',
      'target': '192.0.2.2',
      'active': false,
      'hops': const [],
    });
    expect(controller.pingStats.sent, 0);

    client.publish(0, {
      'mode': 'ping',
      'target': '192.0.2.1',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.0.2.1', 'rttMs': 2.0},
      ],
    });
    client.pingResult.complete(true);
    await start;
    expect(controller.pingStats.sent, 1);
    expect(controller.pingRunning, isFalse);
  });

  test('ping stop waits for the in-flight matching report', () async {
    final client = _Client();
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    final start = controller.startPing('192.0.2.1');
    expect(client.pingCalls, 1);
    controller.stopPing();
    expect(controller.pingRunning, isTrue);
    expect(controller.stopPingAfterResult, isTrue);

    client.publish(1, {
      'mode': 'ping',
      'target': '192.0.2.1',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.0.2.1', 'rttMs': 3.5},
      ],
    });
    expect(controller.pingStats.sent, 1);
    expect(client.pingCalls, 1);

    client.pingResult.complete(true);
    await start;
    expect(controller.pingRunning, isFalse);
    expect(controller.cliReport, contains('1 packets transmitted, 1 received'));
    expect(client.pingCalls, 1);
  });

  test('disconnect clears pending ping and ignores a late result', () async {
    final client = _Client();
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    final start = controller.startPing('192.0.2.1');
    client.currentStatus = DeviceStatus.disconnected;
    client.notifyListeners();
    expect(controller.pingRunning, isFalse);

    client.pingResult.complete(true);
    await start;
    expect(controller.pingRunning, isFalse);
    expect(controller.pingStats.sent, 0);

    client.currentStatus = DeviceStatus.connected;
    client.publish(1, {
      'mode': 'ping',
      'target': '192.0.2.1',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.0.2.1', 'rttMs': 3.5},
      ],
    });
    expect(controller.pingStats.sent, 0);
    expect(client.pingCalls, 1);
  });

  test('ping ignores stale revisions and reports for another target', () async {
    final client = _Client()
      ..reportValue = EtherGallopReport(revision: 10, data: const {});
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    final start = controller.startPing('192.0.2.1');
    client.pingResult.complete(true);
    await start;

    client.publish(9, {
      'mode': 'ping',
      'target': '192.0.2.1',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.0.2.1', 'rttMs': 3.5},
      ],
    });
    client.publish(11, {
      'mode': 'ping',
      'target': '192.0.2.2',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.0.2.2', 'rttMs': 4.5},
      ],
    });
    expect(controller.pingStats.sent, 0);

    client.publish(12, {
      'mode': 'ping',
      'target': '192.0.2.1',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.0.2.1', 'rttMs': 5.5},
      ],
    });
    expect(controller.pingStats.sent, 1);
    expect(controller.pingStats.last, 5.5);
  });

  test('MTR counts a repeated round only once', () async {
    final client = _Client();
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    await controller.startMtr('192.0.2.1');
    client.publish(1, {
      'mode': 'mtr',
      'target': '192.0.2.1',
      'round': 1,
      'hops': [
        {
          'ttl': 1,
          'status': 'echoReply',
          'responder': '192.0.2.1',
          'rttMs': 3.5,
        },
      ],
    });
    client.publish(2, {
      'mode': 'mtr',
      'target': '192.0.2.1',
      'round': 1,
      'hops': [
        {
          'ttl': 1,
          'status': 'echoReply',
          'responder': '192.0.2.1',
          'rttMs': 8.5,
        },
      ],
    });

    expect(controller.mtrStats[1]!.sent, 1);
    expect(controller.mtrStats[1]!.last, 3.5);
  });
}
