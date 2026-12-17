import 'package:fixnum/fixnum.dart';
import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;

import '../../fixtures/reports.dart';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/sharing/share_report.dart';

void main() {
  test('untrusted tester text cannot inject headings or links', () {
    final text = statusMarkdown(
      title: 'Test\n## Forged',
      status: DeviceStatus.connected,
      report: EtherGallopReport(
        lldp: pb.Neighbor(systemName: 'switch\n[link](url)'.codeUnits),
      ),
    );
    expect(text, isNot(contains('\n## Forged')));
    expect(text, contains(r'switch \[link\](url)'));
  });

  test('Status includes pending IPv4 and complete IPv6 and never renders failed values', () {
    final v4 = completeFamily(11, 2)
      ..pingTarget = '192.0.2.20'
      ..dnsTcpHost = 'lab.example'
      ..state = pb.Family_State.PENDING
      ..pmtud = pb.PathMtu(
        state: pb.TestState.FAILED,
        reason: pb.Reason.IO,
        error: -17,
        pmtu: 1400,
      )
      ..externalIp = pb.ExternalIp(
        state: pb.TestState.WAITING,
        address: 'bad'.codeUnits,
      );
    final report = EtherGallopReport(
      connection: pb.Connection(
        enabled: true,
        linkUp: true,
        ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease(ip: '192.0.2.4')),
        ipv6: pb.Ipv6(addressId: 12, prefixLength: 0, address: '2001:db8::4'),
      ),
      ipv4: v4,
      ipv6: completeFamily(12, 1, ipv6: true),
      lldp: pb.Neighbor(systemName: 'switch-a'.codeUnits),
    );
    final text = statusMarkdown(
      title: 'Tester status',
      report: report,
      status: DeviceStatus.connected,
      deviceName: 'Lab',
    );
    for (final value in [
      '# Tester status',
      'Status: connected',
      'Link: Up',
      'Address: 192.0.2.4',
      'System name: switch-a',
      'IPv4 — In progress',
      'Internet ping (192.0.2.20)',
      'DNS Ping (lab.example)',
      'DNS TCP :80 (lab.example)',
      'Internet ping (2606:4700:4700::1111)',
      'DNS Ping (google.com)',
      'DNS TCP :80 (google.com)',
      'IPv6 — Complete',
      'External IPv6: 2001:db8::1',
      'Uptime at test: 0.100 s',
      '2001:db8::4/0',
      'Not detected',
      'External IPv4: Waiting',
      'Failed (I/O) (-17)',
    ]) {
      expect(text, contains(value));
    }
    expect(text, isNot(contains('1400')));
    expect(text, isNot(contains('bad')));
  });
  test('Status reports no current data explicitly', () {
    expect(
      statusMarkdown(
        title: 'Empty',
        report: null,
        status: DeviceStatus.disconnected,
      ),
      contains('No tester report available.'),
    );
  });
  test('capture report has packet structure and tolerates short frames', () {
    final text = captureMarkdown(
      title: 'Capture',
      records: [
        CaptureRecord(
          sequence: 3,
          timestampUs: 0,
          originalLength: 2,
          direction: 0,
          truncated: false,
          bytes: Uint8List.fromList([1, 2]),
        ),
      ],
    );
    expect(text, contains('# Capture'));
    expect(text, contains('=====|\n'));
    expect(text, contains('Eth  | Incomplete Ethernet header'));
    expect(text, contains('Incomplete Ethernet header'));
  });

  test('PTP share includes visible fields and respects validity flags', () {
    final report = EtherGallopReport(
      connection: pb.Connection(
        enabled: true,
        linkUp: true,
        linkId: 1,
        ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
      ),
      ptp: pb.Ptp(
        linkId: 1,
        state: pb.Ptp_State.ESTIMATING,
        statusCode: 0,
        sampleValid: true,
        observedBest: true,
        localId: [0, 17, 34, 255, 254, 51, 68, 85],
        masterId: [170, 187, 204, 255, 254, 102, 119, 136],
        masterPortNumber: 1,
        domain: 0,
        lastRxAgeMs: 120,
        offsetNs: Int64(2300),
        ratePpb: 3,
        localPtpTimeNs: Int64(1790000000123456789),
        syncCount: 40,
        followUpCount: 40,
        delayReqCount: 8,
        delayRespCount: 8,
        announceCount: 3,
        announce: pb.Announce(clockClass: 248, stepsRemoved: 0),
      ),
    );
    final text = ptpMarkdown(title: 'PTP', report: report);
    expect(text, contains('State: estimating'));
    expect(text, contains('Context: Ethernet (L2)'));
    expect(text, contains('Receive age: 120 ms'));
    expect(text, contains('Selected master: aa:bb:cc:ff:fe:66:77:88'));
    expect(text, contains('Grandmaster: —'));
    expect(text, contains('Offset residual: 2300 ns'));
    expect(text, contains('Path delay: —'));
    expect(
      text,
      contains('Estimated local PTP timescale time: 14:13:20.1 (not UTC)'),
    );
    expect(text, contains('Clock class: 248'));
    expect(text, contains('Sync count: 40'));
  });

  test('PTP export marks stale data and malformed or missing fields', () {
    final report = EtherGallopReport(
      connection: pb.Connection(
        enabled: true,
        linkUp: true,
        linkId: 1,
        ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
      ),
      ptp: pb.Ptp(
        addressId: 11,
        state: pb.Ptp_State.STALE,
        sampleValid: true,
        localId: [],
        masterId: [],
        gmId: [],
        offsetNs: Int64(12),
        pathDelayNs: Int64(13),
        ratePpb: 14,
        localPtpTimeNs: Int64(1790000000123456789),
      ),
    );
    final text = ptpMarkdown(title: 'PTP', report: report);
    expect(text, contains('This is the last observation. It is stale.'));
    expect(text, contains('Context: IPv4'));
    expect(text, contains('Receive age: 0 ms'));
    expect(text, contains('Local identity: —'));
    expect(text, contains('Selected master: —'));
    expect(text, contains('Grandmaster: —'));
    expect(text, contains('Offset residual: —'));
    expect(text, contains('Estimated local PTP timescale time: — (not UTC)'));
  });

  test(
    'PTP error export reports code and does not claim current measurements',
    () {
      final report = EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
        ptp: pb.Ptp(
          addressId: 11,
          state: pb.Ptp_State.ERROR,
          statusCode: 7,
          sampleValid: true,
          offsetNs: Int64(100),
        ),
      );
      final text = ptpMarkdown(title: 'PTP', report: report);
      expect(text, contains('Measurements may not be current.'));
      expect(text, contains('Status code: 7'));
      expect(text, contains('Offset residual: —'));
    },
  );

  test('IPv6 UDP capture follows the packet row layout', () {
    final frame = <int>[
      ...List<int>.filled(12, 0),
      0x86,
      0xdd,
      0x60,
      0,
      0,
      0,
      0,
      8,
      17,
      64,
      ...List<int>.filled(32, 0),
      0x04,
      0xd2,
      0x00,
      0x35,
      0,
      8,
      0x12,
      0x34,
    ];
    final text = captureMarkdown(
      title: 'Capture',
      records: [
        CaptureRecord(
          sequence: 8,
          timestampUs: 100,
          originalLength: frame.length,
          direction: 0,
          truncated: false,
          bytes: Uint8List.fromList(frame),
        ),
      ],
    );
    expect(
      text,
      contains(
        '=====|\nEth  | 00:00:00:00:00:00 > 00:00:00:00:00:00 et IPv6 len 62',
      ),
    );
    expect(text, contains('Ip6  | :: > :: tc 0 fl 0 len 8 ttl 64 proto Udp'));
    expect(text, contains('UDP  | 1234 > 53 len 8 chk 4660'));
  });
}
