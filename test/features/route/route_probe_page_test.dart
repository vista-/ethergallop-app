import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/route/route_probe_page.dart';
import 'package:ethergallop/features/route/route_probe_controller.dart';
import 'package:ethergallop/features/route/route_probe_logic.dart';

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
      version: reportValue!.version,
      data: {
        ...reportValue!.data,
        'routeProbe': {'family': 'ipv4', ...probe},
      },
    );
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('route CLI formatter preserves exact output and sorts MTR hops', () {
    final pingStats = RouteProbeStats()
      ..record(2)
      ..record(null);
    final hopOne = RouteProbeStats()
      ..responder = '192.168.1.1'
      ..record(4);
    final hopTwo = RouteProbeStats()..record(null);

    final report = buildRouteProbeCliReport(
      mtrStats: {2: hopTwo, 1: hopOne},
      mtrHost: '192.168.1.1',
      pingHistory: [
        RoutePingResult(
          number: 1,
          time: DateTime.utc(2026),
          status: 'Reply',
          responder: '192.168.1.1',
          rttMs: 2,
        ),
        RoutePingResult(
          number: 2,
          time: DateTime.utc(2026),
          status: 'Request timed out',
          responder: '',
          rttMs: null,
        ),
      ],
      pingHost: '192.168.1.1',
      pingStats: pingStats,
      pingReportTruncated: true,
      reportPingLimit: 10000,
    );

    expect(
      report,
      'MTR to 192.168.1.1\n'
      'Hop Host Loss% Snt Last Avg Best Worst StDev\n'
      '1. 192.168.1.1 0% 1 4.0 4.0 4.0 4.0 *\n'
      '2. * 100% 1 * * * * *\n'
      '\n'
      'Ping to 192.168.1.1\n'
      '64 bytes from 192.168.1.1: icmp_seq=1 time=2.0 ms\n'
      'Request timeout for icmp_seq=2\n'
      '--- 192.168.1.1 ping statistics ---\n'
      '2 packets transmitted, 1 received, 50.0% packet loss\n'
      'rtt min/avg/max/mdev = 2.0/2.0/2.0/0.0 ms\n'
      'Output truncated: first 10000 ping results retained.',
    );
  });

  testWidgets(
    'route controls show four native destinations and Flutter squircle buttons',
    (tester) async {
      final controller = RouteProbeController(_Client());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: Theme(
            data: ThemeData(platform: TargetPlatform.iOS),
            child: RouteProbePage(controller: controller),
          ),
        ),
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
      for (final label in ['Start MTR', 'Start continuous ping']) {
        final shape = tester.widget<DecoratedBox>(
          find.ancestor(of: find.text(label), matching: continuousShapes),
        );
        expect(
          (shape.decoration as ShapeDecoration).color,
          CupertinoColors.tertiarySystemFill.resolveFrom(
            tester.element(find.text(label)),
          ),
        );
      }
      await tester.pump(const Duration(milliseconds: 500));
    },
  );

  testWidgets('route report is empty before probes have results', (
    tester,
  ) async {
    final controller = RouteProbeController(_Client());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Theme(
          data: ThemeData(platform: TargetPlatform.iOS),
          child: RouteProbePage(controller: controller),
        ),
      ),
    );

    expect(controller.cliReport, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('tapping outside custom host dismisses the keyboard', (
    tester,
  ) async {
    final controller = RouteProbeController(_Client());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Theme(
          data: ThemeData(platform: TargetPlatform.iOS),
          child: RouteProbePage(controller: controller),
        ),
      ),
    );
    await tester.tap(find.text('Custom'));
    await tester.pump();
    final field = find.byType(CupertinoTextField);
    expect(field, findsOneWidget);
    final editable = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    await tester.tap(field);
    await tester.pump();
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    await tester.tap(find.text('MTR'));
    await tester.pump();
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('v2 report preserves MTR and ping results in CLI order', (
    tester,
  ) async {
    final client = _Client()
      ..reportValue = EtherGallopReport(
        revision: 0,
        version: 2,
        data: {
          'connection': {
            'linkUp': true,
            'ipv4': {
              'configured': true,
              'dhcp': {'valid': true, 'gateway': '192.168.1.1'},
            },
            'ipv6': {'configured': true},
          },
        },
      );
    final controller = RouteProbeController(client);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Theme(
          data: ThemeData(platform: TargetPlatform.iOS),
          child: RouteProbePage(controller: controller),
        ),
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
    final mtrText = controller.cliReport;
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

    final report = controller.cliReport;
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
