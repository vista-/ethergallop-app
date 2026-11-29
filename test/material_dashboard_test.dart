import 'package:ethergallop/features/dashboard/dashboard_page.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
