import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/app/main.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import '../../fixtures/fake_tester_client.dart';

void main() {
  testWidgets('shows tester dashboard and starts a scan', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient();
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('EtherGallop'), findsNothing);
    expect(find.text('Connectivity'), findsOneWidget);
    expect(find.text('Flush Address'), findsOneWidget);
    expect(find.text('DHCP IP'), findsOneWidget);
    for (final heading in ['IPv4 tests', 'IPv6 tests']) {
      final label = tester.widget<Text>(find.text(heading));
      expect(label.style!.color!.toARGB32(), 0xffffffff);
    }
    expect(find.text('No tester connected'), findsOneWidget);
    expect(
      tester
          .widget<CupertinoButton>(
            find.ancestor(
              of: find.text('Flush Address'),
              matching: find.byType(CupertinoButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<CupertinoButton>(
            find.ancestor(
              of: find.text('Run diagnostics'),
              matching: find.byType(CupertinoButton),
            ),
          )
          .onPressed,
      isNull,
    );

    await tester.ensureVisible(find.text('Find tester'));
    await tester.tap(find.text('Find tester'));
    await tester.pump();

    expect(client.scanStarted, isTrue);
    expect(find.text('Stop scanning'), findsOneWidget);
    // Let the native tab bar's platform-view guard finish in this test file.
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets(
    'DHCP option details preserve repeats and decode readable values',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final dnsOption = pb.DhcpOption(
        code: 6,
        originalLength: 4,
        value: [192, 0, 2, 53],
      );
      final client = FakeTesterClient()
        ..currentStatus = DeviceStatus.connected
        ..currentReport = EtherGallopReport(
          connection: pb.Connection(
            enabled: true,
            linkUp: true,
            linkId: 1,
            ipv4: pb.Ipv4(
              addressId: 11,
              dhcp: pb.Lease(ip: '192.0.2.10', netmask: '255.255.255.128'),
            ),
            ipv6: pb.Ipv6(
              addressId: 12,
              address: '2001:db8::1',
              prefixLength: 64,
            ),
          ),
          options: pb.Options(
            addressId: 11,
            rawOptions: [
              dnsOption,
              dnsOption,
              pb.DhcpOption(code: 15, originalLength: 4, value: [0x65, 0x64]),
            ],
          ),
        );
      await tester.pumpWidget(
        MyApp(platform: TargetPlatform.iOS, client: client),
      );
      final v4 = tester.widget<Text>(find.text('192.0.2.10/25'));
      final v6 = tester.widget<Text>(find.text('2001:db8::1/64'));
      expect(v6.style!.fontSize, v4.style!.fontSize! - 1);
      await tester.tap(find.text('Connectivity'));
      await tester.pumpAndSettle();
      expect(find.text('Raw DHCP options (3)'), findsOneWidget);
      await tester.tap(find.text('Raw DHCP options (3)'));
      await tester.pumpAndSettle();
      expect(find.text('DNS Servers (0x06)'), findsNWidgets(2));
      expect(find.text('4 bytes'), findsNWidgets(2));
      expect(find.text('192.0.2.53'), findsNWidgets(2));
      expect(find.text('Domain Name (0x0f)'), findsOneWidget);
      expect(find.text('4 bytes · truncated'), findsOneWidget);
      expect(find.text('65 64'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows the dashboard on an 11-inch iPad portrait viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(834, 1194);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    expect(find.text('Connectivity'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard scrolls LLDP above the bottom tab bar', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);

    final client = FakeTesterClient()
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
        lldp: pb.Neighbor(
          systemName: 'Switch'.codeUnits,
          portDescription: 'Port 1'.codeUnits,
          pvid: 10,
          vlanName: 'Office'.codeUnits,
          ttlS: 120,
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final dashboardScroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );
    expect(dashboardScroll.padding, const EdgeInsets.fromLTRB(20, 20, 20, 100));
    await tester.ensureVisible(find.text('LLDP neighbor'));
    expect(find.text('Office'), findsOneWidget);
    final vlanTop = tester.getTopLeft(find.text('VLAN ID')).dy;
    await tester.tap(find.text('LLDP neighbor'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('VLAN ID')).dy, vlanTop);
    expect(find.text('Office'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Description')).dy, greaterThan(vlanTop));
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();

    final lldpBottom = tester.getRect(find.text('TTL')).bottom;
    final tabTop = tester.getRect(find.byType(CNTabBar)).top;
    expect(lldpBottom, lessThan(tabTop - 20));
  });

  testWidgets('dashboard panels expand and retain state across tabs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    expect(find.text('Flush Address'), findsOneWidget);
    await tester.tap(find.text('Connectivity'));
    await tester.pumpAndSettle();
    expect(find.text('Flush Address'), findsOneWidget);
    expect(find.text('IPv4'), findsOneWidget);

    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Status'));
    await tester.pumpAndSettle();
    expect(find.text('Flush Address'), findsOneWidget);
    expect(find.text('IPv4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('panel first row stays aligned when expanded', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    for (final panel in [
      (title: 'Connectivity', summary: 'Link', detail: 'Link'),
      (
        title: 'IP diagnostics',
        summary: 'IPv4 tests',
        detail: 'No diagnostics report yet.',
      ),
      (
        title: 'LLDP neighbor',
        summary: 'No LLDP neighbor detected.',
        detail: 'No LLDP neighbor detected.',
      ),
    ]) {
      final title = find.text(panel.title);
      await tester.ensureVisible(title);
      final collapsedOffset =
          tester.getTopLeft(find.text(panel.summary)).dy -
          tester.getTopLeft(title).dy;

      await tester.tap(title);
      await tester.pumpAndSettle();
      final expandedOffset =
          tester.getTopLeft(find.text(panel.detail)).dy -
          tester.getTopLeft(title).dy;
      expect(expandedOffset, collapsedOffset, reason: panel.title);

      await tester.tap(title);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('expanding Connectivity keeps its title in place', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    final title = find.text('Connectivity');
    final titleTopBefore = tester.getTopLeft(title).dy;
    await tester.tap(title);
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(title).dy, titleTopBefore);
  });

  testWidgets('expanding Connectivity does not grow its header bounds', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    final title = find.text('Connectivity');
    final headerButton = find.ancestor(
      of: title,
      matching: find.byType(CupertinoButton),
    );
    Finder chevron(IconData icon) =>
        find.descendant(of: headerButton, matching: find.byIcon(icon));
    final collapsedHeight = tester.getRect(headerButton).height;
    expect(chevron(CupertinoIcons.chevron_down), findsOneWidget);

    for (var iteration = 0; iteration < 3; iteration++) {
      await tester.tap(chevron(CupertinoIcons.chevron_down));
      await tester.pumpAndSettle();
      expect(find.text('IPv4'), findsOneWidget);
      expect(chevron(CupertinoIcons.chevron_up), findsOneWidget);
      expect(
        tester.getRect(headerButton).height,
        lessThanOrEqualTo(collapsedHeight),
      );

      await tester.tap(chevron(CupertinoIcons.chevron_up));
      await tester.pumpAndSettle();
      expect(find.text('IPv4'), findsOneWidget);
      expect(find.text('No DHCPv4 lease available.'), findsNothing);
      expect(chevron(CupertinoIcons.chevron_down), findsOneWidget);
      expect(
        tester.getRect(headerButton).height,
        lessThanOrEqualTo(collapsedHeight),
      );
    }
  });

  testWidgets(
    'diagnostics button keeps its size and shows a spinner beside its label',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final client = FakeTesterClient()
        ..currentStatus = DeviceStatus.connected
        ..currentReport = EtherGallopReport(
          connection: pb.Connection(
            enabled: true,
            linkUp: true,
            linkId: 1,
            ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
          ),
        );
      await tester.pumpWidget(
        MyApp(platform: TargetPlatform.iOS, client: client),
      );

      Finder buttonClip(Finder child) =>
          find.ancestor(of: child, matching: find.byType(ClipPath)).first;

      final findTesterWidth = tester
          .getSize(buttonClip(find.text('Find another tester')))
          .width;
      final diagnosticsClip = buttonClip(find.text('Run diagnostics'));
      final diagnosticsWidth = tester.getSize(diagnosticsClip).width;
      expect(diagnosticsWidth, findTesterWidth);
      final lldpTopBefore = tester.getTopLeft(find.text('LLDP neighbor')).dy;

      await tester.tap(find.text('Run diagnostics'));
      await tester.pump();

      expect(client.diagnosticsRequested, isTrue);
      expect(find.text('Run diagnostics'), findsOneWidget);
      final spinner = find.byType(CupertinoActivityIndicator);
      expect(spinner, findsOneWidget);
      expect(tester.getSize(buttonClip(spinner)).width, diagnosticsWidth);
      expect(
        tester
            .widget<CupertinoButton>(
              find.ancestor(
                of: spinner,
                matching: find.byType(CupertinoButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.text('The report updates when the pass completes.'),
        findsNothing,
      );
      expect(tester.getTopLeft(find.text('LLDP neighbor')).dy, lldpTopBefore);
    },
  );

  testWidgets('connected status pane follows the three dashboard panels', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient()..currentStatus = DeviceStatus.connected;
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    final connectivityTop = tester.getTopLeft(find.text('Connectivity')).dy;
    final diagnosticsTop = tester.getTopLeft(find.text('IP diagnostics')).dy;
    final lldpTop = tester.getTopLeft(find.text('LLDP neighbor')).dy;
    final connectionTop = tester
        .getTopLeft(find.text('Loading tester details…').first)
        .dy;
    expect(connectivityTop, lessThan(diagnosticsTop));
    expect(diagnosticsTop, lessThan(lldpTop));
    expect(lldpTop, lessThan(connectionTop));
  });

  testWidgets('tester title uses the same inset as other panel titles', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
        identity: pb.Identity(deviceName: 'Bench Tester'),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    final connectivity = find.text('Connectivity');
    final testerTitle = find.text('Bench Tester');
    final connectivityPanel = find.ancestor(
      of: connectivity,
      matching: find.byType(DashboardPanel),
    );
    final testerPanel = find.ancestor(
      of: testerTitle,
      matching: find.byType(DashboardPanel),
    );
    final connectivityInset =
        tester.getTopLeft(connectivity) - tester.getTopLeft(connectivityPanel);
    final testerInset =
        tester.getTopLeft(testerTitle) - tester.getTopLeft(testerPanel);
    expect(testerInset.dx, connectivityInset.dx);
    expect(testerInset.dy, connectivityInset.dy);
    await tester.ensureVisible(testerTitle);
    await tester.pumpAndSettle();
    final titleTop = tester.getTopLeft(testerTitle).dy;
    await tester.tapAt(Offset(tester.getCenter(testerTitle).dx, titleTop - 8));
    await tester.pumpAndSettle();
    expect(find.text('Board'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('editing a target keeps previous run targets and the connection', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        identity: pb.Identity(
          deviceName: 'Bench Tester',
          pingIpv4: '1.1.1.1',
          pingIpv6: '2606:4700:4700::1111',
          dnsTcpHost: 'google.com',
        ),
        ipv4: pb.Family(
          state: pb.Family_State.COMPLETE,
          pingTarget: '192.0.2.1',
          dnsTcpHost: 'old.example',
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    expect(find.text('Internet ping'), findsOneWidget);
    expect(find.text('DNS TCP :80'), findsOneWidget);
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
    expect(find.text('IPv4 ping'), findsOneWidget);
    expect(find.text('IPv6 ping'), findsOneWidget);
    expect(find.text('DNS/TCP :80 test target'), findsOneWidget);
    final host = find.byKey(const ValueKey('tester-set_dns80-field'));
    await tester.ensureVisible(host);
    await tester.enterText(host, 'lab.example');
    await tester.pump();
    final save = find.byKey(const ValueKey('tester-save-button'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(client.targetWrites, ['set_dns80 lab.example']);
    expect(client.identityPinCalls, isEmpty);
    expect(client.disconnectCalls, 0);
    await tester.ensureVisible(find.text('IP diagnostics'));
    await tester.tap(find.text('IP diagnostics'));
    await tester.pumpAndSettle();
    expect(find.text('Internet ping'), findsOneWidget);
    expect(find.text('192.0.2.1'), findsOneWidget);
    expect(find.text('DNS Ping'), findsOneWidget);
    expect(find.text('old.example'), findsOneWidget);
  });

  testWidgets('tester identity waits for Save and warns before disconnect', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentDeviceName = 'EtherGallop'
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
        identity: pb.Identity(
          deviceName: 'Bench Tester',
          firmwareVersion: '1.4.0',
          boardVersion: 'Board rev 2',
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();

    expect(find.text('Diagnostic targets'), findsNothing);
    expect(find.text('Bench Tester'), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is DashboardDataRow && widget.label == 'Tester',
      ),
      findsNothing,
    );
    expect(find.text('Board rev 2'), findsOneWidget);
    expect(find.text('Ethernet MAC'), findsNothing);
    expect(find.text('1.4.0'), findsOneWidget);
    final name = find.byKey(const ValueKey('tester-name-field'));
    final pin = find.byKey(const ValueKey('tester-pin-field'));
    expect(name, findsOneWidget);
    expect(pin, findsOneWidget);
    await tester.enterText(name, 'New Bench');
    await tester.enterText(pin, '000007');
    await tester.pump();
    expect(client.identityNameCalls, isEmpty);
    expect(client.identityPinCalls, isEmpty);

    final save = find.byKey(const ValueKey('tester-save-button'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(client.identityCombinedCalls, [('New Bench', '000007')]);
    expect(
      find.text(
        'Tester disconnected. Reconnect and pair again using the new PIN. If pairing fails, remove its old Bluetooth pairing first.',
      ),
      findsOneWidget,
    );
    final disconnect = find.byKey(const ValueKey('tester-disconnect-button'));
    await tester.ensureVisible(disconnect);
    await tester.pumpAndSettle();
    expect(disconnect, findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Disconnect')).style?.color,
      CupertinoColors.white,
    );
    await tester.tap(disconnect);
    await tester.pumpAndSettle();
    expect(client.disconnectCalls, 1);
  });

  testWidgets(
    'iOS keeps tabs behind the keyboard and resolves IPv6 via Swift',
    (tester) async {
      const channel = MethodChannel('horse.ip.ethergallop/dns');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'lookupIPv6');
        expect(call.arguments, 'v6.example');
        return ['fe80::1', '2001:db8::42'];
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      addTearDown(tester.view.resetViewInsets);

      final client = FakeTesterClient()
        ..currentStatus = DeviceStatus.connected
        ..currentReport = EtherGallopReport(
          identity: pb.Identity(
            deviceName: 'Bench',
            pingIpv4: '1.1.1.1',
            pingIpv6: '2001:db8::1',
            dnsTcpHost: 'lab.example',
          ),
        );
      await tester.pumpWidget(
        MyApp(platform: TargetPlatform.iOS, client: client),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Expand tester details'));
      await tester.pumpAndSettle();

      final tabs = find.byType(CNTabBar);
      final field = find.byKey(const ValueKey('tester-set_ping6-field'));
      final bottom = tester.getBottomLeft(tabs).dy;
      await tester.ensureVisible(field);
      await tester.enterText(field, 'v6.example');
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(
        bottom: 250 * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(tabs).dy, bottom);
      expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(bottom - 250));

      await tester.testTextInput.receiveAction(TextInputAction.done);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(
        tester.widget<CupertinoTextField>(field).controller!.text,
        '2001:db8::42',
      );
      expect(tester.getBottomLeft(tabs).dy, bottom);
      expect(client.targetWrites, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('tapping outside tester fields dismisses the keyboard', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
        identity: pb.Identity(deviceName: 'Bench Tester'),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
    for (final key in ['tester-name-field', 'tester-pin-field']) {
      final field = find.byKey(ValueKey(key));
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      await tester.tap(find.text('Board'));
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isFalse);
    }
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('tapping outside capture filter dismisses the keyboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );
    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    final filter = find.byType(CupertinoSearchTextField);
    final editable = find.descendant(
      of: filter,
      matching: find.byType(EditableText),
    );
    await tester.tap(filter);
    await tester.pump();
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    await tester.tap(find.text('Packet capture'));
    await tester.pump();
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('changing only PIN does not rewrite the tester name', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentDeviceName = 'EtherGallop'
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
        identity: pb.Identity(deviceName: 'Bench Tester'),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('tester-pin-field')),
      '000007',
    );
    await tester.pump();
    final save = find.byKey(const ValueKey('tester-save-button'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(client.identityPinCalls, ['000007']);
    expect(client.identityCombinedCalls, isEmpty);
    expect(client.identityNameCalls, isEmpty);
  });

  testWidgets(
    'report identity replaces advertised draft without enabling Save',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final client = FakeTesterClient()
        ..currentStatus = DeviceStatus.connected
        ..currentDeviceName = 'EG-ABCD';
      await tester.pumpWidget(
        MyApp(platform: TargetPlatform.iOS, client: client),
      );
      await tester.tap(find.byTooltip('Expand tester details'));
      await tester.pumpAndSettle();

      final name = find.byKey(const ValueKey('tester-name-field'));
      final save = find.byKey(const ValueKey('tester-save-button'));
      expect(find.text('Loading tester details…'), findsWidgets);
      expect(tester.widget<CupertinoTextField>(name).controller!.text, isEmpty);
      expect(tester.widget<DashboardActionButton>(save).onPressed, isNull);

      client.publishReport(
        EtherGallopReport(
          connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
          identity: pb.Identity(deviceName: 'Lab Tester North'),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<CupertinoTextField>(name).controller!.text,
        'Lab Tester North',
      );
      expect(tester.widget<DashboardActionButton>(save).onPressed, isNull);

      await tester.enterText(name, 'Renamed Tester');
      await tester.pump();
      final saveButton = tester.widget<DashboardActionButton>(save);
      final disconnect = find.byKey(const ValueKey('tester-disconnect-button'));
      expect(saveButton.onPressed, isNotNull);
      expect(saveButton.color, const Color(0xFFB45309));
      expect(saveButton.padding, const EdgeInsets.symmetric(vertical: 11));
      expect(
        tester.widget<DashboardActionButton>(disconnect).color,
        const Color(0xFFB42318),
      );
      expect(
        tester.widget<Text>(find.text('Save')).style?.color,
        CupertinoColors.white,
      );
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(tester.getSize(save).height, tester.getSize(disconnect).height);
      final flush = find.ancestor(
        of: find.text('Flush Address'),
        matching: find.byType(DashboardActionButton),
      );
      expect(tester.getSize(save).height, tester.getSize(flush).height);
      for (final button in [save, disconnect]) {
        final clip = tester.widget<ClipPath>(
          find.ancestor(of: button, matching: find.byType(ClipPath)).first,
        );
        expect(
          (clip.clipper! as ShapeBorderClipper).shape,
          isA<ContinuousRectangleBorder>(),
        );
      }
    },
  );

  testWidgets('connectivity actions dispatch from current link state', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final flushButton = tester.widget<CupertinoButton>(
      find.ancestor(
        of: find.text('Flush Address'),
        matching: find.byType(CupertinoButton),
      ),
    );
    final linkOffButton = tester.widget<CupertinoButton>(
      find.ancestor(
        of: find.text('Turn Link Off'),
        matching: find.byType(CupertinoButton),
      ),
    );
    void expectContinuousButton(String label) {
      final clip = tester.widget<ClipPath>(
        find
            .ancestor(of: find.text(label), matching: find.byType(ClipPath))
            .first,
      );
      final shape = (clip.clipper! as ShapeBorderClipper).shape;
      expect(shape, isA<ContinuousRectangleBorder>());
      expect(
        (shape as ContinuousRectangleBorder).borderRadius,
        BorderRadius.circular(14),
      );
    }

    expect(flushButton.color, const Color(0xFFB45309));
    expect(linkOffButton.color, const Color(0xFFB42318));
    expectContinuousButton('Flush Address');
    expectContinuousButton('Turn Link Off');
    expectContinuousButton('Find another tester');
    expectContinuousButton('Run diagnostics');
    await tester.tap(find.text('Flush Address'));
    await tester.pump();
    expect(client.flushAddressCalls, 1);
    await tester.tap(find.text('Turn Link Off'));
    await tester.pump();
    expect(client.linkEnabledCalls, [false]);
    client.publishReport(
      EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
      ),
    );
    await tester.pump();
    final linkOnButton = tester.widget<CupertinoButton>(
      find.ancestor(
        of: find.text('Turn Link On'),
        matching: find.byType(CupertinoButton),
      ),
    );
    expect(
      linkOnButton.color,
      CupertinoColors.activeBlue.resolveFrom(
        tester.element(find.text('Turn Link On')),
      ),
    );
    expectContinuousButton('Turn Link On');
    expect(
      tester
          .widget<CupertinoButton>(
            find.ancestor(
              of: find.text('Flush Address'),
              matching: find.byType(CupertinoButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<CupertinoButton>(
            find.ancestor(
              of: find.text('Run diagnostics'),
              matching: find.byType(CupertinoButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Turn Link On'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(client.linkEnabledCalls, [false, true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('link enable keeps native progress visible through DHCP', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final flushButton = find.ancestor(
      of: find.text('Flush Address'),
      matching: find.byType(CupertinoButton),
    );
    final flushSize = tester.getSize(flushButton);
    final flushSpinner = find.descendant(
      of: flushButton,
      matching: find.byType(CupertinoActivityIndicator),
    );
    expect(flushSpinner, findsNothing);
    expect(find.text('Updating connectivity'), findsNothing);
    final linkOn = find.text('Turn Link On');
    final linkButtonTop = tester.getTopLeft(linkOn).dy;
    await tester.tap(linkOn);
    await tester.pump();
    expect(client.linkEnabledCalls, [true]);
    expect(find.text('Updating connectivity'), findsNothing);
    expect(find.text('Flush Address'), findsOneWidget);
    expect(flushSpinner, findsOneWidget);
    expect(tester.getSize(flushButton), flushSize);
    expect(tester.getTopLeft(linkOn).dy, linkButtonTop);
    expect(
      tester
          .widget<CupertinoButton>(
            find.ancestor(of: linkOn, matching: find.byType(CupertinoButton)),
          )
          .onPressed,
      isNull,
    );
    expect(
      find.descendant(
        of: find.byType(CupertinoButton),
        matching: find.byType(CupertinoActivityIndicator),
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 2));
    client.publishReport(
      EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
      ),
    );
    await tester.pump();
    expect(find.text('Updating connectivity'), findsNothing);
    expect(flushSpinner, findsOneWidget);
    client.publishReport(
      EtherGallopReport(
        connection: pb.Connection(enabled: true, linkUp: true, linkId: 1),
      ),
    );
    await tester.pump();
    expect(find.text('Updating connectivity'), findsNothing);
    expect(flushSpinner, findsOneWidget);
    expect(tester.getTopLeft(find.text('Turn Link Off')).dy, linkButtonTop);
    client.publishReport(
      EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Updating connectivity'), findsNothing);
    expect(flushSpinner, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('flush progress stays in its button with a valid lease', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..connectivityActionBusyValue = true
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease(ip: '192.0.2.42')),
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    final flushButton = find.ancestor(
      of: find.text('Flush Address'),
      matching: find.byType(CupertinoButton),
    );
    expect(find.text('Updating connectivity'), findsNothing);
    expect(find.text('192.0.2.42'), findsOneWidget);
    expect(
      find.descendant(
        of: flushButton,
        matching: find.byType(CupertinoActivityIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.getSize(flushButton).height, greaterThan(0));
  });

  testWidgets('dashboard shortens external IPv6 addresses', (tester) async {
    final client = FakeTesterClient()
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
        ipv6: pb.Family(
          state: pb.Family_State.COMPLETE,
          externalIp: pb.ExternalIp(
            state: pb.TestState.DONE,
            address: "2001:0DB8:0:0:0:0:0:1".codeUnits,
          ),
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.text('IP diagnostics'));
    await tester.pumpAndSettle();
    expect(find.text('2001:db8::1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('structures ping and STUN packet diagnostics', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient()
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
        ipv4: pb.Family(
          pingGateway: pb.Probes(
            state: pb.TestState.DONE,
            received: 3,
            sent: 3,
            rttAvgMs: 2.5,
            rttMinMs: 2,
            rttMaxMs: 3,
            jitterMs: 0.5,
          ),
          ping1111: pb.Probes(
            state: pb.TestState.DONE,
            received: 1,
            sent: 3,
            rttAvgMs: 25,
            rttMinMs: 20,
            rttMaxMs: 30,
            jitterMs: 2,
          ),
          pingGoogle: pb.Probes(state: pb.TestState.DONE, received: 0, sent: 3),
          tcpGoogle80: pb.Tcp(state: pb.TestState.DONE, ok: false, port: 80),
          stun: pb.Probes(
            state: pb.TestState.DONE,
            received: 2,
            sent: 4,
            lossPct: 50,
            rttAvgMs: 40,
            rttMinMs: 35,
            rttMaxMs: 45,
            jitterMs: 3,
            outOfOrder: 1,
            outOfOrderPct: 25,
          ),
          state: pb.Family_State.COMPLETE,
        ),
      );

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('Loss'), findsOneWidget);
    expect(find.text('50.0%'), findsOneWidget);
    final summaryLossBar = find.byKey(
      const ValueKey('stun-packet-distribution-bar'),
    );
    expect(tester.getSize(summaryLossBar).width, greaterThan(180));
    final summaryLabel = tester.widget<Text>(find.text('DNS TCP :80'));
    expect(summaryLabel.maxLines, 1);
    expect(summaryLabel.softWrap, isFalse);
    expect(tester.getSize(find.text('DNS TCP :80')).height, lessThan(25));
    expect(
      tester.widget<Text>(find.text('50.0%')).style!.color,
      CupertinoColors.systemYellow.resolveFrom(
        tester.element(find.text('50.0%')),
      ),
    );
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('DNS TCP :80'), findsOneWidget);
    expect(find.text('DNS Ping'), findsNothing);
    expect(find.text('2.5 ms'), findsOneWidget);
    expect(find.text('25.0 ms'), findsOneWidget);
    await tester.tap(find.text('IP diagnostics'));
    await tester.pumpAndSettle();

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
    expect(find.text('DNS TCP :80'), findsOneWidget);
    expect(find.text('Internet ping'), findsOneWidget);
    expect(find.text('1.1.1.1'), findsOneWidget);
    expect(find.text('DNS Ping'), findsOneWidget);
    expect(find.text('google.com'), findsOneWidget);
    final tcpLabel = tester.widget<Text>(find.text('DNS TCP :80'));
    expect(tcpLabel.maxLines, 1);
    expect(tcpLabel.softWrap, isFalse);
    expect(tester.getSize(find.text('DNS TCP :80')).height, lessThan(25));
    final tcpStatus = tester.widget<Text>(find.text('Failed').last);
    expect(
      tcpStatus.style!.color,
      CupertinoColors.systemRed.resolveFrom(
        tester.element(find.text('Failed').last),
      ),
    );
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

  testWidgets('DNS TCP :80 summary follows TCP result status', (
    tester,
  ) async {
    final client = FakeTesterClient();
    EtherGallopReport report(pb.Tcp tcp) => EtherGallopReport(
      connection: pb.Connection(
        enabled: true,
        linkUp: true,
        linkId: 1,
        ipv4: pb.Ipv4(addressId: 11),
      ),
      ipv4: pb.Family(
        state: pb.Family_State.PENDING,
        addressId: 11,
        runId: 1,
        tcpGoogle80: tcp,
      ),
    );
    client.currentReport = report(pb.Tcp(state: pb.TestState.WAITING));
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final tcpSummary = find
        .ancestor(of: find.text('DNS TCP :80'), matching: find.byType(Row))
        .first;
    expect(
      find.descendant(of: tcpSummary, matching: find.text('Waiting')),
      findsOneWidget,
    );
    expect(find.text('Failed'), findsNothing);

    client.currentReport = report(pb.Tcp(state: pb.TestState.DONE, ok: true));
    client.notifyListeners();
    await tester.pump();
    expect(find.text('Success'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Success')).style!.color,
      CupertinoColors.systemGreen.resolveFrom(
        tester.element(find.text('Success')),
      ),
    );

    client.currentReport = report(pb.Tcp(state: pb.TestState.DONE, ok: false));
    client.notifyListeners();
    await tester.pump();
    expect(find.text('Failed'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Failed')).style!.color,
      CupertinoColors.systemRed.resolveFrom(
        tester.element(find.text('Failed')),
      ),
    );
  });
}
