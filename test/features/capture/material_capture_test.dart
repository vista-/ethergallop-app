import 'dart:typed_data';

import 'package:ethergallop/features/capture/capture_page.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

class _CaptureClient extends EtherGallopClient {
  final records = [
    CaptureRecord(
      sequence: 1,
      timestampUs: 1000,
      originalLength: 1,
      direction: 0,
      truncated: false,
      bytes: Uint8List.fromList([0]),
    ),
  ];
  @override
  DeviceStatus get status => DeviceStatus.disconnected;

  @override
  BleStatus get bluetoothStatus => BleStatus.unknown;

  @override
  bool get captureSupported => false;

  @override
  bool get captureBusy => false;

  @override
  CaptureStatus? get captureStatus => null;

  @override
  List<CaptureRecord> get captureRecords => records;

  @override
  int? get captureFirstTimestampUs => null;

  @override
  String? get captureError => null;

  @override
  int get captureEvicted => 0;

  @override
  Future<void> refreshCaptureStatus() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android capture page shows Material controls', (tester) async {
    final client = _CaptureClient();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(body: CapturePage(client: client)),
      ),
    );
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.text('Start capture'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('capture-filter-presets')));
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsOneWidget);
    expect(find.text('DHCP ports'), findsOneWidget);

    await tester.tap(find.text('TCP').last);
    await tester.pumpAndSettle();
    expect(find.text('tcp'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android packet details use a Material sheet', (tester) async {
    final client = _CaptureClient();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(body: CapturePage(client: client)),
      ),
    );
    await tester.pump();
    await tester.tap(find.textContaining('#1'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is SegmentedButton),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
