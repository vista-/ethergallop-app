import 'dart:async';

import 'package:ethergallop/data/ble/generated/report.pb.dart';
import 'package:ethergallop/data/ble/report_session.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/report_frames.dart';

void main() {
  late ReportSession session;
  late EtherGallopReport current;
  late List<int> writes;
  void play(List entries) {
    for (final e in entries) {
      for (final f in e['frames']) {
        session.receive(hexBytes(f));
      }
    }
  }

  setUp(() {
    writes = [];
    session = ReportSession(
      maxValueLength: 512,
      refresh: (id) async {
        writes.add(id);
      },
      publish: (r) => current = r,
    );
    session.expectAll();
  });
  tearDown(() => session.dispose());

  test('L2 PTP works before DHCP and survives only on the same link', () {
    final link = Connection(enabled: true, linkUp: true, linkId: 7);
    void connect(int revision) {
      session.receive(
        frame(1, revision, Section(connection: link).writeToBuffer()),
      );
    }

    connect(1);
    final sample = Ptp(
      linkId: 7,
      localId: List.filled(8, 0),
      sampleValid: true,
    );
    session.receive(frame(8, 1, Section(ptp: sample).writeToBuffer()));
    final original = current.ptp;
    expect(original, sample);

    link.ipv4 = Ipv4(addressId: 11, dhcp: Lease());
    connect(2);
    expect(current.ptp, same(original));
    link.ipv4.addressId++;
    connect(3);
    expect(current.ptp, same(original));
    link.clearIpv4();
    connect(4);
    expect(current.ptp, same(original));
    link.linkId++;
    connect(5);
    expect(current.ptp, isNull);
    expect(writes, isEmpty);
  });

  for (final (link, address) in [(0, 0), (7, 11), (8, 0), (0, 12)]) {
    test(
      'reject PTP with link $link and address $address on link 7, address 11',
      () async {
        final connection = Connection(
          enabled: true,
          linkUp: true,
          linkId: 7,
          ipv4: Ipv4(addressId: 11, dhcp: Lease()),
        );
        session.receive(
          frame(1, 1, Section(connection: connection).writeToBuffer()),
        );
        final sample = Ptp(
          linkId: link,
          addressId: address,
          localId: List.filled(8, 0),
        );
        session.receive(frame(8, 1, Section(ptp: sample).writeToBuffer()));
        await Future<void>.delayed(Duration.zero);
        expect(current.ptp, isNull);
        expect(writes, [1, 8]);
      },
    );
  }

  test(
    'firmware snapshots replace independently and invalidate immediately',
    () {
      play(fixture['initial']);
      expect(current.ipv4!.pingGateway.lossPct, 100);
      expect(current.options!.rawOptions, isEmpty);
      expect(current.ptp!.offsetNs.toInt(), 0);
      expect(current.ptp!.localPtpTimeNs.toString(), '9007199254740993');
      expect(observedText(current.lldp!.systemName), 'lab�');
      expect(current.ipv6Configured, isFalse);
      play(fixture['dualStack']);
      expect(current.ipv6!.hasStartedMs(), isTrue);
      expect(current.ipv6!.startedMs.toInt(), 0);
      expect(current.ipv4!.captivePortal.verdict, Portal_Verdict.DETECTED);
      play([fixture['linkLoss'].first]);
      expect(current.linkUp, isFalse);
      expect([
        current.ptp,
        current.lldp,
        current.options,
        current.route,
        current.ipv4,
        current.ipv6,
      ], everyElement(isNull));
      play(fixture['linkLoss']);
      expect(current.connection!.enabled, isTrue);
      expect(current.ipv4!.state, Family_State.NOT_APPLICABLE);
      expect(current.identity!.deviceName, 'Lab 🔌');
      expect(current.identity!.ethernetMac, hexBytes('02000abcdeff'));
      expect(writes, isEmpty);
    },
  );
  test('legacy identity is accepted and a malformed MAC triggers refresh', () {
    final legacy = Section(identity: Identity(deviceName: 'Legacy'));
    session.receive(frame(2, 1, legacy.writeToBuffer()));
    expect(current.identity!.ethernetMac, isEmpty);
    final invalid = Section(
      identity: Identity(deviceName: 'Invalid', ethernetMac: [0, 1]),
    );
    session.receive(frame(2, 2, invalid.writeToBuffer()));
    expect(current.identity!.deviceName, 'Legacy');
    expect(writes, [2]);
  });

  test('withdrawal and same-address renewal fence obsolete network data', () {
    play(fixture['initial']);
    play([fixture['lldpWithdrawal']]);
    expect(current.lldp, isNull);
    final c = current.connection!.deepCopy();
    c.ipv4.addressId++;
    session.receive(frame(1, 7, Section(connection: c).writeToBuffer()));
    expect(current.options, isNull);
    expect(current.ptp, isNull);
    expect(current.ipv4, isNull);
    expect(current.route, isNotNull);
    play([fixture['initial'][4]]);
    expect(current.options, isNull);
    expect(writes, contains(1));
  });
  testWidgets(
    'a whole missing section and a lost terminal update trigger bounded refresh',
    (tester) async {
      session.expectAll();
      play((fixture['initial'] as List).sublist(0, 7));
      await tester.pump(const Duration(seconds: 4));
      expect(writes, [8]);
      await tester.pump(const Duration(seconds: 6));
      expect(writes, contains(3));
      await tester.pump(const Duration(seconds: 16));
      expect(current.unavailable, containsAll([3, 8]));
      expect(writes.length, 4);
      session.dispose();
      await tester.pump(const Duration(minutes: 1));
      expect(writes.length, 4);
    },
  );

  testWidgets(
    'equal resend resolves a read but cannot complete a requested job',
    (tester) async {
      session.expectAll();
      play(fixture['initial']);
      final identity = current.identity;
      session.expectUpdate(2);
      session.expectUpdate(7, changed: true);
      await tester.pump(const Duration(seconds: 4));
      expect(writes, containsAll([2, 7]));
      play([fixture['initial'][1], fixture['initial'][6]]);
      await tester.pump(const Duration(seconds: 4));
      expect(writes.where((id) => id == 2), hasLength(1));
      expect(writes.where((id) => id == 7), hasLength(2));
      expect(current.identity, same(identity));
      session.dispose();
    },
  );
  testWidgets('a hung refresh write cannot consume the last retry', (
    tester,
  ) async {
    session.dispose();
    session = ReportSession(
      maxValueLength: 512,
      refresh: (id) {
        writes.add(id);
        return Completer<void>().future;
      },
      publish: (r) => current = r,
    );
    session.expectUpdate(8);
    await tester.pump(const Duration(seconds: 13));
    expect(writes, [8, 8]);
    expect(current.unavailable, contains(8));
    session.dispose();
  });
  test('same revision cannot turn a withdrawal into a neighbor', () {
    play(fixture['initial']);
    final neighbor = current.lldp!;
    play([fixture['lldpWithdrawal']]);
    session.receive(
      frame(
        6,
        fixture['lldpWithdrawal']['revision'],
        Section(lldp: neighbor).writeToBuffer(),
      ),
    );
    expect(current.lldp, isNull);
    expect(writes, [6]);
  });

  testWidgets(
    'losing connection context suspends dependent retries until it returns',
    (tester) async {
      session.expectAll();
      play(fixture['initial']);
      session.expectUpdate(1);
      await tester.pump(const Duration(seconds: 13));
      expect(current.unavailable, containsAll([1, 3, 4, 5, 6, 7, 8]));
      expect(current.connection, isNull);
      expect(current.lldp, isNull);
      expect(current.identity, isNotNull);
      writes.clear();
      await tester.pump(const Duration(seconds: 30));
      expect(writes, isEmpty);
      play(fixture['initial']);
      expect(current.unavailable, isEmpty);
      expect(current.lldp, isNotNull);
      session.dispose();
    },
  );
  testWidgets(
    'a session disposed mid-section ignores the rest of the transfer',
    (tester) async {
      session.expectAll();
      final frames = fixture['initial'][0]['frames'] as List;
      final bytes = hexBytes(frames.first);
      session.receive(bytes.sublist(0, 11));
      session.dispose();
      play(fixture['initial']);
      await tester.pump(const Duration(seconds: 20));
      expect(writes, isEmpty);
    },
  );
}
