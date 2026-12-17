import '../../fixtures/reports.dart';

import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;
import 'package:ethergallop/features/dashboard/tester_panel.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:ethergallop/features/dashboard/dashboard_page.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/features/dashboard/dashboard_diagnostics_panels.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:file_picker/file_picker.dart';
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
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv6: pb.Ipv6(
            addressId: 12,
            address: '2001:0db8:0:0:0:0:0:10',
            linkLocalAddress: 'fe80::10',
            router: 'fe80::1',
            routerLifetimeS: 1800,
            raSeen: true,
            raManaged: false,
            raOther: true,
            dhcp6Enabled: true,
            dnsMain: '2001:db8::53',
          ),
        ),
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
    expect(find.byType(Divider), findsNWidgets(2));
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

    client.currentReport = EtherGallopReport(
      connection: pb.Connection(
        enabled: false,
        linkUp: false,
        linkId: 0,
        ipv6: pb.Ipv6(addressId: 0, address: ''),
      ),
    );
    client.notifyListeners();
    await tester.pump();
    expect(find.text('2001:db8::10'), findsNothing);
    expect(ipv6Detail, findsNothing);
    expect(find.text('SLAAC IP'), findsOneWidget);
  });

  testWidgets('diagnostics show each current pass and clear on link loss', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()..connected = true;
    addTearDown(client.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: DashboardPage(client: client),
      ),
    );
    final button = find.widgetWithText(FilledButton, 'Run diagnostics');
    final spinner = find.descendant(
      of: button,
      matching: find.byType(CircularProgressIndicator),
    );
    Future<void> publish(pb.Family? v4, pb.Family? v6) async {
      client.currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: v4 != null,
          linkId: v4 == null ? 0 : 1,
          ipv4: pb.Ipv4(addressId: v4?.addressId),
          ipv6: pb.Ipv6(addressId: v6?.addressId),
        ),
        ipv4: v4,
        ipv6: v6,
      );
      client.notifyListeners();
      await tester.pump();
    }

    final v6 = completeFamily(2, 3, ipv6: true);
    await publish(completeFamily(1, 1), v6);
    expect(find.text('Internet ping'), findsNWidgets(2));
    expect(find.text('DNS TCP :80'), findsNWidgets(2));
    expect(
      tester.getTopLeft(find.text('Captive portal')).dy,
      greaterThan(tester.getBottomLeft(find.text('Internet ping').last).dy),
    );
    final familyDivider = find.descendant(
      of: find.byType(DiagnosticsPanel),
      matching: find.byType(Divider),
    );
    expect(familyDivider, findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    final partial = completeFamily(1, 2)
      ..state = pb.Family_State.PENDING
      ..pingGateway.rttAvgMs = 99
      ..tcpGoogle80 = pb.Tcp(state: pb.TestState.RUNNING)
      ..pmtud = pb.PathMtu(state: pb.TestState.FAILED, pmtu: 1400);
    await publish(partial, v6);
    expect(find.text('99.0 ms'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(spinner, findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(find.text('IP diagnostics'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('2001:db8::1'), findsOneWidget);
    expect(find.text('External IPv4'), findsOneWidget);
    expect(find.text('External IPv6'), findsOneWidget);
    expect(find.text('Uptime at test'), findsNWidgets(2));
    expect(find.text('0.100 s'), findsNWidgets(2));
    expect(familyDivider, findsOneWidget);
    expect(find.text('192.0.2.1'), findsOneWidget);
    expect(find.text('1400 bytes'), findsNothing);
    await publish(null, null);
    expect(find.text('99.0 ms'), findsNothing);
    expect(find.text('2001:db8::1'), findsNothing);
    expect(spinner, findsNothing);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('IPv6 fits inline or moves intact below on ${platform.name}', (
      tester,
    ) async {
      const address = 'fe80::bcf9:fcff:fecc:2349';
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: const Center(
            child: SizedBox(
              width: 440,
              child: Column(
                children: [
                  DashboardDataRow(
                    label: 'SLAAC IP',
                    value: address,
                    ipv6Address: true,
                  ),
                  DashboardDataRow(
                    label: 'External IPv6',
                    value: '::1',
                    ipv6Address: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final long = find.text(address);
      final short = find.text('::1');
      expect(
        tester.getTopLeft(long).dy,
        tester.getBottomLeft(find.text('SLAAC IP')).dy + 4,
      );
      expect(
        tester.getCenter(short).dy,
        tester.getCenter(find.text('External IPv6')).dy,
      );
      expect(tester.getTopRight(long).dx, tester.getTopRight(short).dx);
      expect(tester.getSize(long).height, tester.getSize(short).height);
      expect(tester.widget<Text>(long).textAlign, TextAlign.right);
    });

    testWidgets('OTA controls fit a narrow ${platform.name} dashboard', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const version = 'v0.67.123-abc123456789';
      final client = _FakeEtherGallopClient()
        ..connected = true
        ..currentReport = EtherGallopReport(
          identity: pb.Identity(firmwareVersion: version),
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

  testWidgets('Firmware picker forwards only a local .bin selection', (
    tester,
  ) async {
    final previous = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = previous);
    final picker = _FirmwarePicker();
    FilePickerPlatform.instance = picker;
    final client = _FakeEtherGallopClient()
      ..connected = true
      ..otaIsSupported = true
      ..currentReport = EtherGallopReport(identity: pb.Identity());
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: ConnectionPanel(client: client))),
    );
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();

    Future<void> choose(String? uri) async {
      picker.selection = uri == null ? null : _PickedFile(Uri.parse(uri));
      await tester.tap(find.byKey(const ValueKey('firmware-update-button')));
      await tester.pumpAndSettle();
    }

    await choose(null);
    await choose('file:///tmp/image.txt');
    expect(find.text('Choose a .bin firmware file.'), findsOneWidget);
    await choose('content://provider/image.bin');
    expect(find.text('Could not access that file.'), findsOneWidget);
    await choose('file:///tmp/image.BIN');
    expect(client.firmwarePaths, ['/tmp/image.BIN']);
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

final class _PickedFile extends PlatformFile {
  _PickedFile(this.uri);

  @override
  final Uri uri;

  @override
  String get name => uri.pathSegments.last;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FirmwarePicker extends FilePickerPlatform {
  PlatformFile? selection;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    expect(type, FileType.custom);
    expect(allowedExtensions, ['bin']);
    return selection;
  }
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

  final firmwarePaths = <String>[];

  @override
  Future<void> startFirmwareUpdate(String path) async => firmwarePaths.add(path);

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
