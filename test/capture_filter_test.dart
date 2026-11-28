import 'dart:typed_data';

import 'package:ethergallop/capture.dart';
import 'package:ethergallop/capture_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final record = CaptureRecord(
    sequence: 1,
    timestampUs: 1,
    originalLength: 60,
    direction: 0,
    truncated: false,
    bytes: Uint8List(60),
  );
  const tcp = CaptureDecodedPacket(
    protocol: 'TCP',
    source: 'a',
    destination: 'b',
    summary: '',
    details: {},
    sourcePort: 443,
    destinationPort: 50100,
    ipVersion: 4,
    sourceAddress: '192.0.2.10',
    destinationAddress: '198.51.100.4',
  );

  test('parses protocol, comparison, boolean, grouping, and CIDR filters', () {
    expect(
      CaptureFilter.parse('tcp && ip.src == 192.0.2.0/24').matches(record, tcp),
      isTrue,
    );
    expect(
      CaptureFilter.parse('udp || (tcp && !tcp.port == 80)')
          .matches(record, tcp),
      isTrue,
    );
    expect(
      CaptureFilter.parse('ip.addr == 198.51.100.0/24 ').matches(record, tcp),
      isTrue,
    );
    const ipv6 = CaptureDecodedPacket(
      protocol: 'TCP',
      source: 'a',
      destination: 'b',
      summary: '',
      details: {},
      sourcePort: 443,
      destinationPort: 50100,
      ipVersion: 6,
      sourceAddress: '2001:db8:1::1',
      destinationAddress: '2001:db8:2::1',
    );
    expect(
      CaptureFilter.parse('ipv6.src == 2001:db8::/32').matches(record, ipv6),
      isTrue,
    );
    const arp = CaptureDecodedPacket(
      protocol: 'ARP',
      source: '192.0.2.1',
      destination: '192.0.2.2',
      summary: '',
      details: {},
      sourceAddress: '192.0.2.1',
      destinationAddress: '192.0.2.2',
    );
    expect(
      CaptureFilter.parse('ip.addr == 192.0.2.1').matches(record, arp),
      isFalse,
    );
  });

  test(
    'rejects unsupported syntax and malformed comparisons at parse time',
    () {
      for (final input in [
        'http',
        'tcp.port ==',
        'tcp.port == 70000',
        'ip.src == 192.0.2.1/24/3',
        'ip.src == 192.0.2.1 &&',
        '${List.filled(17, '(').join()}tcp${List.filled(17, ')').join()}',
      ]) {
        expect(
          () => CaptureFilter.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
    },
  );
}
