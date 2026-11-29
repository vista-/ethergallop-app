import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/route/route_probe_controller.dart';
import 'package:ethergallop/features/route/route_probe_page.dart';

class _Client extends EtherGallopClient {
  @override
  DeviceStatus get status => DeviceStatus.connected;

  @override
  String? get errorMessage => null;

  @override
  EtherGallopReport? get report => null;

  @override
  Future<bool> startMtr(String host) async => true;

  @override
  Future<bool> ping(String host) async => true;

  @override
  Future<bool> stopRouteProbe() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Android route controls use Material widgets', (tester) async {
    final controller = RouteProbeController(_Client());
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: RouteProbePage(controller: controller),
      ),
    );

    expect(
      find.byWidgetPredicate((widget) => widget is SegmentedButton),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNWidgets(2));
    expect(find.byType(CupertinoButton), findsNothing);
    expect(find.byType(Card), findsNWidgets(2));

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(CupertinoTextField), findsNothing);
  });

  testWidgets('Android route picker fits a narrow screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = RouteProbeController(_Client());
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(body: RouteProbePage(controller: controller)),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
