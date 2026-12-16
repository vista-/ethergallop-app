import 'package:ethergallop/app/main.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/dashboard_connectivity_panels.dart';
import 'package:ethergallop/features/dashboard/dashboard_diagnostics_panels.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

// Run with: flutter test --update-goldens tool/preview_generator_test.dart
// The generated images show Flutter test rendering, not native platform views.
void main() {
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
          return null;
        });
    final font = await rootBundle.load('fonts/NotoSansMono-Regular.ttf');
    for (final family in [
      'Roboto',
      'SF Mono',
      'monospace',
      'CupertinoSystemText',
      'CupertinoSystemDisplay',
      '.SF Pro Text',
      '.SF Pro Display',
      'SF Pro Text',
      'SF Pro Display',
    ]) {
      await (FontLoader(family)..addFont(Future.value(font))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    final name = platform == TargetPlatform.iOS ? 'ios' : 'android';

    testWidgets('$name screen previews', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final client = _PreviewClient();
      await tester.pumpWidget(
        MyApp(
          client: client,
          platform: platform,
          ptpElapsedSinceReport: () => Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MyApp),
        matchesGoldenFile('../docs/previews/${name}_status.png'),
      );

      await tester.drag(find.byType(PageView), const Offset(-350, 0));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MyApp),
        matchesGoldenFile('../docs/previews/${name}_route.png'),
      );
      final routePanels = find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_ProbePanel',
      );
      expect(routePanels, findsNWidgets(2));
      await expectLater(
        routePanels.first,
        matchesGoldenFile('../docs/previews/${name}_mtr_panel.png'),
      );
      await expectLater(
        routePanels.last,
        matchesGoldenFile('../docs/previews/${name}_ping_panel.png'),
      );

      await tester.drag(find.byType(PageView), const Offset(-350, 0));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MyApp),
        matchesGoldenFile('../docs/previews/${name}_capture.png'),
      );
      await tester.drag(find.byType(PageView), const Offset(-350, 0));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MyApp),
        matchesGoldenFile('../docs/previews/${name}_ptp.png'),
      );
      await tester.drag(find.byType(PageView), const Offset(350, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('#1'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MyApp),
        matchesGoldenFile('../docs/previews/${name}_packet_details.png'),
      );
    });

    testWidgets('$name dashboard panel previews', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final client = _PreviewClient();
      final panels = <String, Widget>{
        'connection': ConnectionPanel(client: client),
        'connectivity': EthernetPanel(
          client: client,
          report: client.report,
          connectivityReportPending: false,
          waitingForCarrier: false,
          onSetLinkEnabled: (_) async {},
          initiallyExpanded: true,
        ),
        'diagnostics': DiagnosticsPanel(
          client: client,
          report: client.report,
          lastDiagnosticsReport: client.report,
          expanded: true,
          onToggle: () {},
        ),
        'lldp': LldpPanel(
          report: client.report,
          expanded: true,
          onToggle: () {},
        ),
      };

      for (final entry in panels.entries) {
        final body = SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: entry.value,
        );
        await tester.pumpWidget(
          platform == TargetPlatform.android
              ? MaterialApp(
                  theme: ThemeData(platform: platform),
                  home: Scaffold(body: body),
                )
              : CupertinoApp(
                  home: Theme(
                    data: ThemeData(platform: platform),
                    child: CupertinoPageScaffold(child: body),
                  ),
                ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byWidget(entry.value),
          matchesGoldenFile('../docs/previews/${name}_${entry.key}.png'),
        );
      }
    });
  }
}

