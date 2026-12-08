import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/ptp/ptp_page.dart';

void main() {
  test('clock formatter advances deterministically on the PTP timescale', () {
    expect(
      formatPtpClock(BigInt.zero, const Duration(milliseconds: 1290)),
      '00:00:01.2',
    );
    expect(formatPtpClock(BigInt.zero, const Duration(days: 1)), '00:00:00.0');
    expect(formatPtpClock(null, Duration.zero), '—');
  });

  testWidgets('same-time notifications run; scheduled refresh freezes', (
    tester,
  ) async {
    final client = _Client(_report('estimating', true));
    await tester.pumpWidget(
      MaterialApp(home: PtpPage(client: client, isActive: true)),
    );
    client.refresh(_report('estimating', true), scheduled: false);
    await tester.pump();
    expect(find.text('Estimated PTP timescale time'), findsOneWidget);

    client.refresh(_report('estimating', true), scheduled: true);
    await tester.pump();
    expect(find.text('Last PTP timescale estimate'), findsOneWidget);

    client.refresh(
      _report('estimating', true, timeNs: '1790000001123456789'),
      scheduled: false,
    );
    await tester.pump();
    expect(find.text('Estimated PTP timescale time'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stale snapshot marks the observation and hides measurements', (
    tester,
  ) async {
    final client = _Client(_report('stale', false));
    await tester.pumpWidget(
      MaterialApp(home: PtpPage(client: client, isActive: false)),
    );

    expect(find.text('Stale observation'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.data == '—' &&
            widget.style?.fontFamily == 'monospace',
      ),
      findsOneWidget,
    );
    expect(find.text('—'), findsWidgets);
    expect(find.text('2300 ns'), findsNothing);
    expect(
      find.text('Software timestamps limit the accuracy of these estimates.'),
      findsOneWidget,
    );
  });
}

class _Client extends EtherGallopClient {
  _Client(this._report);

  EtherGallopReport? _report;
  int _generation = 1;
  int _failureGeneration = 0;
  bool _scheduled = false;

  void refresh(EtherGallopReport value, {required bool scheduled}) {
    _report = value;
    _scheduled = scheduled;
    _generation++;
    notifyListeners();
  }

  @override
  EtherGallopReport? get report => _report;

  @override
  int get reportRefreshGeneration => _generation;

  @override
  int get reportRefreshFailureGeneration => _failureGeneration;

  @override
  bool get lastReportWasScheduledRefresh => _scheduled;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

EtherGallopReport _report(
  String state,
  bool valid, {
  String timeNs = '1790000000123456789',
}) => EtherGallopReport(
  revision: 1,
  data: {
    'linkUp': true,
    'ipv4Configured': true,
    'ptp': {
      'state': state,
      'statusCode': 0,
      'detected': true,
      'sampleValid': valid,
      'masterValid': true,
      'gmValid': true,
      'observedBest': true,
      'offsetValid': valid,
      'delayValid': valid,
      'rateValid': false,
      'ptpTimeValid': true,
      'announceValid': false,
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
      'ratePpb': null,
      'localPtpTimeNs': timeNs,
      'syncCount': 40,
      'followUpCount': 40,
      'delayReqCount': 8,
      'delayRespCount': 8,
      'announceCount': 3,
      'announce': null,
      'timestampMode': 'software/receive-task',
    },
  },
);
