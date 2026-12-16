import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:ethergallop/features/dashboard/dashboard_page.dart';
import 'package:ethergallop/features/dashboard/dashboard_connectivity_panels.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/features/dashboard/dashboard_diagnostics_panels.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Connectivity opens IPv4 and IPv6 together or separately', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      ..connected = true
      ..currentReport = const EtherGallopReport(
        version: 2,
        revision: 1,
        data: {
          'connection': {
            'linkUp': true,
            'ipv4': {'configured': false, 'dhcp': null},
            'ipv6': {
              'configured': true,
              'address': '2001:0db8:0:0:0:0:0:10',
              'linkLocalAddress': 'fe80::10',
              'router': 'fe80::1',
              'routerLifetimeS': 1800,
              'raSeen': true,
              'raManaged': false,
              'raOther': true,
              'dhcp6Enabled': true,
              'dnsMain': '2001:db8::53',
            },
          },
        },
      );
    addTearDown(client.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: DashboardPage(client: client),
      ),
    );
    Future<void> toggle(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump();
    }

    final ipv4Detail = find.text('No DHCPv4 lease available.');
    final ipv6Detail = find.text('fe80::10');
    expect(find.text('DHCP IP'), findsOneWidget);
    expect(find.text('SLAAC IP'), findsOneWidget);
    expect(find.text('2001:db8::10'), findsOneWidget);
    expect(ipv4Detail, findsNothing);
    expect(ipv6Detail, findsNothing);

    await toggle('IPv6');
    expect(ipv4Detail, findsNothing);
    expect(ipv6Detail, findsOneWidget);
    await toggle('IPv6');
    expect(ipv6Detail, findsNothing);

    await toggle('Connectivity');
    expect(ipv4Detail, findsOneWidget);
    expect(ipv6Detail, findsOneWidget);
    expect(find.text('Stateless DHCPv6 enabled'), findsOneWidget);
    expect(find.text('2001:db8::53'), findsOneWidget);

    await toggle('IPv4');
    expect(ipv4Detail, findsNothing);
    expect(ipv6Detail, findsOneWidget);
    await toggle('IPv6');
    expect(ipv6Detail, findsNothing);
    expect(find.text('2001:db8::10'), findsOneWidget);
    await toggle('IPv4');
    expect(ipv4Detail, findsOneWidget);
    expect(ipv6Detail, findsNothing);

    await toggle('Connectivity');
    expect(ipv4Detail, findsNothing);
    expect(ipv6Detail, findsNothing);
    await toggle('Connectivity');
    expect(ipv4Detail, findsOneWidget);
    expect(ipv6Detail, findsOneWidget);

    client.currentReport = const EtherGallopReport(
      version: 2,
      revision: 2,
      data: {
        'connection': {
          'linkUp': false,
          'ipv4': {'configured': false, 'dhcp': null},
          'ipv6': {'configured': false, 'address': ''},
        },
      },
    );
    client.notifyListeners();
    await tester.pump();
    expect(find.text('2001:db8::10'), findsNothing);
    expect(ipv6Detail, findsNothing);
    expect(find.text('SLAAC IP'), findsOneWidget);
  });

  testWidgets('diagnostics retain results until the next Ethernet link', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()..connected = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: DashboardPage(client: client),
      ),
    );
    addTearDown(client.dispose);
    var revision = 0;
    Future<void> publish({
      bool linkUp = true,
      String? state,
      double rttMs = 5,
      bool tcpFailed = true,
    }) async {
      client.currentReport = EtherGallopReport(
        version: 2,
        revision: ++revision,
        data: {
          'connection': {
            'linkUp': linkUp,
            'ipv4': {'configured': state != null},
            'ipv6': {'configured': false},
          },
          'netdiag': state == null
              ? null
              : {
                  'uptimeS': revision,
                  'ipv4': {
                    'state': state,
                    'pingGateway': {
                      'ran': true,
                      'sent': 1,
                      'received': 1,
                      'rttAvgMs': rttMs,
                    },
                    'tcpGoogle80': {'ran': true, 'ok': !tcpFailed},
                    'externalIp': {
                      'ran': true,
                      'ok': true,
                      'address': '192.0.2.9',
                    },
                    'pmtud': {'ran': true, 'ok': false, 'pmtu': 1400},
                  },
                  'ipv6': {
                    'state': 'complete',
                    'externalIp': {
                      'ran': true,
                      'ok': true,
                      'address': '2001:db8::1',
                    },
                  },
                },
        },
      );
      client.notifyListeners();
      await tester.pump();
    }

    final panel = find.byType(DiagnosticsPanel);
    final button = find.widgetWithText(FilledButton, 'Run diagnostics');
    final spinner = find.descendant(
      of: button,
      matching: find.byType(CircularProgressIndicator),
    );
    final blankValues = find.descendant(of: panel, matching: find.text('—'));
    final failed = find.descendant(of: panel, matching: find.text('Failed'));

    await publish(linkUp: false);
    expect(blankValues, findsNWidgets(6));
    expect(failed, findsNothing);
    final idleButtonTop = tester.getTopLeft(button).dy;

    await publish(state: 'pending', rttMs: 99);
    expect(blankValues, findsNWidgets(6));
    expect(failed, findsNothing);
    expect(spinner, findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(tester.getTopLeft(button).dy, idleButtonTop);

    await publish(state: 'complete');
    expect(find.text('5.0 ms'), findsOneWidget);
    expect(failed, findsOneWidget);
    expect(spinner, findsNothing);
    final completedButtonTop = tester.getTopLeft(button).dy;

    await publish(state: 'pending', rttMs: 99);
    expect(find.text('5.0 ms'), findsOneWidget);
    expect(find.text('99.0 ms'), findsNothing);
    expect(failed, findsOneWidget);
    expect(spinner, findsOneWidget);
    expect(tester.getTopLeft(button).dy, completedButtonTop);

    await publish(state: 'complete', rttMs: 8, tcpFailed: false);
    expect(find.text('5.0 ms'), findsNothing);
    expect(find.text('8.0 ms'), findsOneWidget);
    expect(failed, findsNothing);

    await publish(linkUp: false);
    expect(find.text('8.0 ms'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await publish();
    expect(find.text('8.0 ms'), findsNothing);
    expect(blankValues, findsNWidgets(6));
    expect(failed, findsNothing);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await publish(state: 'complete', rttMs: 12);
    expect(find.text('12.0 ms'), findsOneWidget);
    await tester.tap(find.text('IP diagnostics'));
    await tester.pumpAndSettle();
    expect(find.text('IPv4 192.0.2.9'), findsOneWidget);
    expect(find.textContaining('2001:db8::1'), findsNothing);
    expect(find.text('1400 bytes'), findsNothing);

    client.connected = false;
    client.currentReport = null;
    client.notifyListeners();
    await tester.pump();
    expect(find.text('IPv4 192.0.2.9'), findsOneWidget);
    expect(spinner, findsNothing);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('OTA controls fit a narrow ${platform.name} dashboard', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const version = 'v0.67.123-abc123456789';
      final client = _FakeEtherGallopClient()
        ..connected = true
        ..currentReport = const EtherGallopReport(
          version: 1,
          revision: 1,
          data: {'firmwareVersion': version},
        )
        ..otaIsSupported = true
        ..otaIsBusy = true
        ..otaFraction = 0.4
        ..otaStatusMessage = 'Transferring firmware';
      final panel = ConnectionPanel(client: client);
      final isAndroid = platform == TargetPlatform.android;
      await tester.pumpWidget(
        isAndroid
            ? MaterialApp(
                theme: ThemeData(platform: platform),
                home: Scaffold(body: panel),
              )
            : CupertinoApp(home: CupertinoPageScaffold(child: panel)),
      );

      await tester.tap(find.byTooltip('Expand tester details'));
      await tester.pumpAndSettle();
      final update = find.byKey(const ValueKey('firmware-update-button'));
      final updateIcon = find.descendant(
        of: update,
        matching: find.byIcon(
          isAndroid ? Icons.system_update_alt : CupertinoIcons.arrow_up_circle,
        ),
      );
      expect(updateIcon, findsOneWidget);
      expect(tester.widget<DashboardActionButton>(update).onPressed, isNull);
      final versionParagraph = tester.renderObject<RenderParagraph>(
        find.text(version),
      );
      expect(versionParagraph.didExceedMaxLines, isFalse);
      expect(
        versionParagraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: version.length),
        ),
        hasLength(1),
      );
      expect(
        tester.getRect(find.text(version)).right,
        lessThan(tester.getRect(update).left),
      );
      expect(find.text('Transferring firmware'), findsOneWidget);

      final progress = isAndroid
          ? find.byType(LinearProgressIndicator)
          : find.byType(CNProgressIndicator);
      final progressWidget = tester.widget(progress);
      final tint = CupertinoColors.activeBlue.resolveFrom(
        tester.element(progress),
      );
      if (progressWidget is LinearProgressIndicator) {
        expect(progressWidget.value, 0.4);
        expect(progressWidget.color, tint);
      } else {
        expect((progressWidget as CNProgressIndicator).value, 0.4);
        expect(progressWidget.tint, tint);
      }
      final cancel = find.byKey(
        const ValueKey('firmware-update-cancel-button'),
      );
      expect(
        tester.widget<DashboardActionButton>(cancel).color,
        const Color(0xFFB45309),
      );
      expect(
        tester.widget<Text>(find.text('Cancel')).style?.color,
        dashboardActionForegroundColor(tester.element(cancel)),
      );
      expect(tester.getCenter(cancel).dy, tester.getCenter(progress).dy);
      expect(
        tester.getRect(cancel).left,
        greaterThan(tester.getRect(progress).right),
      );
      await tester.tap(cancel);
      await tester.pump();
      expect(client.cancelFirmwareCalls, 1);

      client.otaIsBusy = false;
      client.notifyListeners();
      await tester.pumpAndSettle();
      expect(tester.widget<DashboardActionButton>(update).onPressed, isNotNull);
      expect(
        tester.widget<DashboardActionButton>(update).color,
        CupertinoColors.activeBlue.resolveFrom(tester.element(update)),
      );
      expect(tester.widget<Icon>(updateIcon).color, CupertinoColors.white);
    });
  }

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
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.text('IPv6'), findsOneWidget);
    expect(find.text('DHCP status'), findsNothing);
    expect(find.text('No DHCPv4 lease available.'), findsNothing);

    await tester.tap(find.text('Connectivity'));
    await tester.pumpAndSettle();
    expect(find.text('IPv4'), findsOneWidget);
    expect(
      find.text('Connect to a tester to see link and lease details.'),
      findsOneWidget,
    );
    expect(find.text('No IPv6 connection details available.'), findsOneWidget);
    expect(find.byType(TextButton), findsWidgets);

    await tester.ensureVisible(find.text('Find tester'));
    await tester.tap(find.text('Find tester'));
    await tester.pump();
    expect(client.scanCalls, 1);
    expect(tester.takeException(), isNull);
  });
}

class _FakeEtherGallopClient extends Fake
    with ChangeNotifier
    implements EtherGallopClient {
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
  EtherGallopReport? get report => currentReport;

  EtherGallopReport? currentReport;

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
}
