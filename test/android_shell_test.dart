import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/tester_identity.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/app/main.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Android follows system brightness and keeps the selected tab', (
    tester,
  ) async {
    final system = tester.binding.platformDispatcher;
    addTearDown(system.clearPlatformBrightnessTestValue);
    system.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(
      MyApp(client: _FakeEtherGallopClient(), platform: TargetPlatform.android),
    );
    ColorScheme scheme() =>
        Theme.of(tester.element(find.byType(BottomNavigationBar))).colorScheme;
    expect(scheme().brightness, Brightness.light);
    expect(
      dashboardSuccessColor(tester.element(find.byType(BottomNavigationBar))),
      Colors.green.shade900,
    );
    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();

    system.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(scheme().brightness, Brightness.dark);
    expect(
      dashboardSuccessColor(tester.element(find.byType(BottomNavigationBar))),
      CupertinoColors.systemGreen.darkColor,
    );
    expect(scheme().surface, CupertinoColors.systemBackground.darkColor);
    expect(
      scheme().surfaceContainerLow,
      CupertinoColors.secondarySystemBackground.darkColor,
    );
    expect(find.text('Start MTR'), findsOneWidget);

    system.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(scheme().brightness, Brightness.light);
    expect(find.text('Start MTR'), findsOneWidget);
  });

  testWidgets('Android shell uses Material navigation for all feature pages', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(client: _FakeEtherGallopClient(), platform: TargetPlatform.android),
    );

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(CupertinoApp), findsNothing);
    expect(find.byType(BottomNavigationBar), findsOneWidget);

    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    expect(find.text('Start MTR'), findsOneWidget);

    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    expect(find.text('Packet capture'), findsOneWidget);

    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    expect(find.text('Start MTR'), findsOneWidget);
    await tester.tap(find.text('PTP'));
    await tester.pumpAndSettle();
    expect(find.text('PTP'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android share sheet copies Markdown with the requested title', (
    tester,
  ) async {
    String? clipboardText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MyApp(client: _FakeEtherGallopClient(), platform: TargetPlatform.android),
    );
    await tester.tap(find.byTooltip('Share report'));
    await tester.pumpAndSettle();
    expect(find.text('Optional report name'), findsOneWidget);
    expect(find.text('Share as PCAP'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Field test');
    await tester.tap(find.text('Copy as Markdown'));
    await tester.pumpAndSettle();

    expect(clipboardText, startsWith('# Field test-'));
    expect(find.text('Markdown copied to clipboard.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('Android share sheet offers PCAP on Capture', (tester) async {
    await tester.pumpWidget(
      MyApp(client: _FakeEtherGallopClient(), platform: TargetPlatform.android),
    );
    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share report'));
    await tester.pumpAndSettle();

    expect(find.text('Share as PCAP'), findsOneWidget);
  });

  testWidgets('Android PTP share sheet has Markdown and PDF only', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(client: _FakeEtherGallopClient(), platform: TargetPlatform.android),
    );
    await tester.tap(find.text('PTP'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share report'));
    await tester.pumpAndSettle();

    expect(find.text('Copy as Markdown'), findsOneWidget);
    expect(find.text('Share as PDF'), findsOneWidget);
    expect(find.text('Share as PCAP'), findsNothing);
  });
}

class _FakeEtherGallopClient extends EtherGallopClient {
  @override
  DeviceStatus get status => DeviceStatus.disconnected;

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
  bool get diagnosticsRequested => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> scan() async {}

  @override
  Future<void> stopScan() async {}

  @override
  Future<void> connect(DeviceCandidate device) async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<bool> setDiagnosticTarget(
    DiagnosticTarget target,
    String value,
  ) async => false;

  @override
  Future<bool> setName(String name) async => false;

  @override
  Future<bool> setPin(String pin) async => false;

  @override
  Future<bool> setNameAndPin(String name, String pin) async => false;

  @override
  Future<void> runDiagnostics() async {}

  @override
  Future<bool> ping(String host) async => false;

  @override
  Future<bool> startMtr(String host) async => false;

  @override
  Future<bool> stopRouteProbe() async => false;

  @override
  Future<bool> flushAddress() async => false;

  @override
  Future<bool> setLinkEnabled(bool enabled) async => false;

  @override
  bool get connectivityActionBusy => false;

  @override
  bool get captureSupported => false;

  @override
  bool get captureBusy => false;

  @override
  CaptureStatus? get captureStatus => null;

  @override
  List<CaptureRecord> get captureRecords => const [];

  @override
  int? get captureFirstTimestampUs => null;

  @override
  String? get captureError => null;

  @override
  int get captureEvicted => 0;

  @override
  int get captureDiscardedBatches => 0;

  @override
  int get captureMalformedBatches => 0;

  @override
  int get captureBatchGaps => 0;

  @override
  int get captureRecordGaps => 0;

  @override
  Future<bool> startCapture() async => false;

  @override
  Future<bool> stopCapture() async => false;

  @override
  Future<void> refreshCaptureStatus() async {}

  @override
  void clearCaptureRecords() {}
}
