import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/route/route_probe_controller.dart';
import 'package:ethergallop/features/route/route_probe_page.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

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
  testWidgets(
    'Android picker uses a dropdown on narrow screens and large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final controller = RouteProbeController(_Client());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(body: RouteProbePage(controller: controller)),
          ),
        ),
      );

      expect(
        find.byWidgetPredicate((widget) => widget is DropdownButtonFormField),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate((widget) => widget is SegmentedButton),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('iOS destination picker keeps the native segmented control', (
    tester,
  ) async {
    final controller = RouteProbeController(_Client());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Theme(
          data: ThemeData(platform: TargetPlatform.iOS),
          child: RouteProbePage(controller: controller),
        ),
      ),
    );

    expect(find.byType(CNSegmentedControl), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is DropdownButtonFormField),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 500));
  });
}
