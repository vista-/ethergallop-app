import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/sharing/share_report.dart';

void main() {
  test('status report includes connection and all report sections', () {
    final report = EtherGallopReport(
      revision: 1,
      data: {
        'linkUp': true,
        'ipv4Configured': true,
        'dhcp': {'valid': true, 'ip': '192.0.2.4'},
        'netdiag': {
          'captivePortal': false,
          'externalIp': {'ipv6': '2001:0DB8:0:0:0:0:0:1'},
        },
        'lldp': {'systemName': 'switch-a'},
      },
    );
    final text = statusMarkdown(
      title: 'Tester status',
      report: report,
      status: DeviceStatus.connected,
      deviceName: 'Lab',
    );
    expect(text, contains('# Tester status'));
    expect(text, contains('Status: connected'));
    expect(text, contains('Link: Up'));
    expect(text, contains('Address: 192.0.2.4'));
    expect(text, contains('Captive portal: false'));
    expect(text, contains('ipv6: 2001:db8::1'));
    expect(text, contains('System name: switch-a'));
  });

  test('version 2 status uses IPv4 sections and hides failed measurements', () {
    final report = EtherGallopReport(
      revision: 1,
      version: 2,
      data: {
        'connection': {
          'linkUp': true,
          'ipv4': {
            'configured': true,
            'dhcp': {'valid': true, 'ip': '192.0.2.9'},
          },
          'ipv6': {'configured': false},
        },
        'netdiag': {
          'uptimeS': 12,
          'ipv4': {
            'state': 'complete',
            'externalIp': {'ran': true, 'ok': false, 'address': '198.51.100.4'},
            'pmtud': {'ran': true, 'ok': false, 'pmtu': 1400},
            'pingGateway': {'ran': false, 'rttAvgMs': 0},
          },
          'ipv6': {
            'externalIp': {'ran': true, 'ok': true, 'address': '2001:db8::1'},
          },
        },
      },
    );

    final text = statusMarkdown(
      title: 'Tester status',
      report: report,
      status: DeviceStatus.connected,
    );
    expect(text, contains('Address: 192.0.2.9'));
    expect(text, contains('Uptime at pass (s): 12'));
    expect(text, contains('Gateway ping: Not run'));
    expect(text, isNot(contains('198.51.100.4')));
    expect(text, isNot(contains('2001:db8::1')));
    expect(text, isNot(contains('pmtu: 1400')));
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
      revision: 2,
      data: {
        'linkUp': true,
        'ipv4Configured': true,
        'ptp': {
          'state': 'estimating',
          'statusCode': 0,
          'sampleValid': true,
          'masterValid': true,
          'gmValid': false,
          'observedBest': true,
          'offsetValid': true,
          'delayValid': false,
          'rateValid': true,
          'ptpTimeValid': true,
          'announceValid': true,
          'localId': '001122fffe334455',
          'masterId': 'aabbccfffe667788',
          'gmId': null,
          'masterPortNumber': 1,
          'domain': 0,
          'profile': 'default',
          'lastRxAgeMs': 120,
          'offsetNs': 2300,
          'pathDelayNs': null,
          'ratePpb': 3.0,
          'localPtpTimeNs': '1790000000123456789',
          'syncCount': 40,
          'followUpCount': 40,
          'delayReqCount': 8,
          'delayRespCount': 8,
          'announceCount': 3,
          'announce': {'clockClass': 248, 'stepsRemoved': 0},
        },
      },
    );
    final text = ptpMarkdown(title: 'PTP', report: report);
    expect(text, contains('State: estimating'));
    expect(text, contains('Receive age: 120 ms'));
    expect(text, contains('Selected master: aabbccfffe667788'));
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
      revision: 3,
      data: {
        'linkUp': true,
        'ipv4Configured': true,
        'ptp': {
          'state': 'stale',
          'sampleValid': true,
          'masterValid': true,
          'gmValid': true,
          'offsetValid': true,
          'delayValid': true,
          'rateValid': true,
          'ptpTimeValid': true,
          'localId': '001122FFFE334455',
          'masterId': 'not-an-id',
          'gmId': 'AABBCCFFFE667788',
          'offsetNs': 12,
          'pathDelayNs': 13,
          'ratePpb': 14,
          'localPtpTimeNs': '1790000000123456789',
        },
      },
    );
    final text = ptpMarkdown(title: 'PTP', report: report);
    expect(text, contains('This is the last observation. It is stale.'));
    expect(text, contains('Receive age: —'));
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
        revision: 4,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'ptp': {
            'state': 'error',
            'statusCode': 7,
            'sampleValid': true,
            'offsetValid': true,
            'offsetNs': 100,
          },
        },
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