/// Gives previews fixed tester data without Bluetooth hardware.
class _PreviewClient extends EtherGallopClient {
  final _report = const EtherGallopReport(
    revision: 1,
    version: 2,
    data: {
      'connection': {
        'linkUp': true,
        'ipv4': {
          'configured': true,
          'dhcp': {
            'valid': true,
            'ip': '192.0.2.10',
            'gateway': '192.0.2.1',
            'netmask': '255.255.255.0',
            'dnsMain': '1.1.1.1',
            'dnsBackup': '8.8.8.8',
            'leaseTimeS': 3600,
            'renewTimeS': 1800,
            'rebindTimeS': 3150,
          },
        },
        'ipv6': {
          'configured': true,
          'address': '2001:db8::10',
          'linkLocalAddress': 'fe80::10',
          'router': 'fe80::1',
          'routerLifetimeS': 1800,
          'raSeen': true,
          'raManaged': false,
          'raOther': true,
          'dhcp6Enabled': true,
          'dnsMain': '2001:4860:4860::8888',
        },
      },
      'netdiag': {
        'ipv4': {
          'state': 'complete',
          'pingGateway': {
            'ran': true,
            'sent': 4,
            'received': 4,
            'rttAvgMs': 2.3,
          },
          'ping1111': {'ran': true, 'sent': 4, 'received': 4, 'rttAvgMs': 11.2},
          'tcpGoogle80': {'ran': true, 'ok': true},
          'stun': {'ran': true, 'sent': 4, 'received': 4, 'lossPct': 0},
        },
      },
      'lldp': {
        'systemName': 'switch-01',
        'portDescription': 'Ethernet 1/12',
        'systemDescription': 'Lab switch',
        'pvidPresent': true,
        'pvid': 20,
      },
      'ptp': {
        'state': 'estimating',
        'statusCode': 0,
        'detected': true,
        'sampleValid': true,
        'masterValid': true,
        'gmValid': true,
        'observedBest': true,
        'offsetValid': true,
        'delayValid': true,
        'rateValid': true,
        'ptpTimeValid': true,
        'announceValid': true,
        'localId': '001122fffe334455',
        'masterId': 'aabbccfffe667788',
        'gmId': 'aabbccfffe667788',
        'masterPortNumber': 1,
        'domain': 0,
        'transportSpecific': 0,
        'profile': 'default',
        'lastRxAgeMs': 120,
        'offsetNs': 2300,
        'pathDelayNs': 84000,
        'ratePpb': 3.2,
        'localPtpTimeNs': '1790000000123456789',
        'syncCount': 40,
        'followUpCount': 40,
        'delayReqCount': 8,
        'delayRespCount': 8,
        'announceCount': 3,
        'announce': {
          'priority1': 128,
          'priority2': 128,
          'clockClass': 248,
          'clockAccuracy': 254,
          'offsetScaledLogVariance': 65535,
          'stepsRemoved': 0,
          'utcOffset': 37,
          'timeTraceable': false,
          'frequencyTraceable': false,
          'ptpTimescale': true,
        },
        'timestampMode': 'software/receive-task',
      },
    },
  );

  late final _records = [
    for (var sequence = 1; sequence <= 4; sequence++)
      CaptureRecord(
        sequence: sequence,
        timestampUs: sequence * 1000000,
        originalLength: _frame.length,
        direction: sequence.isOdd ? 0 : 1,
        truncated: false,
        bytes: Uint8List.fromList(_frame),
      ),
  ];

  @override
  DeviceStatus get status => DeviceStatus.connected;

  @override
  BleStatus get bluetoothStatus => BleStatus.ready;

  @override
  String? get deviceName => 'EtherGallop';

  @override
  List<DeviceCandidate> get devices => const [];

  @override
  EtherGallopReport get report => _report;

  @override
  String? get errorMessage => null;

  @override
  bool get diagnosticsRequested => false;

  @override
  bool get connectivityActionBusy => false;

  @override
  bool get captureSupported => true;

  @override
  bool get captureBusy => false;

  @override
  CaptureStatus get captureStatus => const CaptureStatus(
    active: false,
    sessionId: 1,
    observed: 4,
    queued: 4,
    overflowDropped: 0,
    transmitted: 4,
    transportDiscarded: 0,
    queueDepth: 0,
    queueCapacity: 32,
  );

  @override
  List<CaptureRecord> get captureRecords => _records;

  @override
  int? get captureFirstTimestampUs => _records.first.timestampUs;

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
  Future<void> initialize() async {}

  @override
  Future<void> refreshCaptureStatus() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _frame = <int>[
  0x02,
  0,
  0,
  0,
  0,
  2,
  0x06,
  0,
  0,
  0,
  0,
  1,
  0x08,
  0,
  0x45,
  0,
  0,
  0x2b,
  0,
  1,
  0x40,
  0,
  0x40,
  0x06,
  0,
  0,
  0xc0,
  0,
  2,
  1,
  0xc6,
  0x33,
  0x64,
  2,
  0x30,
  0x39,
  0,
  0x50,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0x50,
  0x18,
  0x20,
  0,
  0,
  0,
  0,
  0,
  0x48,
  0x69,
  0x21,
];
