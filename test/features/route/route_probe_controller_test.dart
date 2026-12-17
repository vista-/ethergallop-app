import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;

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

  void publish(pb.Route route) {
    reportValue = EtherGallopReport(
      connection: reportValue?.connection,
      route: route,
    );
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('ping ignores previous run and accepts a new run', () async {
    final client = _Client()
      ..reportValue = EtherGallopReport(route: pb.Route(runId: 0xfffffffe));
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    final start = controller.startPing('192.0.2.1');
    controller.stopPing();
    client.publish(
      pb.Route(
        runId: 0xfffffffe,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.1'.codeUnits,
        active: false,
        hops: [],
      ),
    );
    client.publish(
      pb.Route(
        runId: 1,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.2'.codeUnits,
        active: false,
        hops: [],
      ),
    );
    expect(controller.pingStats.sent, 0);

    client.publish(
      pb.Route(
        runId: 2,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.1'.codeUnits,
        active: false,
        hops: [
          pb.Hop(
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 2.0,
          ),
        ],
      ),
    );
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

    client.publish(
      pb.Route(
        runId: 1,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.1'.codeUnits,
        active: false,
        hops: [
          pb.Hop(
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 3.5,
          ),
        ],
      ),
    );
    expect(controller.pingStats.sent, 1);
    expect(client.pingCalls, 1);

    client.pingResult.complete(true);
    await start;
    expect(controller.pingRunning, isFalse);
    expect(controller.cliReport, contains('1 packets transmitted, 1 received'));
    expect(client.pingCalls, 1);
  });

  testWidgets(
    'a slow ping repeats on completion and disconnect cancels the next',
    (tester) async {
      final client = _Client()..pingResult.complete(true);
      final controller = RouteProbeController(client);
      addTearDown(controller.dispose);
      const host = '192.0.2.1';
      pb.Route result(int run) => pb.Route(
        runId: run,
        mode: pb.Route_Mode.PING,
        target: host.codeUnits,
        active: false,
        hops: [pb.Hop(status: pb.Hop_Status.TIMEOUT)],
      );

      await controller.startPing(host);
      await tester.pump(const Duration(milliseconds: 800));
      expect(client.pingCalls, 1);
      client.publish(result(1));
      expect(client.pingCalls, 2);
      await tester.pump();
      client.publish(result(2));
      client.currentStatus = DeviceStatus.disconnected;
      client.notifyListeners();
      await tester.pump(const Duration(milliseconds: 500));
      expect(client.pingCalls, 2);
      expect(controller.pingRunning, isFalse);
    },
  );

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
    client.publish(
      pb.Route(
        runId: 1,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.1'.codeUnits,
        active: false,
        hops: [
          pb.Hop(
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 3.5,
          ),
        ],
      ),
    );
    expect(controller.pingStats.sent, 0);
    expect(client.pingCalls, 1);
  });

  test('ping ignores duplicate runs and reports for another target', () async {
    final client = _Client()
      ..reportValue = EtherGallopReport(route: pb.Route(runId: 9));
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    final start = controller.startPing('192.0.2.1');
    client.pingResult.complete(true);
    await start;

    client.publish(
      pb.Route(
        runId: 9,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.1'.codeUnits,
        active: false,
        hops: [
          pb.Hop(
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 3.5,
          ),
        ],
      ),
    );
    client.publish(
      pb.Route(
        runId: 11,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.2'.codeUnits,
        active: false,
        hops: [
          pb.Hop(
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.2',
            rttMs: 4.5,
          ),
        ],
      ),
    );
    expect(controller.pingStats.sent, 0);

    client.publish(
      pb.Route(
        runId: 12,
        mode: pb.Route_Mode.PING,
        target: '192.0.2.1'.codeUnits,
        active: false,
        hops: [
          pb.Hop(
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 5.5,
          ),
        ],
      ),
    );
    expect(controller.pingStats.sent, 1);
    expect(controller.pingStats.last, 5.5);
  });

  test('MTR counts a repeated round only once', () async {
    final client = _Client();
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);

    await controller.startMtr('192.0.2.1');
    client.publish(
      pb.Route(
        runId: 1,
        mode: pb.Route_Mode.MTR,
        target: '192.0.2.1'.codeUnits,
        active: true,
        round: 1,
        hops: [
          pb.Hop(
            ttl: 1,
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 3.5,
          ),
        ],
      ),
    );
    client.publish(
      pb.Route(
        runId: 1,
        mode: pb.Route_Mode.MTR,
        target: '192.0.2.1'.codeUnits,
        active: true,
        round: 1,
        hops: [
          pb.Hop(
            ttl: 1,
            status: pb.Hop_Status.ECHO_REPLY,
            responder: '192.0.2.1',
            rttMs: 8.5,
          ),
        ],
      ),
    );

    expect(controller.mtrStats[1]!.sent, 1);
    expect(controller.mtrStats[1]!.last, 3.5);
  });

  test(
    'MTR waits for terminal results and keeps the last round after Stop',
    () async {
      final client = _Client();
      final controller = RouteProbeController(client);
      addTearDown(controller.dispose);
      await controller.startMtr('example.test');
      expect(controller.canStopMtr, isFalse);
      pb.Route round(int n, bool active) => pb.Route(
        mode: pb.Route_Mode.MTR,
        runId: 4,
        target: 'example.test'.codeUnits,
        round: n,
        active: active,
        hops: [pb.Hop(ttl: 1, status: pb.Hop_Status.TTL_EXCEEDED, rttMs: 4)],
      );
      client.publish(round(1, true));
      expect(controller.canStopMtr, isTrue);
      await controller.stopMtr();
      expect(controller.mtrRunning, isTrue);
      expect(controller.canStopMtr, isFalse);
      client.publish(round(2, false));
      expect(controller.mtrRunning, isFalse);
      expect(controller.mtrStats[1]!.sent, 2);
    },
  );
}
