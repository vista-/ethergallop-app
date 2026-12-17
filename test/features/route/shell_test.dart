import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/app/main.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_tester_client.dart';

void main() {
  testWidgets('continuous ping spaces starts by 500 ms and stops cleanly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient()..currentStatus = DeviceStatus.connected;
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();

    expect(find.text('MTR'), findsOneWidget);
    expect(find.text('Ping'), findsOneWidget);
    expect(find.text('google.com'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    await tester.tap(find.text('1.1.1.1'));
    await tester.pump();
    await tester.tap(find.text('Start continuous ping'));
    await tester.pump();
    expect(client.pingTargets, ['1.1.1.1']);

    client.publishReport(
      EtherGallopReport(
        route: pb.Route(
          runId: 1,
          mode: pb.Route_Mode.PING,
          target: '1.1.1.1'.codeUnits,
          hops: [
            pb.Hop(
              ttl: 64,
              status: pb.Hop_Status.ECHO_REPLY,
              responder: '1.1.1.1',
              rttMs: 12.5,
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 499));
    expect(client.pingTargets, ['1.1.1.1']);
    await tester.pump(const Duration(milliseconds: 1));
    expect(client.pingTargets, ['1.1.1.1', '1.1.1.1']);
    expect(find.textContaining('1/1 received · 0.0% loss'), findsOneWidget);

    await tester.tap(find.text('Stop ping'));
    await tester.pump();
    client.publishReport(
      EtherGallopReport(
        route: pb.Route(
          runId: 2,
          mode: pb.Route_Mode.PING,
          target: '1.1.1.1'.codeUnits,
          hops: [
            pb.Hop(
              ttl: 64,
              status: pb.Hop_Status.TIMEOUT,
              responder: '',
              rttMs: 0,
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(client.pingTargets, ['1.1.1.1', '1.1.1.1']);
    expect(find.textContaining('1/2 received · 50.0% loss'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });

  testWidgets('MTR displays per-hop statistics and sends stop command', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient()..currentStatus = DeviceStatus.connected;
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('google.com'));
    await tester.pump();
    await tester.tap(find.text('Start MTR'));
    await tester.pump();
    expect(client.mtrTargets, ['google.com']);

    client.publishReport(
      EtherGallopReport(
        route: pb.Route(
          runId: 1,
          mode: pb.Route_Mode.MTR,
          target: 'google.com'.codeUnits,
          round: 1,
          active: true,
          hops: [
            pb.Hop(
              ttl: 1,
              status: pb.Hop_Status.TIMEOUT,
              responder: '',
              rttMs: 0,
            ),
            pb.Hop(
              ttl: 2,
              status: pb.Hop_Status.TTL_EXCEEDED,
              responder: '192.0.2.1',
              rttMs: 18.25,
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Loss%'), findsOneWidget);
    expect(find.text('StDev'), findsOneWidget);
    expect(find.text('192.0.2.1'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);

    await tester.tap(find.text('Stop MTR'));
    await tester.pump();
    expect(client.stopRouteProbeCount, 1);
    expect(find.text('Stopping…'), findsOneWidget);
    client.publishReport(
      EtherGallopReport(
        route: pb.Route(
          runId: 1,
          mode: pb.Route_Mode.MTR,
          target: 'google.com'.codeUnits,
          round: 1,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Start MTR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
