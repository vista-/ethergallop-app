import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show ContinuousRectangleBorder;
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:ethergallop/ethergallop_ble_client.dart';
import 'package:ethergallop/ethergallop_report.dart';
import 'package:ethergallop/route_probe_page.dart';

class _Client extends EtherGallopClient {
  EtherGallopReport? reportValue;
  int pingCalls = 0;

  @override
  DeviceStatus get status => DeviceStatus.connected;

  @override
  String? get errorMessage => null;

  @override
  EtherGallopReport? get report => reportValue;

  @override
  Future<bool> ping(String host) async {
    pingCalls++;
    return true;
  }

  @override
  Future<bool> startMtr(String host) async => true;

  @override
  Future<bool> stopRouteProbe() async => true;

  void publish(int revision, Map<String, dynamic> probe) {
    reportValue = EtherGallopReport(
      revision: revision,
      data: {
        'linkUp': true,
        'ipv4Configured': true,
        'dhcp': {'valid': true, 'gateway': '192.168.1.1'},
        'routeProbe': probe,
      },
    );
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'route controls show four native destinations and Flutter squircle buttons',
    (tester) async {
      await tester.pumpWidget(
        CupertinoApp(home: RouteProbePage(client: _Client())),
      );

      final segmented = tester.widget<CNSegmentedControl>(
        find.byType(CNSegmentedControl),
      );
      expect(segmented.labels, ['Gateway', '1.1.1.1', 'google.com', 'Custom']);
      expect(segmented.height, 52);
      expect(segmented.color, CupertinoColors.systemBlue);

      expect(find.byType(CNButton), findsNothing);
      expect(find.text('Start MTR'), findsOneWidget);
      expect(find.text('Start continuous ping'), findsOneWidget);
      for (final label in ['Start MTR', 'Start continuous ping']) {
        final buttonSemantics = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == label &&
                widget.properties.button == true,
          ),
        );
        expect(buttonSemantics, findsOneWidget);
      }
      final continuousShapes = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is ShapeDecoration &&
            (widget.decoration as ShapeDecoration).shape
                is ContinuousRectangleBorder,
      );
      expect(
        find.ancestor(of: find.text('Start MTR'), matching: continuousShapes),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.text('Start continuous ping'),
          matching: continuousShapes,
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));
    },
  );

  testWidgets('route report is empty before probes have results', (
    tester,
  ) async {
    final key = GlobalKey<RouteProbePageState>();
    await tester.pumpWidget(
      CupertinoApp(
        home: RouteProbePage(key: key, client: _Client()),
      ),
    );

    expect(key.currentState!.buildCliReport(), isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('report preserves MTR and ping results in CLI order', (
    tester,
  ) async {
    final client = _Client()
      ..reportValue = EtherGallopReport(
        revision: 0,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'dhcp': {'valid': true, 'gateway': '192.168.1.1'},
        },
      );
    final key = GlobalKey<RouteProbePageState>();
    await tester.pumpWidget(
      CupertinoApp(
        home: RouteProbePage(key: key, client: client),
      ),
    );
    await tester.tap(find.text('Start MTR'));
    await tester.pump();
    client.publish(1, {
      'mode': 'mtr',
      'target': '192.168.1.1',
      'active': true,
      'round': 1,
      'hops': [
        {
          'ttl': 1,
          'status': 'echoReply',
          'responder': '192.168.1.1',
          'rttMs': 4.0,
        },
      ],
    });
    await tester.pump();
    final mtrText = key.currentState!.buildCliReport();
    expect(mtrText, contains('MTR to 192.168.1.1'));
    expect(mtrText, contains('1. 192.168.1.1 0% 1 4.0'));

    client.publish(2, {'mode': 'idle', 'active': false});
    await tester.pump();
    await tester.tap(find.text('Stop MTR'));
    await tester.pump();
    await tester.tap(find.text('Start continuous ping'));
    await tester.pump();
    client.publish(3, {
      'mode': 'ping',
      'target': '192.168.1.1',
      'active': false,
      'hops': [
        {'status': 'echoReply', 'responder': '192.168.1.1', 'rttMs': 2.0},
      ],
    });
    await tester.pump();
    client.publish(4, {
      'mode': 'ping',
      'target': '192.168.1.1',
      'active': false,
      'hops': [
        {'status': 'timeout'},
      ],
    });
    await tester.pump();

    final report = key.currentState!.buildCliReport();
    expect(report.indexOf('MTR to'), lessThan(report.indexOf('Ping to')));
    expect(
      report.indexOf('icmp_seq=1'),
      lessThan(report.indexOf('icmp_seq=2')),
    );
    expect(report, contains('Request timeout for icmp_seq=2'));
    expect(
      report,
      contains('2 packets transmitted, 1 received, 50.0% packet loss'),
    );
    expect(report, contains('rtt min/avg/max/mdev = 2.0/2.0/2.0/0.0 ms'));
  });
}
