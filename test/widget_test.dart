import 'dart:async';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/app/main.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/capture/capture_page.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

void main() {
  testWidgets('expandable panel title margin toggles without moving title', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
    );

    final title = find.text('Connectivity');
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.text('No DHCPv4 lease available.'), findsNothing);
    final titleTop = tester.getTopLeft(title).dy;
    final titleCenterX = tester.getCenter(title).dx;
    await tester.tapAt(Offset(titleCenterX, titleTop - 8));
    await tester.pumpAndSettle();

    expect(find.text('IPv4'), findsOneWidget);
    expect(tester.getTopLeft(title).dy, titleTop);

    final chevron = find.byIcon(CupertinoIcons.chevron_up).first;
    await tester.tapAt(tester.getCenter(chevron));
    await tester.pumpAndSettle();
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.text('No DHCPv4 lease available.'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 500));
  });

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
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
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
        timestampUs: 1235000,
        originalLength: 64,
        direction: 0,
        truncated: false,
        bytes: Uint8List(10),
      ),
    ];
    client.captureFirstTimestampUsValue = 1234000;
    client.notifyListeners();
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('capture-packet-9')),
        matching: find.textContaining('1 s'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('capture-packet-9')));
    await tester.pumpAndSettle();
    final captureControl = find.byKey(const ValueKey('capture-control'));
    expect(captureControl, findsOneWidget);
    expect(tester.widget<CupertinoButton>(captureControl).onPressed, isNotNull);
    expect(find.text('Timestamp'), findsOneWidget);
    expect(find.text('0.001 s'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(captureControl, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('capture-packet-9')));
    await tester.pumpAndSettle();
    await _scrollToCaptureBytes(tester);
    expect(find.text('Captured bytes'), findsOneWidget);
    expect(find.text('Hex'), findsOneWidget);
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
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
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
      await tester.pumpWidget(
        MyApp(platform: TargetPlatform.iOS, client: client),
      );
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

  testWidgets('capture rows show decoded MAC, IP, protocol, and direction', (
    tester,
  ) async {
    final client = _captureFixtureClient(packetCount: 1);
    await _mountCaptureTab(tester, client);

    expect(find.textContaining('Session'), findsNothing);
    expect(find.textContaining('Queue'), findsNothing);
    expect(find.textContaining('Batch gaps'), findsNothing);
    expect(find.textContaining('Record gaps'), findsNothing);
    expect(find.textContaining('observed'), findsNothing);
    final row = find.byKey(const ValueKey('capture-packet-1'));
    expect(row, findsOneWidget);
    expect(
      find.descendant(
        of: row,
        matching: find.textContaining('06:00:00:00:00:01'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: row,
        matching: find.textContaining('02:00:00:00:00:02'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('192.0.2.1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('198.51.100.2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('#1 · IPv4')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('Src')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('Dst')),
      findsOneWidget,
    );
    final sourceRight = tester
        .getTopRight(find.descendant(of: row, matching: find.text('Src')))
        .dx;
    expect(
      tester
          .getTopRight(
            find.descendant(of: row, matching: find.text('06:00:00:00:00:01')),
          )
          .dx,
      closeTo(sourceRight, 1),
    );
    expect(
      tester
          .getTopRight(
            find.descendant(of: row, matching: find.text('192.0.2.1')),
          )
          .dx,
      closeTo(sourceRight, 1),
    );
    expect(
      find.descendant(
        of: row,
        matching: find.byIcon(CupertinoIcons.arrow_right),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('MAC 06:00:00:00:00:01')),
      findsNothing,
    );
    expect(
      find.descendant(of: row, matching: find.text('IP 192.0.2.1')),
      findsNothing,
    );
    expect(find.descendant(of: row, matching: find.text('RX')), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.text('Source MAC'), findsOneWidget);
    expect(find.text('Destination MAC'), findsOneWidget);
    expect(find.text('Source IP'), findsOneWidget);
    expect(find.text('Destination IP'), findsOneWidget);
    expect(find.text('IP protocol'), findsOneWidget);
    expect(find.text('IP version'), findsOneWidget);
    expect(find.text('06:00:00:00:00:01'), findsWidgets);
    expect(find.text('02:00:00:00:00:02'), findsWidgets);
    expect(find.text('192.0.2.1'), findsWidgets);
    expect(find.text('198.51.100.2'), findsWidgets);
    expect(find.text('TCP (0x06)'), findsWidgets);
    expect(find.text('RX'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-IP capture rows keep aligned MACs without prefixes', (
    tester,
  ) async {
    final client = _captureFixtureClient(packetCount: 1);
    final arp = [
      ..._sampleIpv4TcpFrame.take(12),
      0x08,
      0x06,
      0x00,
      0x01,
      0x08,
      0x00,
      6,
      4,
      0,
      1,
      0x06,
      0,
      0,
      0,
      0,
      1,
      192,
      0,
      2,
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      192,
      0,
      2,
      2,
    ];
    client.captureRecordsValue = [
      CaptureRecord(
        sequence: 1,
        timestampUs: 1000,
        originalLength: arp.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(arp),
      ),
    ];
    await _mountCaptureTab(tester, client);
    final row = find.byKey(const ValueKey('capture-packet-1'));
    expect(
      find.descendant(of: row, matching: find.text('#1 · Ethernet')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('MAC ')),
      findsNothing,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('IP ')),
      findsNothing,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('192.0.2.1')),
      findsNothing,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Source IP'), findsNothing);
    expect(find.text('Destination IP'), findsNothing);
    expect(find.text('IP version'), findsNothing);
    expect(find.text('IP protocol'), findsNothing);
    expect(find.text('Sender protocol address'), findsOneWidget);
    expect(find.text('Target protocol address'), findsOneWidget);
    expect(find.text('192.0.2.1'), findsOneWidget);
    expect(find.text('192.0.2.2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('discovery and transport tags use distinct colors', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final client = _captureFixtureClient(packetCount: 2);
      final udp = [..._sampleIpv4TcpFrame]..[23] = 17;
      final lldp = [..._sampleIpv4TcpFrame.take(12), 0x88, 0xcc, 0];
      client.captureRecordsValue = [
        for (final entry in [(1, udp), (2, lldp)])
          CaptureRecord(
            sequence: entry.$1,
            timestampUs: entry.$1 * 1000,
            originalLength: entry.$2.length,
            direction: 0,
            truncated: false,
            bytes: Uint8List.fromList(entry.$2),
          ),
      ];
      await tester.pumpWidget(
        CupertinoApp(
          theme: CupertinoThemeData(brightness: brightness),
          home: CupertinoPageScaffold(child: CapturePage(client: client)),
        ),
      );
      Color tagColor(String label, int sequence) => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(ValueKey('capture-packet-$sequence')),
              matching: find.text(label),
            ),
          )
          .style!
          .color!;
      expect(tagColor('UDP', 1), isNot(tagColor('LLDP', 2)));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('mDNS detail rows use readable DNS section names', (
    tester,
  ) async {
    final client = _captureFixtureClient(packetCount: 1);
    client.captureRecordsValue = [
      CaptureRecord(
        sequence: 1,
        timestampUs: 1000,
        originalLength: _sampleMdnsQuestion.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(_sampleMdnsQuestion),
      ),
    ];
    await _mountCaptureTab(tester, client);
    await tester.tap(find.byKey(const ValueKey('capture-packet-1')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Question 1'),
      240,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('capture-detail-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Question 1'), findsOneWidget);
    expect(find.text('questions'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DHCP option details are shown beneath Options', (tester) async {
    final dhcp = List<int>.filled(14 + 20 + 8 + 240 + 7, 0);
    dhcp[12] = 0x08;
    dhcp[13] = 0x00;
    dhcp[14] = 0x45;
    final ipLength = dhcp.length - 14;
    dhcp[16] = ipLength >> 8;
    dhcp[17] = ipLength & 0xff;
    dhcp[23] = 17;
    dhcp[26] = 192;
    dhcp[29] = 1;
    dhcp[30] = 198;
    dhcp[33] = 2;
    dhcp[34] = 0;
    dhcp[35] = 68;
    dhcp[36] = 0;
    dhcp[37] = 67;
    final udpLength = dhcp.length - 14 - 20;
    dhcp[38] = udpLength >> 8;
    dhcp[39] = udpLength & 0xff;
    dhcp[42] = 1;
    dhcp[44] = 6;
    dhcp[42 + 236] = 0x63;
    dhcp[42 + 237] = 0x82;
    dhcp[42 + 238] = 0x53;
    dhcp[42 + 239] = 0x63;
    dhcp.setRange(42 + 240, dhcp.length, [1, 4, 255, 255, 255, 0, 255]);
    final client = _captureFixtureClient(packetCount: 1);
    client.captureRecordsValue = [
      CaptureRecord(
        sequence: 1,
        timestampUs: 1000,
        originalLength: dhcp.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(dhcp),
      ),
    ];
    await _mountCaptureTab(tester, client);
    await tester.tap(find.byKey(const ValueKey('capture-packet-1')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('255.255.255.0'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('capture-detail-scroll')),
        matching: find.byType(Scrollable),
      ),
    );

    expect(find.text('Options'), findsOneWidget);
    expect(find.text('Subnet Mask (0x01)'), findsNWidgets(2));
    expect(find.text('255.255.255.0'), findsOneWidget);
    expect(
      tester.getRect(find.text('Subnet Mask (0x01)').last).left,
      greaterThan(tester.getRect(find.text('Options')).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('LLDP TLV value appears beside an indented label', (
    tester,
  ) async {
    final frame = Uint8List.fromList([
      ...List<int>.filled(12, 0),
      0x88,
      0xcc,
      0x0a,
      3,
      111,
      110,
      101,
      0xfe,
      6,
      0,
      0x80,
      0xc2,
      1,
      0,
      100,
      0,
      0,
    ]);
    final client = _captureFixtureClient(packetCount: 1);
    client.captureRecordsValue = [
      CaptureRecord(
        sequence: 1,
        timestampUs: 1000,
        originalLength: frame.length,
        direction: 0,
        truncated: false,
        bytes: frame,
      ),
    ];
    await _mountCaptureTab(tester, client);
    await tester.tap(find.byKey(const ValueKey('capture-packet-1')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('System Name (0x05)'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('capture-detail-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('System Name (0x05)'), findsOneWidget);
    expect(find.text('one'), findsNWidgets(2));
    expect(
      tester.getRect(find.text('System Name (0x05)')).left,
      greaterThan(tester.getRect(find.text('System Name')).left),
    );
    await tester.scrollUntilVisible(
      find.text('Port VLAN ID (native/PVID) (0x7f)'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('capture-detail-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Port VLAN ID (native/PVID) (0x7f)'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'capture tags show protocol, VLAN stack, truncation, and direction',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 780);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final client = _captureFixtureClient(packetCount: 1);
      client.captureRecordsValue = [
        CaptureRecord(
          sequence: 1,
          timestampUs: 1000,
          originalLength: 75,
          direction: 1,
          truncated: true,
          bytes: Uint8List.fromList(_taggedIpv4Frame([100, 200, 300, 400], 89)),
        ),
      ];
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(1.6),
            platformBrightness: Brightness.dark,
          ),
          child: CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            home: CupertinoPageScaffold(child: CapturePage(client: client)),
          ),
        ),
      );

      final row = find.byKey(const ValueKey('capture-packet-1'));
      final labels = [
        'OSPF',
        'VLAN 100',
        'VLAN 200',
        'VLAN 300',
        'VLAN 400',
        'TRUNC',
        'TX',
      ];
      final rects = [
        for (final label in labels)
          tester.getRect(find.descendant(of: row, matching: find.text(label))),
      ];
      for (var index = 0; index < rects.length - 1; index++) {
        final first = rects[index], next = rects[index + 1];
        expect(
          first.top < next.top ||
              (first.top == next.top && first.left < next.left),
          isTrue,
        );
      }
      final protocol = tester.widget<Text>(
        find.descendant(of: row, matching: find.text('OSPF')),
      );
      expect(protocol.style!.fontSize, 13);
      expect(
        protocol.style!.color,
        isNot(CupertinoColors.systemGrey.resolveFrom(tester.element(row))),
      );
      expect(
        find.descendant(of: row, matching: find.textContaining('0.000 s')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('capture details switch between hex and ASCII byte views', (
    tester,
  ) async {
    final client = _captureFixtureClient(packetCount: 1);
    await _mountCaptureTab(tester, client);
    await tester.tap(find.byKey(const ValueKey('capture-packet-1')));
    await tester.pumpAndSettle();

    await _scrollToCaptureBytes(tester);
    expect(find.text('Hex'), findsOneWidget);
    expect(find.text('ASCII'), findsOneWidget);
    expect(find.byKey(const ValueKey('capture-byte-view')), findsOneWidget);
    expect(find.textContaining('02 00 00 00 00 02'), findsOneWidget);
    await tester.tap(find.text('ASCII'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hi!'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('capture-byte-view')),
        matching: find.textContaining('......'),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture keeps seven packet rows visible above the tab bar', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);
    final client = _captureFixtureClient(packetCount: 7);
    await _mountCaptureTab(tester, client);

    final tabBarRect = tester.getRect(find.byType(CNTabBar));
    var fullyVisibleRows = 0;
    for (var sequence = 1; sequence <= 7; sequence++) {
      final packetRect = tester.getRect(
        find.byKey(ValueKey('capture-packet-$sequence')),
      );
      if (packetRect.top >= 47 && packetRect.bottom <= tabBarRect.top) {
        fullyVisibleRows++;
      }
    }
    expect(fullyVisibleRows, greaterThanOrEqualTo(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture lists newest packets first with sequence labels', (
    tester,
  ) async {
    final client = _captureFixtureClient(packetCount: 3);
    await _mountCaptureTab(tester, client);

    double rowTop(int sequence) =>
        tester.getTopLeft(find.byKey(ValueKey('capture-packet-$sequence'))).dy;
    expect(rowTop(3), lessThan(rowTop(2)));
    expect(rowTop(2), lessThan(rowTop(1)));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('capture-packet-3')),
        matching: find.text('#3 · IPv4'),
      ),
      findsOneWidget,
    );

    client.captureRecordsValue = _captureFixtureClient(packetCount: 4)
        .captureRecordsValue;
    client.notifyListeners();
    await tester.pump();
    expect(rowTop(4), lessThan(rowTop(3)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture holds viewed packets until returning to live', (
    tester,
  ) async {
    final client = _captureFixtureClient(packetCount: 12);
    await _mountCaptureTab(tester, client);
    expect(find.byType(CupertinoScrollbar), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    final liveButton = find.byKey(const ValueKey('capture-jump-to-live'));
    expect(liveButton, findsOneWidget);
    expect(tester.widget<CNButton>(liveButton).label, 'Live');
    expect(tester.getSize(liveButton).width, 80);
    expect(tester.widget<CNButton>(liveButton).config.imagePadding, 6);
    expect(
      tester.widget<CNButton>(liveButton).customIcon,
      CupertinoIcons.chevron_up,
    );
    expect(tester.widget<CNButton>(liveButton).config.customIconSize, 10);
    final icon = find.descendant(
      of: liveButton,
      matching: find.byIcon(CupertinoIcons.chevron_up),
    );
    final label = find.descendant(of: liveButton, matching: find.text('Live'));
    expect(tester.getRect(label).left - tester.getRect(icon).right, 6);
    expect(
      tester.widget<CNButton>(liveButton).config.style,
      CNButtonStyle.glass,
    );

    client.captureRecordsValue = _captureFixtureClient(packetCount: 13)
        .captureRecordsValue;
    client.notifyListeners();
    await tester.pump();
    expect(find.byKey(const ValueKey('capture-packet-13')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('capture-jump-to-live')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('capture-jump-to-live')), findsNothing);
    expect(find.byKey(const ValueKey('capture-packet-13')), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('capture-jump-to-live')), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('capture-jump-to-live')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'capture counts remain readable for large totals on narrow view',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final client = _captureFixtureClient(packetCount: 1)
        ..captureEvictedValue = 2147483646;
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(child: CapturePage(client: client)),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      final count = find.text('2147483647 received · 1 shown');
      expect(count, findsOneWidget);
      expect(tester.getRect(count).right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('capture details fit narrow dark view with larger text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _captureFixtureClient(packetCount: 1);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 780),
          textScaler: TextScaler.linear(1.6),
          platformBrightness: Brightness.dark,
        ),
        child: CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: CupertinoPageScaffold(child: CapturePage(client: client)),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('capture-packet-1')));
    await tester.pumpAndSettle();
    await _scrollToCaptureBytes(tester);

    expect(find.text('Packet details'), findsOneWidget);
    expect(find.byKey(const ValueKey('capture-byte-view')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture detail keys contrast against light and dark surfaces', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final client = _captureFixtureClient(packetCount: 1);
      await tester.pumpWidget(
        CupertinoApp(
          theme: CupertinoThemeData(brightness: brightness),
          home: CupertinoPageScaffold(child: CapturePage(client: client)),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('capture-packet-1')));
      await tester.pumpAndSettle();
      _expectDetailKeyContrast(tester, 'Source MAC', brightness);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows tester dashboard and starts a scan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient();
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('EtherGallop'), findsNothing);
    expect(find.text('Connectivity'), findsOneWidget);
    expect(find.text('Flush Address'), findsOneWidget);
    expect(find.text('DHCP IP'), findsOneWidget);
    expect(find.text('Gateway ping'), findsOneWidget);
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
  });

  testWidgets('DHCP option details deduplicate and decode readable values', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final dnsOption = {
      'code': 6,
      'originalLength': 4,
      'truncated': false,
      'valueHex': 'c0000235',
    };
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'dhcp': {
            'valid': true,
            'ip': '192.0.2.10',
            'rawOptions': [
              dnsOption,
              Map<String, dynamic>.from(dnsOption),
              {
                'code': 15,
                'originalLength': 4,
                'truncated': true,
                'valueHex': '65 64',
              },
            ],
          },
        },
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.text('Connectivity'));
    await tester.pumpAndSettle();
    expect(find.text('Raw DHCP options (2)'), findsOneWidget);
    await tester.tap(find.text('Raw DHCP options (2)'));
    await tester.pumpAndSettle();
    expect(find.text('DNS Servers (0x06)'), findsOneWidget);
    expect(find.text('4 bytes'), findsOneWidget);
    expect(find.text('192.0.2.53'), findsOneWidget);
    expect(find.text('Domain Name (0x0f)'), findsOneWidget);
    expect(find.text('4 bytes · truncated'), findsOneWidget);
    expect(find.text('65 64'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the dashboard on an 11-inch iPad portrait viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(834, 1194);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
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

    final client = _FakeEtherGallopClient()
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'lldp': {
            'systemName': 'Switch',
            'portDescription': 'Port 1',
            'pvidPresent': true,
            'pvid': 10,
            'ttlS': 120,
          },
        },
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final dashboardScroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );
    expect(dashboardScroll.padding, const EdgeInsets.fromLTRB(20, 20, 20, 100));
    await tester.ensureVisible(find.text('LLDP neighbor'));
    await tester.tap(find.text('LLDP neighbor'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();

    final lldpBottom = tester.getRect(find.text('Expires in')).bottom;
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
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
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
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
    );

    for (final panel in [
      (title: 'Connectivity', summary: 'Link', detail: 'Link'),
      (
        title: 'IP diagnostics',
        summary: 'Gateway ping',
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
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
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
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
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
      final client = _FakeEtherGallopClient()
        .._status = DeviceStatus.connected
        ..currentReport = const EtherGallopReport(
          revision: 1,
          data: {'linkUp': true, 'ipv4Configured': true},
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
    final client = _FakeEtherGallopClient().._status = DeviceStatus.connected;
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
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': false,
          'ipv4Configured': false,
          'deviceName': 'Bench Tester',
        },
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

  testWidgets('tester identity waits for Save and warns before disconnect', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentDeviceName = 'EtherGallop'
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': false,
          'ipv4Configured': false,
          'deviceName': 'Bench Tester',
          'boardVersion': 'Board rev 2',
          'firmwareVersion': '1.4.0',
        },
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();

    expect(find.text('Bench Tester'), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is DashboardDataRow && widget.label == 'Tester',
      ),
      findsNothing,
    );
    expect(find.text('Board rev 2'), findsOneWidget);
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

  testWidgets('tapping outside tester fields dismisses the keyboard', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': false,
          'ipv4Configured': false,
          'deviceName': 'Bench Tester',
        },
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
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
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
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentDeviceName = 'EtherGallop'
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': false,
          'ipv4Configured': false,
          'deviceName': 'Bench Tester',
        },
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
      final client = _FakeEtherGallopClient()
        .._status = DeviceStatus.connected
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
        const EtherGallopReport(
          revision: 1,
          data: {
            'linkUp': false,
            'ipv4Configured': false,
            'deviceName': 'Lab Tester North',
          },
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
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {'linkUp': true, 'ipv4Configured': true},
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
      const EtherGallopReport(
        revision: 2,
        data: {'linkUp': false, 'ipv4Configured': false},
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
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {'linkUp': false, 'ipv4Configured': false},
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
      const EtherGallopReport(
        revision: 2,
        data: {'linkUp': false, 'ipv4Configured': false},
      ),
    );
    await tester.pump();
    expect(find.text('Updating connectivity'), findsNothing);
    expect(flushSpinner, findsOneWidget);
    client.publishReport(
      const EtherGallopReport(
        revision: 3,
        data: {'linkUp': true, 'ipv4Configured': false},
      ),
    );
    await tester.pump();
    expect(find.text('Updating connectivity'), findsNothing);
    expect(flushSpinner, findsOneWidget);
    expect(tester.getTopLeft(find.text('Turn Link Off')).dy, linkButtonTop);
    client.publishReport(
      const EtherGallopReport(
        revision: 4,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'dhcp': {'valid': true},
        },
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
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..connectivityActionBusyValue = true
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'dhcp': {'valid': true, 'ip': '192.0.2.42'},
        },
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

  testWidgets('continuous ping repeats from each result and stops cleanly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient().._status = DeviceStatus.connected;
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();

    expect(find.text('MTR'), findsOneWidget);
    expect(find.text('Ping'), findsOneWidget);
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
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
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
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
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

  testWidgets('dashboard shortens external IPv6 addresses', (tester) async {
    final client = _FakeEtherGallopClient()
      ..currentReport = EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'netdiag': {
            'externalIp': {
              'ran': true,
              'ipv6Ok': true,
              'ipv6': '2001:0DB8:0:0:0:0:0:1',
            },
          },
        },
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    await tester.tap(find.text('IP diagnostics'));
    await tester.pumpAndSettle();
    expect(find.text('IPv6 2001:db8::1'), findsOneWidget);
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
            'tcpGoogle80': {'ran': true, 'ok': false, 'port': 80},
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

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('Loss'), findsOneWidget);
    expect(find.text('50.0%'), findsOneWidget);
    final summaryLossBar = find.byKey(
      const ValueKey('stun-packet-distribution-bar'),
    );
    expect(tester.getSize(summaryLossBar).width, greaterThan(180));
    final summaryLabel = tester.widget<Text>(find.text('Google DNS + TCP'));
    expect(summaryLabel.maxLines, 1);
    expect(summaryLabel.softWrap, isFalse);
    expect(tester.getSize(find.text('Google DNS + TCP')).height, lessThan(25));
    expect(
      tester.widget<Text>(find.text('50.0%')).style!.color,
      CupertinoColors.systemYellow.resolveFrom(
        tester.element(find.text('50.0%')),
      ),
    );
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Google DNS + TCP'), findsOneWidget);
    expect(find.text('Google ping'), findsNothing);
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
    expect(find.text('Google TCP :80'), findsOneWidget);
    final tcpLabel = tester.widget<Text>(find.text('Google TCP :80'));
    expect(tcpLabel.maxLines, 1);
    expect(tcpLabel.softWrap, isFalse);
    expect(tester.getSize(find.text('Google TCP :80')).height, lessThan(25));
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

  testWidgets('Google DNS and TCP summary follows TCP result status', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient();
    EtherGallopReport report(Map<String, Object> tcp) => EtherGallopReport(
      revision: 1,
      data: {
        'linkUp': true,
        'ipv4Configured': true,
        'netdiag': {'tcpGoogle80': tcp},
      },
    );
    client.currentReport = report({'ran': false});
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final tcpSummary = find
        .ancestor(of: find.text('Google DNS + TCP'), matching: find.byType(Row))
        .first;
    expect(
      find.descendant(of: tcpSummary, matching: find.text('—')),
      findsOneWidget,
    );
    expect(find.text('Failed'), findsNothing);

    client.currentReport = report({'ran': true, 'ok': true});
    client.notifyListeners();
    await tester.pump();
    expect(find.text('Success'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Success')).style!.color,
      CupertinoColors.systemGreen.resolveFrom(
        tester.element(find.text('Success')),
      ),
    );

    client.currentReport = report({'ran': true, 'ok': false});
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

  testWidgets('shows a friendly disconnected state and message', (
    tester,
  ) async {
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.disconnected
      ..currentDeviceName = 'EtherGallop'
      ..currentErrorMessage =
          'Connection to EtherGallop timed out. Keep the tester nearby and powered on, then try again.';

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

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

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('Reconnecting to EtherGallop'), findsOneWidget);
    expect(find.text('Will retry automatically.'), findsOneWidget);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('share button copies a named Status report with LLDP title', (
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
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _FakeEtherGallopClient()
      .._status = DeviceStatus.connected
      ..currentReport = const EtherGallopReport(
        revision: 1,
        data: {
          'linkUp': true,
          'ipv4Configured': false,
          'lldp': {'systemName': 'switch-a', 'portDescription': 'Gi1/0/1'},
        },
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final shareButton = find.bySemanticsLabel('Share report');
    expect(shareButton, findsOneWidget);
    final tabBar = tester.widget<CNTabBar>(find.byType(CNTabBar));
    expect(tabBar.split, isTrue);
    expect(tabBar.rightCount, 1);
    expect(tabBar.items, hasLength(5));
    expect(tabBar.items.take(4).map((item) => item.label), [
      'Status',
      'Route',
      'Capture',
      'PTP',
    ]);
    final shareItem = tabBar.items.last;
    expect(shareItem.label, isNull);
    expect(shareItem.semanticLabel, 'Share report');
    expect(shareItem.icon?.name, 'square.and.arrow.up');
    expect(find.text('Share'), findsNothing);
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).last, 'Field test');
    await tester.tap(find.text('Copy as Markdown'));
    await tester.pumpAndSettle();
    expect(clipboardText, contains('# Field test-switch-a:Gi1/0/1-'));
    expect(clipboardText, contains('## LLDP neighbor'));
  });

  testWidgets('PCAP share action appears only on Capture', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
    );

    final shareButton = find.bySemanticsLabel('Share report');
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    expect(find.text('Share as PCAP'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    expect(find.text('Share as PCAP'), findsOneWidget);
  });

  testWidgets('share sheet leaves Route controls mounted after dismissal', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(444, 900);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: _FakeEtherGallopClient()),
    );

    final bar = tester.getRect(find.byType(CNTabBar));
    expect(bar.left, 21);
    expect(bar.right, 423);
    expect(bar.bottom, 900);
    final tabBar = tester.widget<CNTabBar>(find.byType(CNTabBar));
    expect(tabBar.iconSize, 18);
    expect(tabBar.labelFontSize, 10);
    expect(tabBar.split, isTrue);
    expect(tabBar.rightCount, 1);

    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    expect(find.text('Start MTR'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Share report'));
    await tester.pumpAndSettle();
    expect(find.text('Share report'), findsOneWidget);
    expect(find.text('Start MTR'), findsOneWidget);
    expect(find.text('Start continuous ping'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Start MTR'), findsOneWidget);
    expect(find.text('Start continuous ping'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeEtherGallopClient extends EtherGallopClient {
  DeviceStatus _status = DeviceStatus.disconnected;
  String? currentDeviceName;
  String? currentErrorMessage;
  EtherGallopReport? currentReport;

  bool scanStarted = false;
  bool diagnosticsRequestedValue = false;
  final List<String> pingTargets = [];
  final List<String> mtrTargets = [];
  int stopRouteProbeCount = 0;
  bool captureSupportedValue = false;
  bool connectivityActionBusyValue = false;
  int flushAddressCalls = 0;
  final List<bool> linkEnabledCalls = [];
  bool captureBusyValue = false;
  CaptureStatus? captureStatusValue;
  List<CaptureRecord> captureRecordsValue = [];
  int? captureFirstTimestampUsValue;
  String? captureErrorValue;
  int captureEvictedValue = 0;
  int captureDiscardedBatchesValue = 0;
  int captureMalformedBatchesValue = 0;
  int captureBatchGapsValue = 0;
  int captureRecordGapsValue = 0;
  int captureStarts = 0;
  int captureStops = 0;
  Completer<bool>? captureStartCompleter;
  final List<String> identityNameCalls = [];
  final List<String> identityPinCalls = [];
  final List<(String, String)> identityCombinedCalls = [];
  int disconnectCalls = 0;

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
  bool get diagnosticsRequested => diagnosticsRequestedValue;

  @override
  bool get connectivityActionBusy => connectivityActionBusyValue;

  @override
  bool get captureSupported => captureSupportedValue;
  @override
  bool get captureBusy => captureBusyValue;
  @override
  CaptureStatus? get captureStatus => captureStatusValue;
  @override
  List<CaptureRecord> get captureRecords => captureRecordsValue;
  @override
  int? get captureFirstTimestampUs => captureFirstTimestampUsValue;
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
  Future<bool> setName(String name) async {
    identityNameCalls.add(name);
    return true;
  }

  @override
  Future<bool> setPin(String pin) async {
    identityPinCalls.add(pin);
    return true;
  }

  @override
  Future<bool> setNameAndPin(String name, String pin) async {
    identityCombinedCalls.add((name, pin));
    return true;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    _status = DeviceStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<void> runDiagnostics() async {
    diagnosticsRequestedValue = true;
    notifyListeners();
  }

  @override
  Future<bool> flushAddress() async {
    flushAddressCalls++;
    return true;
  }

  @override
  Future<bool> setLinkEnabled(bool enabled) async {
    linkEnabledCalls.add(enabled);
    return true;
  }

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
    captureFirstTimestampUsValue = null;
  }

  void publishReport(EtherGallopReport report) {
    currentReport = report;
    notifyListeners();
  }
}

Future<void> _mountCaptureTab(
  WidgetTester tester,
  _FakeEtherGallopClient client,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(MyApp(platform: TargetPlatform.iOS, client: client));
  await tester.tap(find.text('Capture'));
  await tester.pumpAndSettle();
}

_FakeEtherGallopClient _captureFixtureClient({required int packetCount}) {
  final client = _FakeEtherGallopClient()
    .._status = DeviceStatus.connected
    ..captureSupportedValue = true
    ..captureStatusValue = const CaptureStatus(
      active: true,
      sessionId: 2,
      observed: 7,
      queued: 7,
      overflowDropped: 0,
      transmitted: 7,
      transportDiscarded: 0,
      queueDepth: 0,
      queueCapacity: 32,
    );
  client.captureRecordsValue = [
    for (var sequence = 1; sequence <= packetCount; sequence++)
      CaptureRecord(
        sequence: sequence,
        timestampUs: sequence * 1000,
        originalLength: 57,
        direction: sequence.isOdd ? 0 : 1,
        truncated: false,
        bytes: Uint8List.fromList(_sampleIpv4TcpFrame),
      ),
  ];
  client.captureFirstTimestampUsValue =
      client.captureRecordsValue.first.timestampUs;
  return client;
}

const _sampleIpv4TcpFrame = <int>[
  0x02,
  0x00,
  0x00,
  0x00,
  0x00,
  0x02,
  0x06,
  0x00,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x00,
  0x45,
  0x00,
  0x00,
  0x2b,
  0x00,
  0x01,
  0x40,
  0x00,
  0x40,
  0x06,
  0x00,
  0x00,
  0xc0,
  0x00,
  0x02,
  0x01,
  0xc6,
  0x33,
  0x64,
  0x02,
  0x30,
  0x39,
  0x00,
  0x50,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x00,
  0x50,
  0x18,
  0x20,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x48,
  0x69,
  0x21,
];

const _sampleMdnsQuestion = <int>[
  0x02,
  0,
  0,
  0,
  0,
  1,
  0x06,
  0,
  0,
  0,
  0,
  2,
  0x08,
  0,
  0x45,
  0,
  0,
  0x35,
  0,
  0,
  0,
  0,
  64,
  17,
  0,
  0,
  192,
  0,
  2,
  1,
  224,
  0,
  0,
  251,
  0x14,
  0xe9,
  0x14,
  0xe9,
  0,
  0x21,
  0,
  0,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  0,
  1,
  0x61,
  5,
  0x6c,
  0x6f,
  0x63,
  0x61,
  0x6c,
  0,
  0,
  12,
  0,
  1,
];

List<int> _taggedIpv4Frame(List<int> vlanIds, int ipProtocol) {
  final body = [..._sampleIpv4TcpFrame.skip(14)];
  body[9] = ipProtocol;
  final frame = [..._sampleIpv4TcpFrame.take(12), 0x88, 0xa8];
  for (var index = 0; index < vlanIds.length; index++) {
    final nextType = index == vlanIds.length - 1 ? 0x0800 : 0x8100;
    frame
      ..add((vlanIds[index] >> 8) & 0xff)
      ..add(vlanIds[index] & 0xff)
      ..add((nextType >> 8) & 0xff)
      ..add(nextType & 0xff);
  }
  return [...frame, ...body];
}

Future<void> _scrollToCaptureBytes(WidgetTester tester) async {
  final detailScroll = find.byKey(const ValueKey('capture-detail-scroll'));
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('capture-byte-view')),
    120,
    scrollable: find.descendant(
      of: detailScroll,
      matching: find.byType(Scrollable),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectDetailKeyContrast(
  WidgetTester tester,
  String label,
  Brightness brightness,
) {
  final labelFinder = find.text(label);
  final foreground = tester.widget<Text>(labelFinder).style!.color!;
  final cardFinder = find
      .ancestor(of: labelFinder, matching: find.byType(DecoratedBox))
      .first;
  final decoration = tester.widget<DecoratedBox>(cardFinder).decoration;
  expect(decoration, isA<BoxDecoration>());
  final background = (decoration as BoxDecoration).color;
  expect(background, isNotNull);
  final resolvedBackground = background!;
  final resolvedForeground = foreground;
  expect(
    (resolvedBackground.computeLuminance() -
            resolvedForeground.computeLuminance())
        .abs(),
    greaterThan(0.18),
  );
  if (brightness == Brightness.dark) {
    expect(resolvedBackground.computeLuminance(), lessThan(0.1));
  } else {
    expect(resolvedBackground.computeLuminance(), greaterThan(0.85));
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
