import 'package:ethergallop/features/dashboard/dashboard_page.dart';
import 'package:ethergallop/features/dashboard/dashboard_connectivity_panels.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('OTA panel exposes update progress and cancellation', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      ..connected = true
      ..otaIsSupported = true
      ..otaIsBusy = true
      ..otaFraction = 0.4
      ..otaStatusMessage = 'Transferring firmware';
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(body: ConnectionPanel(client: client)),
      ),
    );

    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('firmware-update-button')),
      findsOneWidget,
    );
    expect(find.textContaining('Prototype:'), findsNothing);
    expect(find.text('Transferring firmware'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.4,
    );
    expect(
      find.byKey(const ValueKey('firmware-update-cancel-button')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('firmware-update-cancel-button')),
    );
    await tester.pump();
    expect(client.cancelFirmwareCalls, 1);
  });

  testWidgets('Update stays visible and explains when OTA is unsupported', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()..connected = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(body: ConnectionPanel(client: client)),
      ),
    );

    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('firmware-update-button')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<DashboardActionButton>(
            find.byKey(const ValueKey('firmware-update-button')),
          )
          .onPressed,
      isNull,
    );
    expect(
      find.text('Install OTA-capable firmware over serial first.'),
      findsOneWidget,
    );
  });

  testWidgets('failed OTA outcome keeps its message without a full bar', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      ..connected = true
      ..otaIsSupported = true
      ..otaFraction = 0.4
      ..otaStatusMessage = 'Firmware update failed';
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(body: ConnectionPanel(client: client)),
      ),
    );

    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
    expect(find.text('Firmware update failed'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('Android dashboard uses Material controls and keeps actions', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: DashboardPage(client: client),
      ),
    );

    expect(find.byType(FilledButton), findsWidgets);
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    expect(find.text('IPv4'), findsNothing);

    await tester.tap(find.text('Connectivity'));
    await tester.pumpAndSettle();
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.byType(TextButton), findsWidgets);

    await tester.tap(find.text('Find tester'));
    await tester.pump();
    expect(client.scanCalls, 1);
    expect(tester.takeException(), isNull);
  });
}

class _FakeEtherGallopClient extends Fake implements EtherGallopClient {
  int scanCalls = 0;
  int cancelFirmwareCalls = 0;
  bool connected = false;
  bool otaIsSupported = false;
  bool otaIsBusy = false;
  double otaFraction = 0;
  String? otaStatusMessage;

  @override
  DeviceStatus get status =>
      connected ? DeviceStatus.connected : DeviceStatus.disconnected;

  @override
  BleStatus get bluetoothStatus => BleStatus.ready;

  @override
  String? get deviceName => null;

  @override
  List<DeviceCandidate> get devices => const [];

  @override
  EtherGallopReport? get report => null;

  @override
  String? get errorMessage => null;

  @override
  bool get otaSupported => otaIsSupported;

  @override
  bool get otaBusy => otaIsBusy;

  @override
  double get otaProgress => otaFraction;

  @override
  String? get otaMessage => otaStatusMessage;

  @override
  Future<void> startFirmwareUpdate(String path) async {}

  @override
  Future<void> cancelFirmwareUpdate() async {
    cancelFirmwareCalls++;
  }

  @override
  bool get diagnosticsRequested => false;

  @override
  bool get connectivityActionBusy => false;

  @override
  Future<void> scan() async {
    scanCalls++;
  }

  @override
  Future<void> stopScan() async {}

  @override
  Future<void> connect(DeviceCandidate device) async {}

  @override
  Future<void> runDiagnostics() async {}

  @override
  Future<bool> flushAddress() async => false;

  @override
  Future<bool> setLinkEnabled(bool enabled) async => false;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
