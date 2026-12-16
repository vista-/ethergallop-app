import 'dart:async';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/app/main.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/capture/capture_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import '../../fixtures/fake_tester_client.dart';

void main() {
  testWidgets('capture displays packets, decoded details, and stops on pause', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient()
      ..captureSupportedValue = true
      ..currentStatus = DeviceStatus.connected;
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
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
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
      final client = FakeTesterClient()
        ..captureSupportedValue = true
        ..currentStatus = DeviceStatus.connected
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
      expect(client.refreshCount, 1);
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
            child: CapturePage(client: FakeTesterClient()),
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
}

Future<void> _mountCaptureTab(
  WidgetTester tester,
  FakeTesterClient client,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(MyApp(platform: TargetPlatform.iOS, client: client));
  await tester.tap(find.text('Capture'));
  await tester.pumpAndSettle();
}

FakeTesterClient _captureFixtureClient({required int packetCount}) {
  final client = FakeTesterClient()
    ..currentStatus = DeviceStatus.connected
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
