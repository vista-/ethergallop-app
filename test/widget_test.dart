import 'dart:async';
import 'dart:ui' show Size;
import 'dart:typed_data';

import 'package:ethergallop/ethergallop_ble_client.dart';
import 'package:ethergallop/ethergallop_report.dart';
import 'package:ethergallop/main.dart';
import 'package:ethergallop/capture.dart';
import 'package:ethergallop/capture_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('capture displays packets, decoded details, and stops on pause', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient()
      ..captureSupportedValue = true
      .._status = DeviceStatus.connected;
    await tester.pumpWidget(MyApp(client: client));
    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    expect(find.text('Packet capture'), findsOneWidget);
    await tester.tap(find.text('Start capture'));
    await tester.pump();
    expect(client.captureStarts, 1);
    client.captureStatusValue = const CaptureStatus(
      active: true,
      sessionId: 4,
      observed: 1,
      queued: 1,
      overflowDropped: 0,
      transmitted: 1,
      transportDiscarded: 0,
      queueDepth: 0,
      queueCapacity: 32,
    );
    client.captureRecordsValue = [
      CaptureRecord(
        sequence: 9,
        timestampUs: 1234000,
        originalLength: 64,
        direction: 0,
        truncated: false,
        bytes: Uint8List(10),
      ),
    ];
    client.notifyListeners();
    await tester.pump();
    expect(find.textContaining('1.234 s uptime'), findsOneWidget);
    await tester.tap(find.textContaining('Incomplete Ethernet header'));
    await tester.pumpAndSettle();
    expect(find.text('Captured bytes (hex)'), findsOneWidget);
    expect(find.text('Sequence'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(client.captureStops, 0);
    await _moveToBackground(tester);
    expect(client.captureStops, 1);
    await _moveToForeground(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture reports client errors', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..captureSupportedValue = true
      ..captureErrorValue = 'Capture status read failed';
    await tester.pumpWidget(MyApp(client: client));
    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    expect(find.text('Capture status read failed'), findsOneWidget);
  });

  testWidgets(
    'start completing after background is stopped without auto resume',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final client = _FakeEtherGallopClient()
        ..captureSupportedValue = true
        .._status = DeviceStatus.connected
        ..captureStartCompleter = Completer<bool>();
      await tester.pumpWidget(MyApp(client: client));
      await tester.tap(find.text('Capture'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start capture'));
      await tester.pump();
      expect(client.captureStarts, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(client.captureStops, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(client.captureStops, 0);
      client.captureStartCompleter!.complete(false);
      await tester.pumpAndSettle();
      expect(client.captureStops, 1);
      await _moveToForeground(tester);
      expect(client.captureStarts, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('capture remains scrollable in landscape with larger text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: CupertinoApp(
          home: CupertinoPageScaffold(
            child: CapturePage(client: _FakeEtherGallopClient()),
          ),
        ),
      ),
    );
    expect(find.text('Packet capture'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows tester dashboard and starts a scan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient();
    await tester.pumpWidget(MyApp(client: client));

    expect(find.text('EtherGallop'), findsNothing);
    expect(find.text('Ethernet'), findsOneWidget);
    expect(find.text('IP diagnostics'), findsOneWidget);
    expect(find.text('LLDP neighbor'), findsOneWidget);
    expect(find.text('No tester connected'), findsOneWidget);

    await tester.tap(find.text('Find tester'));
    await tester.pump();

    expect(client.scanStarted, isTrue);
    expect(find.text('Stop scanning'), findsOneWidget);
  });

  testWidgets('shows the dashboard on an 11-inch iPad portrait viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(834, 1194);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(MyApp(client: _FakeEtherGallopClient()));

    expect(find.text('Ethernet'), findsOneWidget);
    expect(find.text('IP diagnostics'), findsOneWidget);
    expect(find.text('LLDP neighbor'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('continuous ping repeats from each result and stops cleanly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient().._status = DeviceStatus.connected;
    await tester.pumpWidget(MyApp(client: client));
    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();

    expect(find.text('Ping and MTR'), findsOneWidget);
    expect(find.text('google.com'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    await tester.tap(find.text('1.1.1.1'));
    await tester.pump();
    await tester.tap(find.text('Start continuous ping'));
    await tester.pump();
    expect(client.pingTargets, ['1.1.1.1']);

    client.publishReport(
      _routeProbeReport(
        revision: 1,
        mode: 'ping',
        target: '1.1.1.1',
        hops: [
          {
            'ttl': 64,
            'status': 'echoReply',
            'responder': '1.1.1.1',
            'rttMs': 12.5,
          },
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(client.pingTargets, ['1.1.1.1', '1.1.1.1']);
    expect(find.textContaining('1/1 received · 0.0% loss'), findsOneWidget);

    await tester.tap(find.text('Stop ping'));
    await tester.pump();
    client.publishReport(
      _routeProbeReport(
        revision: 2,
        mode: 'ping',
        target: '1.1.1.1',
        hops: [
          {'ttl': 64, 'status': 'timeout', 'responder': '', 'rttMs': 0},
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(client.pingTargets, ['1.1.1.1', '1.1.1.1']);
    expect(find.textContaining('1/2 received · 50.0% loss'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MTR displays per-hop statistics and sends stop command', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient().._status = DeviceStatus.connected;
    await tester.pumpWidget(MyApp(client: client));
    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('google.com'));
    await tester.pump();
    await tester.tap(find.text('Start MTR'));
    await tester.pump();
    expect(client.mtrTargets, ['google.com']);

    client.publishReport(
      _routeProbeReport(
        revision: 1,
        mode: 'mtr',
        target: 'google.com',
        round: 1,
        active: true,
        hops: [
          {'ttl': 1, 'status': 'timeout', 'responder': '', 'rttMs': 0},
          {
            'ttl': 2,
            'status': 'ttlExceeded',
            'responder': '192.0.2.1',
            'rttMs': 18.25,
          },
        ],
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
    expect(find.text('Start MTR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('structures ping and STUN packet diagnostics', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient()
      ..currentReport = EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'netdiag': {
            'pingGateway': {
              'ran': true,
              'received': 3,
              'sent': 3,
              'rttAvgMs': 2.5,
              'rttMinMs': 2,
              'rttMaxMs': 3,
              'jitterMs': 0.5,
            },
            'ping1111': {
              'ran': true,
              'received': 1,
              'sent': 3,
              'rttAvgMs': 25,
              'rttMinMs': 20,
              'rttMaxMs': 30,
              'jitterMs': 2,
            },
            'pingGoogle': {'ran': true, 'received': 0, 'sent': 3},
            'stun': {
              'ran': true,
              'received': 2,
              'sent': 4,
              'lossPct': 50,
              'rttAvgMs': 40,
              'rttMinMs': 35,
              'rttMaxMs': 45,
              'jitterMs': 3,
              'outOfOrder': 1,
              'outOfOrderPct': 25,
            },
          },
        },
      );

    await tester.pumpWidget(MyApp(client: client));

    expect(find.text('3/3'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('0/3'), findsOneWidget);
    Color pingColor(String count) =>
        tester.widget<Text>(find.text(count)).style!.color!;
    expect(
      pingColor('3/3'),
      CupertinoColors.systemGreen.resolveFrom(tester.element(find.text('3/3'))),
    );
    expect(
      pingColor('1/3'),
      CupertinoColors.systemYellow.resolveFrom(
        tester.element(find.text('1/3')),
      ),
    );
    expect(
      pingColor('0/3'),
      CupertinoColors.systemRed.resolveFrom(tester.element(find.text('0/3'))),
    );
    expect(find.text('RTT average'), findsNWidgets(4));
    expect(find.text('RTT range'), findsNWidgets(4));
    expect(find.text('Jitter'), findsNWidgets(4));
    expect(find.text('2/4 received · 50.0% loss'), findsOneWidget);
    expect(
      find.bySemanticsLabel('2 of 4 packets received; 50.0% loss'),
      findsOneWidget,
    );
    final packetBar = find.byKey(
      const ValueKey('stun-packet-distribution-bar'),
    );
    expect(packetBar, findsOneWidget);
    expect(
      tester
          .widget<FractionallySizedBox>(
            find.descendant(
              of: packetBar,
              matching: find.byType(FractionallySizedBox),
            ),
          )
          .widthFactor,
      0.5,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a friendly disconnected state and message', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.disconnected
      ..currentDeviceName = 'EtherGallop'
      ..currentErrorMessage =
          'Connection to EtherGallop timed out. Keep the tester nearby and powered on, then try again.';

    await tester.pumpWidget(MyApp(client: client));

    expect(find.text('Disconnected from EtherGallop'), findsOneWidget);
    expect(
      find.text(
        'Connection to EtherGallop timed out. Keep the tester nearby and powered on, then try again.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Exception'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows automatic reconnect status and retry cadence', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.reconnecting
      ..currentDeviceName = 'EtherGallop';

    await tester.pumpWidget(MyApp(client: client));

    expect(find.text('Reconnecting to EtherGallop'), findsOneWidget);
    expect(find.text('Will retry automatically.'), findsOneWidget);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeEtherGallopClient extends EtherGallopClient {
  DeviceStatus _status = DeviceStatus.disconnected;
  String? currentDeviceName;
  String? currentErrorMessage;
  EtherGallopReport? currentReport;

  bool scanStarted = false;
  final List<String> pingTargets = [];
  final List<String> mtrTargets = [];
  int stopRouteProbeCount = 0;
  bool captureSupportedValue = false;
  bool captureBusyValue = false;
  CaptureStatus? captureStatusValue;
  List<CaptureRecord> captureRecordsValue = [];
  String? captureErrorValue;
  int captureEvictedValue = 0;
  int captureDiscardedBatchesValue = 0;
  int captureMalformedBatchesValue = 0;
  int captureBatchGapsValue = 0;
  int captureRecordGapsValue = 0;
  int captureStarts = 0;
  int captureStops = 0;
  Completer<bool>? captureStartCompleter;

  @override
  DeviceStatus get status => _status;

  @override
  BleStatus get bluetoothStatus => BleStatus.ready;

  @override
  String? get deviceName => currentDeviceName;

  @override
  List<DeviceCandidate> get devices => const [];

  @override
  EtherGallopReport? get report => currentReport;

  @override
  String? get errorMessage => currentErrorMessage;

  @override
  bool get diagnosticsRequested => false;

  @override
  bool get captureSupported => captureSupportedValue;
  @override
  bool get captureBusy => captureBusyValue;
  @override
  CaptureStatus? get captureStatus => captureStatusValue;
  @override
  List<CaptureRecord> get captureRecords => captureRecordsValue;
  @override
  String? get captureError => captureErrorValue;
  @override
  int get captureEvicted => captureEvictedValue;
  @override
  int get captureDiscardedBatches => captureDiscardedBatchesValue;
  @override
  int get captureMalformedBatches => captureMalformedBatchesValue;
  @override
  int get captureBatchGaps => captureBatchGapsValue;
  @override
  int get captureRecordGaps => captureRecordGapsValue;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> scan() async {
    scanStarted = true;
    _status = DeviceStatus.scanning;
    notifyListeners();
  }

  @override
  Future<void> stopScan() async {
    _status = DeviceStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<void> connect(DeviceCandidate device) async {}

  @override
  Future<void> runDiagnostics() async {}

  @override
  Future<bool> ping(String host) async {
    pingTargets.add(host);
    return true;
  }

  @override
  Future<bool> startMtr(String host) async {
    mtrTargets.add(host);
    return true;
  }

  @override
  Future<bool> stopRouteProbe() async {
    stopRouteProbeCount++;
    return true;
  }

  @override
  Future<bool> startCapture() async {
    captureStarts++;
    return captureStartCompleter?.future ?? true;
  }

  @override
  Future<bool> stopCapture() async {
    captureStops++;
    captureStatusValue = null;
    return true;
  }

  @override
  Future<void> refreshCaptureStatus() async {}
  @override
  void clearCaptureRecords() {
    captureRecordsValue = [];
  }

  void publishReport(EtherGallopReport report) {
    currentReport = report;
    notifyListeners();
  }
}

Future<void> _moveToBackground(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
}

Future<void> _moveToForeground(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
}

EtherGallopReport _routeProbeReport({
  required int revision,
  required String mode,
  required String target,
  required List<Map<String, Object>> hops,
  int round = 0,
  bool active = false,
}) => EtherGallopReport(
  revision: revision,
  data: {
    'linkUp': true,
    'ipv4Configured': true,
    'routeProbe': {
      'active': active,
      'mode': mode,
      'target': target,
      'round': round,
      'hops': hops,
    },
  },
);
