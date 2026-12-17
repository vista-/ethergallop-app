import 'package:ethergallop/domain/ptp.dart';
import 'package:fixnum/fixnum.dart';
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

  testWidgets('unrelated notifications run, repeated PTP anchor freezes', (
    tester,
  ) async {
    final client = _Client(_report('estimating', true));
    await tester.pumpWidget(
      MaterialApp(home: PtpPage(client: client, isActive: true)),
    );
    client.refresh(client.report!);
    await tester.pump();
    expect(find.text('Estimated PTP timescale time'), findsOneWidget);

    client.refresh(_report('estimating', true));
    await tester.pump();
    expect(find.text('Last PTP timescale estimate'), findsOneWidget);

    client.refresh(_report('estimating', true, timeNs: '1790000001123456789'));
    await tester.pump();
    expect(find.text('Estimated PTP timescale time'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new link or IPv4 context starts a fresh clock', (
    tester,
  ) async {
    final client = _Client(_report('estimating', true, linkId: 7));
    await tester.pumpWidget(
      MaterialApp(home: PtpPage(client: client, isActive: true)),
    );
    expect(find.text('Ethernet (L2)'), findsOneWidget);
    client.refresh(_report('estimating', true, linkId: 8));
    await tester.pump();
    expect(find.text('Estimated PTP timescale time'), findsOneWidget);
    client.refresh(_report('estimating', true));
    await tester.pump();
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.text('Estimated PTP timescale time'), findsOneWidget);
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
  void refresh(EtherGallopReport value) {
    _report = value;
    notifyListeners();
  }

  @override
  EtherGallopReport? get report => _report;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

EtherGallopReport _report(
  String state,
  bool valid, {
  int linkId = 0,
  String timeNs = '1790000000123456789',
}) => EtherGallopReport(
  ptp: Ptp(
    linkId: linkId,
    addressId: linkId == 0 ? 11 : 0,
    state: state == 'stale' ? Ptp_State.STALE : Ptp_State.ESTIMATING,
    sampleValid: valid,
    offsetNs: Int64(2300),
    localPtpTimeNs: Int64.parseInt(timeNs),
  ),
);
