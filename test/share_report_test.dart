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
