import 'dart:async';
import 'dart:io';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/features/dashboard/tester_panel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_tester_client.dart';

void main() {
  final ipv4 = find.byKey(const ValueKey('tester-set_ping4-field'));
  final ipv6 = find.byKey(const ValueKey('tester-set_ping6-field'));
  final host = find.byKey(const ValueKey('tester-set_dns80-field'));
  final save = find.byKey(const ValueKey('tester-save-button'));

  late FakeTesterClient client;
  late List<(String, InternetAddressType)> requests;
  late Completer<List<InternetAddress>> lookup;

  Future<void> open(WidgetTester tester, {bool android = false}) async {
    requests = [];
    lookup = Completer();
    client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        identity: pb.Identity(
          deviceName: 'Bench',
          firmwareVersion: '1.4.0',
          ethernetMac: [0x02, 0x00, 0x0a, 0xbc, 0xde, 0xff],
          pingIpv4: '1.1.1.1',
          pingIpv6: '2001:db8::1',
          dnsTcpHost: 'lab.example',
        ),
      );
    final panel = SingleChildScrollView(
      child: ConnectionPanel(
        client: client,
        lookup: (name, {required type}) {
          requests.add((name, type));
          return lookup.future;
        },
      ),
    );
    await tester.pumpWidget(
      android
          ? MaterialApp(
              theme: ThemeData(platform: TargetPlatform.android),
              home: Scaffold(body: panel),
            )
          : CupertinoApp(home: CupertinoPageScaffold(child: panel)),
    );
    await tester.tap(find.byTooltip('Expand tester details'));
    await tester.pumpAndSettle();
  }

  String value(WidgetTester tester, Finder field) => tester
      .widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      )
      .controller
      .text;

  Future<void> submit(WidgetTester tester, Finder field, String text) async {
    await tester.enterText(field, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  for (final android in [false, true]) {
    testWidgets(
      'Ethernet MAC follows firmware on ${android ? "Android" : "iOS"}',
      (tester) async {
        await open(tester, android: android);
        final mac = find.text('Ethernet MAC');
        expect(find.text('02:00:0a:bc:de:ff'), findsOneWidget);
        expect(
          tester.getTopLeft(mac).dy,
          greaterThan(tester.getBottomLeft(find.text('1.4.0')).dy),
        );
      },
    );

    testWidgets(
      'resolves and saves both ping families on ${android ? "Android" : "iOS"}',
      (tester) async {
        await open(tester, android: android);
        await tester.enterText(ipv4, 'v4.example');
        await tester.pump();
        expect(requests, isEmpty);
        expect(tester.widget<DashboardActionButton>(save).onPressed, isNull);
        await tester.enterText(ipv6, 'v6.example');
        await tester.pump();
        expect(requests, [('v4.example', InternetAddressType.IPv4)]);
        expect(find.text('Resolving domain…'), findsOneWidget);
        lookup.complete([
          InternetAddress('224.0.0.1'),
          InternetAddress('192.0.2.1'),
          InternetAddress('192.0.2.2'),
        ]);
        await tester.pump();
        expect(value(tester, ipv4), '192.0.2.1');
        lookup = Completer();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(requests.last, ('v6.example', InternetAddressType.IPv6));
        expect(tester.widget<DashboardActionButton>(save).onPressed, isNull);
        lookup.complete([
          InternetAddress('fe80::1'),
          InternetAddress('2001:db8::2'),
        ]);
        await tester.pumpAndSettle();
        expect(value(tester, ipv6), '2001:db8::2');
        await submit(tester, host, 'other.example');
        expect(requests, hasLength(2));
        expect(client.targetWrites, isEmpty);
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(client.targetWrites, [
          'set_ping4 192.0.2.1',
          'set_ping6 2001:db8::2',
          'set_dns80 other.example',
        ]);
        expect(client.disconnectCalls, 0);
      },
    );
  }

  testWidgets('failed lookups clear only that draft and prevent Save', (
    tester,
  ) async {
    await open(tester);
    await submit(tester, ipv4, '192.0.2.4');
    await submit(tester, ipv6, '192.0.2.5');
    await submit(tester, ipv6, 'https://lab.example');
    expect(requests, isEmpty);
    for (final failure in ['socket', 'unusable', 'timeout']) {
      lookup = Completer();
      await submit(tester, ipv6, 'missing.example');
      expect(find.textContaining('Could not resolve'), findsNothing);
      switch (failure) {
        case 'socket':
          lookup.completeError(const SocketException('DNS failure'));
        case 'unusable':
          lookup.complete([
            InternetAddress('::'),
            InternetAddress('192.0.2.1'),
          ]);
        case 'timeout':
          await tester.pump(const Duration(seconds: 5));
          lookup.complete([InternetAddress('2001:db8::2')]);
      }
      await tester.pumpAndSettle();
      expect(value(tester, ipv6), isEmpty);
      expect(value(tester, ipv4), '192.0.2.4');
      expect(value(tester, host), 'lab.example');
      expect(find.textContaining('Could not resolve an IPv6'), findsOneWidget);
      expect(tester.widget<DashboardActionButton>(save).onPressed, isNull);
    }
    expect(client.targetWrites, isEmpty);
  });

  testWidgets('ignores stale answers after editing and reconnecting', (
    tester,
  ) async {
    await open(tester);
    await submit(tester, ipv4, 'same.example');
    final first = lookup;
    lookup = Completer();
    await submit(tester, ipv4, 'new.example');
    first.complete([InternetAddress('192.0.2.1')]);
    await tester.pump();
    expect(value(tester, ipv4), 'new.example');
    lookup.complete([InternetAddress('1.1.1.1')]);
    await tester.pumpAndSettle();
    expect(value(tester, ipv4), '1.1.1.1');
    expect(tester.widget<DashboardActionButton>(save).onPressed, isNull);
    lookup = Completer();
    await submit(tester, ipv4, 'old.example');
    await client.disconnect();
    await tester.pump();
    client.currentStatus = DeviceStatus.connected;
    client.publishReport(client.currentReport!);
    lookup.complete([InternetAddress('192.0.2.3')]);
    await tester.pumpAndSettle();
    expect(value(tester, ipv4), '1.1.1.1');
    expect(client.targetWrites, isEmpty);
  });
}
