import 'dart:typed_data';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/capture_filter.dart';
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

  test('UDP filters include mDNS protocol packets', () {
    const mdns = CaptureDecodedPacket(
      protocol: 'mDNS',
      source: 'a',
      destination: 'b',
      summary: '',
      details: {},
      sourcePort: 5353,
      destinationPort: 5353,
      ipVersion: 4,
      ipProtocol: 17,
    );
    expect(CaptureFilter.parse('udp && mdns').matches(record, mdns), isTrue);
    expect(
      CaptureFilter.parse('udp.port == 5353').matches(record, mdns),
      isTrue,
    );
  });

  test('LLDP and CDP protocol filters match only their protocol labels', () {
    const lldp = CaptureDecodedPacket(
      protocol: 'LLDP',
      source: 'a',
      destination: 'b',
      summary: '',
      details: {},
    );
    const cdp = CaptureDecodedPacket(
      protocol: 'CDP',
      source: 'a',
      destination: 'b',
      summary: '',
      details: {},
    );
    const arp = CaptureDecodedPacket(
      protocol: 'ARP',
      source: 'a',
      destination: 'b',
      summary: '',
      details: {},
    );
    final discovery = CaptureFilter.parse('lldp || cdp');

    expect(discovery.matches(record, lldp), isTrue);
    expect(discovery.matches(record, cdp), isTrue);
    expect(discovery.matches(record, arp), isFalse);
  });

  test('UDP filter matches SSDP and DHCP labels by IP protocol number', () {
    for (final label in ['SSDP', 'DHCPv4', 'DHCPv6']) {
      final packet = CaptureDecodedPacket(
        protocol: label,
        source: 'a',
        destination: 'b',
        summary: '',
        details: const {},
        ipProtocol: 17,
      );
      expect(CaptureFilter.parse('udp').matches(record, packet), isTrue);
    }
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
