import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/domain/capture.dart';

Uint8List fragment(
  int session,
  int sequence,
  int offset,
  int total,
  List<int> payload, {
  bool first = false,
  bool last = false,
}) {
  final b = Uint8List(16 + payload.length);
  b[0] = 1;
  b[1] = (first ? 1 : 0) | (last ? 2 : 0);
  void put32(int o, int n) {
    for (var i = 0; i < 4; i++) {
      b[o + i] = (n >> (8 * i)) & 255;
    }
  }

  b[2] = session & 255;
  b[3] = (session >> 8) & 255;
  b[4] = (session >> 16) & 255;
  b[5] = (session >> 24) & 255;
  put32(6, sequence);
  b[10] = offset & 255;
  b[11] = offset >> 8;
  b[12] = total & 255;
  b[13] = total >> 8;
  b.setRange(16, b.length, payload);
  return b;
}

List<int> record(
  int sequence,
  List<int> packet, {
  int original = -1,
  int direction = 0,
  int flags = 0,
}) {
  final n = packet.length, out = List<int>.filled(18 + n, 0);
  for (var i = 0; i < 4; i++) {
    out[i] = (sequence >> (8 * i)) & 255;
  }
  for (var i = 0; i < 8; i++) {
    out[4 + i] = (sequence >> (8 * i)) & 255;
  }
  final olen = original < 0 ? n : original;
  out[12] = olen & 255;
  out[13] = olen >> 8;
  out[14] = n & 255;
  out[15] = n >> 8;
  out[16] = direction;
  out[17] = flags;
  out.setRange(18, out.length, packet);
  return out;
}

Uint8List ipv4UdpFrame(int sourcePort, int destinationPort, List<int> payload) {
  final udpLength = 8 + payload.length, ipLength = 20 + udpLength;
  return Uint8List.fromList([
    ...List<int>.filled(12, 0),
    0x08,
    0x00,
    0x45,
    0,
    ipLength >> 8,
    ipLength & 255,
    0,
    0,
    0,
    0,
    64,
    17,
    0,
    0,
    192,
    0,
    2,
    1,
    192,
    0,
    2,
    2,
    sourcePort >> 8,
    sourcePort & 255,
    destinationPort >> 8,
    destinationPort & 255,
    udpLength >> 8,
    udpLength & 255,
    0,
    0,
    ...payload,
  ]);
}

Uint8List ipv6UdpFrame(int sourcePort, int destinationPort, List<int> payload) {
  final udpLength = 8 + payload.length;
  return Uint8List.fromList([
    ...List<int>.filled(12, 0),
    0x86,
    0xdd,
    0x60,
    0,
    0,
    0,
    udpLength >> 8,
    udpLength & 255,
    17,
    64,
    ...List<int>.filled(32, 0),
    sourcePort >> 8,
    sourcePort & 255,
    destinationPort >> 8,
    destinationPort & 255,
    udpLength >> 8,
    udpLength & 255,
    0,
    0,
    ...payload,
  ]);
}

Uint8List dhcp4Frame(List<int> options) => ipv4UdpFrame(68, 67, [
  ...List<int>.filled(236, 0),
  0x63,
  0x82,
  0x53,
  0x63,
  ...options,
]);

CaptureDecodedPacket decodeFrame(Uint8List frame) => decodeCapturePacket(
  CaptureRecord(
    sequence: 1,
    timestampUs: 0,
    originalLength: frame.length,
    direction: 0,
    truncated: false,
    bytes: frame,
  ),
);

void main() {
  test('exports DHCPv4 option names and value decoding', () {
    expect(dhcp4OptionName(53), 'Message Type (0x35)');
    expect(dhcp4OptionName(200), 'Option 200 (0xc8)');
    expect(decodeDhcp4OptionValue(53, [3]), 'Request (0x03)');
    expect(decodeDhcp4OptionValue(6, [8, 8, 8, 8]), '8.8.8.8');
    expect(decodeDhcp4OptionValue(200, [0xab, 0xcd]), 'ab cd');
  });

  test('status validates exact length, version, and active value', () {
    final bytes = Uint8List(32)
      ..[0] = 1
      ..[1] = 1
      ..[4] = 0x78
      ..[5] = 0x56;
    final status = CaptureStatus.parse(bytes);
    expect(status.active, isTrue);
    expect(status.sessionId, 0x5678);
    expect(
      () => CaptureStatus.parse(bytes.sublist(0, 22)),
      throwsFormatException,
    );
    bytes[1] = 2;
    expect(() => CaptureStatus.parse(bytes), throwsFormatException);
  });

  test(
    'reassembles out of order, preserves wraparound, and enforces session',
    () {
      final parser = CaptureReassembler()..reset(sessionId: 7);
      final body = record(0xffffffff, const [0x02]);
      expect(
        parser.add(
          fragment(
            7,
            0xffffffff,
            body.length ~/ 2,
            body.length,
            body.sublist(body.length ~/ 2),
            last: true,
          ),
        ),
        isEmpty,
      );
      final packet = parser.add(
        fragment(
          7,
          0xffffffff,
          0,
          body.length,
          body.sublist(0, body.length ~/ 2),
          first: true,
        ),
      );
      expect(packet.single.sequence, 0xffffffff);
      expect(packet.single.truncated, isFalse);
      expect(
        parser.add(fragment(8, 0, 0, 1, [0], first: true, last: true)),
        isEmpty,
      );
      final next = record(0, [0x00]);
      expect(
        parser
            .add(fragment(7, 0, 0, next.length, next, first: true, last: true))
            .single
            .sequence,
        0,
      );
      expect(parser.recordGaps, 0);
      expect(parser.batchGaps, 0);
    },
  );

  test(
    'rejects hostile metadata, conflicting overlaps, and malformed batches',
    () {
      final parser = CaptureReassembler()..reset(sessionId: 3);
      expect(parser.add(fragment(3, 1, 0, 2, [1], first: true)), isEmpty);
      expect(parser.add(fragment(3, 1, 0, 2, [2], first: true)), isEmpty);
      expect(parser.discardedBatches, 1);
      final bad = List<int>.filled(18, 0)
        ..[14] = 1; // claims one absent frame byte
      expect(
        parser.add(fragment(3, 2, 0, bad.length, bad, first: true, last: true)),
        isEmpty,
      );
      expect(parser.malformedBatches, 1);
      expect(parser.add(fragment(3, 3, 0, 1025, [0], first: true)), isEmpty);
      expect(
        parser.add(fragment(3, 4, 0, 1, [0], first: true, last: true)),
        isEmpty,
      );
    },
  );

  test('accepts captures through 384 bytes and rejects invalid lengths', () {
    final parser = CaptureReassembler()..reset(sessionId: 9);

    List<CaptureRecord> parseRecord(List<int> body, int batchSequence) =>
        parser.add(
          fragment(
            9,
            batchSequence,
            0,
            body.length,
            body,
            first: true,
            last: true,
          ),
        );

    expect(
      parseRecord(record(1, List<int>.filled(256, 0)), 1).single.capturedLength,
      256,
    );
    expect(
      parseRecord(record(2, List<int>.filled(384, 0)), 2).single.capturedLength,
      384,
    );
    expect(parseRecord(record(3, List<int>.filled(385, 0)), 3), isEmpty);
    expect(parser.malformedBatches, 1);

    final tooShortOriginal = record(4, [1], original: 0);
    expect(parseRecord(tooShortOriginal, 4), isEmpty);
    final missingBytes = record(5, [1]).sublist(0, 18);
    expect(parseRecord(missingBytes, 5), isEmpty);
    expect(parser.malformedBatches, 3);
  });

  test('reassembles a 402-byte record across small MTU fragments', () {
    final parser = CaptureReassembler()..reset(sessionId: 10);
    final body = record(1, List<int>.filled(384, 0x5a));
    expect(body.length, 402);
    List<CaptureRecord> result = const [];
    const chunkSize = 40;
    for (var offset = 0; offset < body.length; offset += chunkSize) {
      final end = (offset + chunkSize).clamp(0, body.length);
      result = parser.add(
        fragment(
          10,
          1,
          offset,
          body.length,
          body.sublist(offset, end),
          first: offset == 0,
          last: end == body.length,
        ),
      );
    }
    expect(result.single.capturedLength, 384);
    expect(result.single.bytes, List<int>.filled(384, 0x5a));
  });

  test('decodes DHCPv4 option 53 beyond byte 256 after reassembly', () {
    final dhcp = <int>[
      1,
      1,
      6,
      0,
      ...List<int>.filled(232, 0),
      0x63,
      0x82,
      0x53,
      0x63,
      ...List<int>.filled(98, 0),
      53,
      1,
      1,
      255,
    ];
    expect(dhcp.length, 342);
    final frame = ipv4UdpFrame(68, 67, dhcp);
    expect(frame.length, 384);
    final body = record(1, frame);
    final parser = CaptureReassembler()..reset(sessionId: 11);
    List<CaptureRecord> records = const [];
    const chunkSize = 40;
    for (var offset = 0; offset < body.length; offset += chunkSize) {
      final end = (offset + chunkSize).clamp(0, body.length);
      records = parser.add(
        fragment(
          11,
          1,
          offset,
          body.length,
          body.sublist(offset, end),
          first: offset == 0,
          last: end == body.length,
        ),
      );
    }

    expect(
      decodeCapturePacket(records.single).details['messageType'],
      'Discover (0x01)',
    );
  });

  test('decodes DHCPv4 option detail rows, duplicates, unknown, malformed and truncation', () {
    final packet = decodeFrame(
      dhcp4Frame([
        1,
        4,
        255,
        255,
        255,
        0,
        51,
        4,
        0,
        0,
        0,
        60,
        1,
        4,
        255,
        255,
        255,
        128,
        200,
        2,
        0xab,
        0xcd,
        6,
        3,
        1,
        2,
        3,
        255,
      ]),
    );
    expect(packet.details['tlv.0.Subnet Mask (0x01)'], '255.255.255.0');
    expect(packet.details['tlv.1.Lease Time (0x33)'], '60 seconds');
    expect(packet.details['tlv.2.Subnet Mask (0x01)'], '255.255.255.128');
    expect(packet.details['tlv.3.Option 200 (0xc8)'], 'ab cd');
    expect(
      packet.details['tlv.4.DNS Servers (0x06)'],
      '01 02 03 (malformed length 3)',
    );
    expect(packet.details['options'], contains('Subnet Mask (0x01)'));

    final truncated = decodeFrame(dhcp4Frame([1, 4, 255, 255]));
    expect(truncated.details['options'], contains('value truncated'));
    expect(truncated.details.keys.where((k) => k.startsWith('tlv.')), isEmpty);
  });

  test('decodes DHCPv6 option details and leaves incomplete options without values', () {
    final options = <int>[
      0,
      7,
      0,
      1,
      5,
      0,
      8,
      0,
      2,
      0,
      42,
      0,
      23,
      0,
      16,
      ...List<int>.filled(15, 0),
      1,
      0,
      14,
      0,
      0,
      0,
      99,
      0,
      2,
      0xaa,
      0xbb,
    ];
    final frame = ipv6UdpFrame(546, 547, [1, 0, 0, 1, ...options]);
    final packet = decodeFrame(frame);
    expect(packet.details['tlv.0.Preference (0x0007)'], '5');
    expect(packet.details['tlv.1.Elapsed Time (0x0008)'], '42');
    expect(packet.details['tlv.2.DNS Servers (0x0017)'], '::1');
    expect(packet.details['tlv.3.Rapid Commit (0x000e)'], 'Enabled');
    expect(packet.details['tlv.4.Option 99 (0x0063)'], 'aa bb');

    final incomplete = decodeFrame(
      ipv6UdpFrame(546, 547, [1, 0, 0, 1, 0, 7, 0, 2, 5]),
    );
    expect(incomplete.details['options'], contains('value truncated'));
    expect(incomplete.details.keys.where((k) => k.startsWith('tlv.')), isEmpty);

    final malformedElapsed = decodeFrame(
      ipv6UdpFrame(546, 547, [1, 0, 0, 1, 0, 8, 0, 1, 42]),
    );
    expect(
      malformedElapsed.details['tlv.0.Elapsed Time (0x0008)'],
      contains('malformed length'),
    );
  });

  test('decodes VLAN IPv4 UDP within declared bounds and marks truncation', () {
    final frame = <int>[
      ...List<int>.filled(12, 0),
      0x81,
      0x00,
      0,
      1,
      0x08,
      0x00,
      0x45,
      0,
      0,
      28,
      0,
      0,
      0x40,
      0,
      64,
      17,
      0,
      0,
      10,
      0,
      0,
      1,
      10,
      0,
      0,
      2,
      0x04,
      0xd2,
      0,
      53,
      0,
      8,
      0,
      0,
    ];
    final rec = CaptureRecord(
      sequence: 1,
      timestampUs: 2,
      originalLength: frame.length + 10,
      direction: 0,
      truncated: false,
      bytes: Uint8List.fromList(frame),
    );
    final decoded = decodeCapturePacket(rec);
    expect(decoded.protocol, 'UDP');
    expect(decoded.sourcePort, 1234);
    expect(decoded.destinationPort, 53);
    expect(decoded.sourceAddress, '10.0.0.1');
    expect(decoded.sourceMac, '00:00:00:00:00:00');
    expect(decoded.destinationMac, '00:00:00:00:00:00');
    expect(decoded.ipProtocol, 17);
    expect(rec.originalLength, frame.length + 10);
  });

  test('decodes bounded mDNS query fields', () {
    final dns = <int>[
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      8,
      95,
      115,
      101,
      114,
      118,
      105,
      99,
      101,
      4,
      95,
      116,
      99,
      112,
      5,
      108,
      111,
      99,
      97,
      108,
      0,
      0,
      12,
      0,
      1,
    ];
    final frame = ipv4UdpFrame(5353, 5353, dns);
    final decoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: frame.length,
        direction: 0,
        truncated: false,
        bytes: frame,
      ),
    );
    expect(decoded.protocol, 'mDNS');
    expect(decoded.networkLayer, 'IPv4');
    expect(decoded.summary, contains('Query'));
    expect(decoded.details['question1'], contains('_service._tcp.local PTR'));
    expect(decoded.networkLayer, 'IPv4');
  });

  test('decodes bounded SSDP start line and headers over IPv4 and IPv6', () {
    final payload =
        'M-SEARCH * HTTP/1.1\r\nMAN: "ssdp:discover"\r\nST: ssdp:all\r\n\r\n';
    for (final frame in [
      ipv4UdpFrame(49152, 1900, payload.codeUnits),
      ipv6UdpFrame(49152, 1900, payload.codeUnits),
    ]) {
      final packet = decodeCapturePacket(
        CaptureRecord(
          sequence: 1,
          timestampUs: 0,
          originalLength: frame.length,
          direction: 0,
          truncated: false,
          bytes: frame,
        ),
      );
      expect(packet.protocol, 'SSDP');
      expect(packet.details['startLine'], 'M-SEARCH * HTTP/1.1');
      expect(packet.details['man'], '"ssdp:discover"');
      expect(packet.details['st'], 'ssdp:all');
      expect(packet.sourcePort, 49152);
    }
    final partial = ipv4UdpFrame(
      1900,
      49152,
      'NOTIFY * HTTP/1.1\r\nNT: urn:device'.codeUnits,
    );
    final packet = decodeCapturePacket(
      CaptureRecord(
        sequence: 2,
        timestampUs: 0,
        originalLength: partial.length,
        direction: 0,
        truncated: false,
        bytes: partial,
      ),
    );
    expect(packet.protocol, 'SSDP');
    expect(packet.summary, contains('incomplete'));
    expect(packet.details, isNot(contains('nt')));
  });

  test('decodes IGMPv3 query and rejects fragmented or truncated messages', () {
    final payload = [0x11, 100, 0, 0, 239, 1, 2, 3, 0, 0, 0, 0];
    final ip = [
      0x45,
      0,
      0,
      32,
      0,
      1,
      0,
      0,
      1,
      2,
      0,
      0,
      192,
      0,
      2,
      1,
      224,
      0,
      0,
      1,
      ...payload,
    ];
    final frame = Uint8List.fromList([...List<int>.filled(12, 0), 8, 0, ...ip]);
    final packet = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: frame.length,
        direction: 0,
        truncated: false,
        bytes: frame,
      ),
    );
    expect(packet.protocol, 'IGMP');
    expect(packet.summary, contains('v3'));
    expect(packet.details['groupAddress'], '239.1.2.3');
    expect(packet.details['maxResponseCode'], '100');

    final truncated = Uint8List.fromList(frame.sublist(0, frame.length - 1));
    final bad = decodeCapturePacket(
      CaptureRecord(
        sequence: 2,
        timestampUs: 0,
        originalLength: frame.length,
        direction: 0,
        truncated: true,
        bytes: truncated,
      ),
    );
    expect(bad.protocol, 'IGMP');
    expect(bad.summary, contains('Incomplete'));

    final fragmented = Uint8List.fromList(frame)..[20] = 0x20;
    final frag = decodeCapturePacket(
      CaptureRecord(
        sequence: 3,
        timestampUs: 0,
        originalLength: frame.length,
        direction: 0,
        truncated: false,
        bytes: fragmented,
      ),
    );
    expect(frag.summary, 'IPv4 fragment');
  });

  test(
    'MTU 23 four-byte fragments assemble; incomplete Ethernet stays visible',
    () {
      final parser = CaptureReassembler()..reset(sessionId: 1);
      final body = record(4, const [1, 2, 3]);
      var output = <CaptureRecord>[];
      for (var p = 0; p < body.length; p += 4) {
        final end = (p + 4).clamp(0, body.length);
        output = parser.add(
          fragment(
            1,
            9,
            p,
            body.length,
            body.sublist(p, end),
            first: p == 0,
            last: end == body.length,
          ),
        );
      }
      expect(output.single.capturedLength, 3);
      final decoded = decodeCapturePacket(output.single);
      expect(decoded.protocol, 'Ethernet');
      expect(decoded.summary, 'Incomplete Ethernet header');
    },
  );

  test(
    'decodes IPv6 UDP with network byte order and respects declared payload',
    () {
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
        ...List<int>.filled(15, 0),
        1,
        ...List<int>.filled(15, 0),
        2,
        0x1f,
        0x90,
        0,
        53,
        0,
        8,
        0,
        0,
      ];
      CaptureRecord packet() => CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: frame.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(frame),
      );
      var decoded = decodeCapturePacket(packet());
      expect(decoded.protocol, 'UDP');
      expect(decoded.networkLayer, 'IPv6');
      expect(decoded.sourcePort, 8080);
      expect(decoded.destinationAddress, '::2');
      frame[18] = 0;
      frame[19] = 0;
      decoded = decodeCapturePacket(packet());
      expect(decoded.summary, 'Incomplete UDP header');
    },
  );

  test('malformed batch does not advance batch or record continuity', () {
    final parser = CaptureReassembler()..reset(sessionId: 5);
    final first = record(10, const [0]);
    parser.add(
      fragment(5, 10, 0, first.length, first, first: true, last: true),
    );
    final bad = List<int>.filled(19, 0)..[14] = 1;
    parser.add(fragment(5, 12, 0, bad.length, bad, first: true, last: true));
    expect(parser.malformedBatches, 1);
    expect(parser.recordGaps, 0);
    final next = record(11, const [0]);
    parser.add(fragment(5, 11, 0, next.length, next, first: true, last: true));
    expect(parser.recordGaps, 0);
    expect(parser.batchGaps, 0);
  });

  test('decodes strict ARP fields and TCP header details', () {
    final arp = <int>[
      ...List<int>.filled(12, 0),
      0x08,
      0x06,
      0,
      1,
      8,
      0,
      6,
      4,
      0,
      1,
      ...List<int>.filled(6, 0),
      192,
      0,
      2,
      1,
      ...List<int>.filled(6, 0),
      192,
      0,
      2,
      2,
    ];
    final arpDecoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: arp.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(arp),
      ),
    );
    expect(arpDecoded.protocol, 'ARP');
    expect(arpDecoded.networkLayer, 'Ethernet');
    expect(arpDecoded.sourceAddress, '192.0.2.1');
    expect(arpDecoded.destinationAddress, '192.0.2.2');
    final tcp = <int>[
      ...List<int>.filled(12, 0),
      0x08,
      0x00,
      0x45,
      0,
      0,
      40,
      0,
      0,
      0,
      0,
      64,
      6,
      0,
      0,
      192,
      0,
      2,
      1,
      192,
      0,
      2,
      2,
      0x04,
      0xd2,
      0,
      80,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      2,
      0x50,
      0x12,
      0x10,
      0,
      0,
      0,
      0,
      0,
    ];
    final decoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 2,
        timestampUs: 0,
        originalLength: tcp.length,
        direction: 1,
        truncated: false,
        bytes: Uint8List.fromList(tcp),
      ),
    );
    expect(decoded.protocol, 'TCP');
    expect(decoded.sourcePort, 1234);
    expect(decoded.destinationPort, 80);
    expect(decoded.details['sequence'], '1');
    expect(decoded.details['acknowledgment'], '2');
    expect(decoded.details['window'], '4096');
    expect(decoded.details['ttl'], '64');
    expect(decoded.sourceMac, '00:00:00:00:00:00');
    expect(decoded.destinationMac, '00:00:00:00:00:00');
    expect(decoded.ipProtocol, 6);
    expect(decoded.details['flags'], 'ACK, SYN (0x012)');
  });

  test('labels unknown IP protocols with hex and bounds DHCP details', () {
    expect(captureIpProtocolLabel(47), 'GRE (0x2f)');
    expect(captureIpProtocolLabel(222), 'Unknown (0xde)');
    final truncated = ipv4UdpFrame(68, 67, List<int>.filled(214, 0));
    final decoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: 300,
        direction: 0,
        truncated: true,
        bytes: truncated,
      ),
    );
    expect(decoded.protocol, 'DHCPv4');
    expect(decoded.summary, contains('DHCPv4'));
    expect(decoded.details['options'], contains('Not captured'));
    expect(decoded.details['messageType'], contains('Not captured'));
  });

  test('decodes DHCPv6 status option and marks truncated option values', () {
    final good = ipv6UdpFrame(547, 546, [
      7,
      0x12,
      0x34,
      0x56,
      0,
      13,
      0,
      2,
      0,
      0,
    ]);
    final decoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: good.length,
        direction: 0,
        truncated: false,
        bytes: good,
      ),
    );
    expect(decoded.protocol, 'DHCPv6');
    expect(decoded.summary, contains('Reply'));
    expect(decoded.details['statusCode'], 'Success (0x0000)');
    expect(decoded.details['options'], 'Status Code (0x000d)');

    final short = ipv6UdpFrame(547, 546, [7, 0, 0, 1, 0, 13, 0, 4, 0]);
    final partial = decodeCapturePacket(
      CaptureRecord(
        sequence: 2,
        timestampUs: 0,
        originalLength: short.length,
        direction: 0,
        truncated: true,
        bytes: short,
      ),
    );
    expect(partial.details['options'], contains('value truncated'));
  });

  test('DHCPv4 and DHCPv6 relay prefixes never read past captured bytes', () {
    final v4 = ipv4UdpFrame(67, 68, [
      2,
      1,
      6,
      0,
      0,
      0,
      0,
      1,
      ...List<int>.filled(228, 0),
      0x63,
      0x82,
      0x53,
      0x63,
      53,
      1,
      2,
      255,
    ]);
    final v6 = ipv6UdpFrame(547, 547, [
      12,
      1,
      ...List<int>.filled(32, 0),
      0,
      13,
      0,
      2,
      0,
      0,
    ]);
    for (final frame in [v4, v6]) {
      for (var length = 0; length <= frame.length; length++) {
        expect(
          () => decodeCapturePacket(
            CaptureRecord(
              sequence: length,
              timestampUs: 0,
              originalLength: frame.length,
              direction: 0,
              truncated: false,
              bytes: Uint8List.sublistView(frame, 0, length),
            ),
          ),
          returnsNormally,
        );
      }
    }
  });

  test(
    'decodes common network control protocols and preserves stacked VLANs',
    () {
      CaptureDecodedPacket decode(List<int> bytes) => decodeCapturePacket(
        CaptureRecord(
          sequence: 1,
          timestampUs: 0,
          originalLength: bytes.length,
          direction: 0,
          truncated: false,
          bytes: Uint8List.fromList(bytes),
        ),
      );
      List<int> tlv(int type, List<int> value) => [
        ((type << 9) | value.length) >> 8,
        (type << 9) & 255 | value.length,
        ...value,
      ];
      List<int> ethernetLength(List<int> payload) => [
        ...List<int>.filled(12, 0),
        payload.length >> 8,
        payload.length & 255,
        ...payload,
      ];

      final lldp = decode([
        ...List<int>.filled(12, 0),
        0x88,
        0xcc,
        ...tlv(1, [4, 0, 1, 2, 3, 4, 5]),
        ...tlv(2, [5, 101, 116, 104, 48]),
        ...tlv(3, [0, 120]),
        ...tlv(5, [115, 119, 49]),
        ...tlv(0, []),
      ]);
      expect(lldp.protocol, 'LLDP');
      expect(lldp.networkLayer, 'Ethernet');
      expect(lldp.details['chassisId'], contains('00:01:02:03:04:05'));
      expect(lldp.details['portId'], contains('eth0'));
      expect(lldp.details['ttl'], '120 seconds');
      expect(lldp.details['systemName'], 'sw1');

      final ipv6Chassis = decode([
        ...List<int>.filled(12, 0),
        0x88,
        0xcc,
        ...tlv(1, [5, 2, 0x20, 1, 0x0d, 0xb8, ...List<int>.filled(11, 0), 1]),
        ...tlv(0, []),
      ]);
      expect(ipv6Chassis.details['chassisId'], contains('2001:db8::1'));

      final cdpPayload = [
        0xaa,
        0xaa,
        3,
        0,
        0,
        0x0c,
        0x20,
        0,
        2,
        180,
        0,
        0,
        0,
        1,
        0,
        8,
        100,
        101,
        118,
        49,
        0,
        3,
        0,
        8,
        101,
        116,
        104,
        48,
        0,
        6,
        0,
        9,
        73,
        79,
        83,
        45,
        88,
      ];
      final cdp = decode(ethernetLength(cdpPayload));
      expect(cdp.protocol, 'CDP');
      expect(cdp.details['version'], contains('0x02'));
      expect(cdp.details['deviceId'], 'dev1');
      expect(cdp.details['portId'], 'eth0');
      expect(cdp.details['platform'], 'IOS-X');

      final isisPdu = [
        0x83,
        27,
        1,
        0,
        15,
        1,
        0,
        0,
        1,
        1,
        2,
        3,
        4,
        5,
        6,
        0,
        30,
        0,
        27,
        0,
        ...List<int>.filled(7, 0),
      ];
      final isis = decode(ethernetLength([0xfe, 0xfe, 3, ...isisPdu]));
      expect(isis.protocol, 'IS-IS');
      expect(isis.networkLayer, 'ISO');
      expect(isis.details['systemId'], '01:02:03:04:05:06');
      expect(isis.details['pduType'], contains('0x0f'));

      final stpBpdu = List<int>.filled(35, 0)
        ..[2] = 2
        ..[3] = 2
        ..[4] = 0x29
        ..[5] = 0x80
        ..[16] = 1
        ..[17] = 0x80
        ..[25] = 0x80;
      final rstp = decode(ethernetLength([0x42, 0x42, 3, ...stpBpdu, 0]));
      expect(rstp.protocol, 'RSTP');
      expect(rstp.details['version'], contains('0x02'));
      expect(rstp.details['bpduType'], contains('0x02'));
      expect(rstp.details['flags'], contains('Port Role Root'));
      expect(rstp.details['rootPathCost'], '1');

      final ospf = decode([
        ...List<int>.filled(12, 0),
        0x08,
        0,
        0x45,
        0,
        0,
        44,
        0,
        0,
        0,
        0,
        64,
        89,
        0,
        0,
        192,
        0,
        2,
        1,
        192,
        0,
        2,
        2,
        2,
        1,
        0,
        24,
        1,
        2,
        3,
        4,
        0,
        0,
        0,
        1,
        ...List<int>.filled(12, 0),
      ]);
      expect(ospf.protocol, 'OSPF');
      expect(ospf.ipProtocol, 89);
      expect(ospf.sourceAddress, '192.0.2.1');
      expect(ospf.details['version'], contains('OSPFv2'));
      expect(ospf.details['routerId'], '1.2.3.4');

      final stacked = decode([
        ...List<int>.filled(12, 0),
        0x88,
        0xa8,
        0x00,
        0x07,
        0x81,
        0x00,
        0x00,
        0x2a,
        0x08,
        0x06,
        0,
        1,
        8,
        0,
        6,
        4,
        0,
        1,
        ...List<int>.filled(6, 0),
        192,
        0,
        2,
        1,
        ...List<int>.filled(6, 0),
        192,
        0,
        2,
        2,
      ]);
      expect(stacked.protocol, 'ARP');
      expect(stacked.networkLayer, 'Ethernet');
      expect(stacked.vlanIds, [7, 42]);
      expect(() => stacked.vlanIds.add(9), throwsUnsupportedError);

      final paddedCdp = decode([...ethernetLength(cdpPayload), 0, 1, 0, 4]);
      expect(paddedCdp.protocol, 'CDP');
      expect(paddedCdp.details['deviceId'], 'dev1');

      final stp = decode(
        ethernetLength([0x42, 0x42, 3, ...List<int>.filled(35, 0)]),
      );
      expect(stp.protocol, 'STP');
      final tcn = decode(ethernetLength([0x42, 0x42, 3, 0, 0, 0, 0x80]));
      expect(tcn.protocol, 'STP');
      expect(tcn.summary, contains('Topology Change'));

      final mstBpdu = List<int>.filled(102, 0)
        ..[2] = 3
        ..[3] = 2
        ..[4] = 0x42
        ..[35] = 0
        ..[36] = 0
        ..[37] = 64;
      final mstp = decode(ethernetLength([0x42, 0x42, 3, ...mstBpdu]));
      expect(mstp.protocol, 'MSTP');
      expect(mstp.details['version3Length'], '64');

      final ospf3 = decode([
        ...List<int>.filled(12, 0),
        0x86,
        0xdd,
        0x60,
        0,
        0,
        0,
        0,
        16,
        89,
        64,
        ...List<int>.filled(32, 0),
        3,
        1,
        0,
        16,
        1,
        2,
        3,
        4,
        0,
        0,
        0,
        1,
        0,
        0,
        7,
        0,
      ]);
      expect(ospf3.protocol, 'OSPF');
      expect(ospf3.ipProtocol, 89);
      expect(ospf3.details['version'], contains('OSPFv3'));
      expect(ospf3.details['instanceId'], '7');

      final partialTci = decode([
        ...List<int>.filled(12, 0),
        0x81,
        0,
        0x0a,
        0x07,
      ]);
      expect(partialTci.protocol, 'VLAN');
      expect(partialTci.vlanIds, [0x0a07]);
    },
  );

  test('network protocol prefixes and malformed TLVs remain bounded', () {
    final full = <List<int>>[
      [
        ...List<int>.filled(12, 0),
        0x88,
        0xcc,
        0x02,
        0x07,
        4,
        0,
        1,
        2,
        3,
        4,
        5,
        0x04,
        0x05,
        5,
        101,
        116,
        104,
        48,
        0x06,
        0x02,
        0,
        60,
        0x0a,
        0x03,
        115,
        119,
        49,
        0,
        0,
      ],
      [
        ...List<int>.filled(12, 0),
        0,
        15,
        0xaa,
        0xaa,
        3,
        0,
        0,
        0x0c,
        0x20,
        0,
        2,
        60,
        0,
        0,
        0,
        1,
        0,
        9,
        100,
      ],
      [
        ...List<int>.filled(12, 0),
        0,
        11,
        0xfe,
        0xfe,
        3,
        0x83,
        8,
        1,
        0,
        15,
        1,
        0,
        0,
      ],
      [...List<int>.filled(12, 0), 0, 7, 0x42, 0x42, 3, 0, 0, 0x80],
    ];
    for (final frame in full) {
      for (var n = 0; n <= frame.length; n++) {
        expect(
          () => decodeCapturePacket(
            CaptureRecord(
              sequence: n,
              timestampUs: 0,
              originalLength: frame.length,
              direction: 0,
              truncated: false,
              bytes: Uint8List.fromList(frame.sublist(0, n)),
            ),
          ),
          returnsNormally,
        );
      }
    }
    final malformedLldp = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: 18,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList([
          ...List<int>.filled(12, 0),
          0x88,
          0xcc,
          0x02,
          0x07,
          4,
          0,
          1,
        ]),
      ),
    );
    expect(malformedLldp.protocol, 'LLDP');
    expect(malformedLldp.summary, contains('incomplete'));

    final malformedNetworkId = decodeCapturePacket(
      CaptureRecord(
        sequence: 2,
        timestampUs: 0,
        originalLength: 23,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList([
          ...List<int>.filled(12, 0),
          0x88,
          0xcc,
          0x0a,
          0x05,
          5,
          1,
          192,
          0,
          2,
        ]),
      ),
    );
    expect(malformedNetworkId.protocol, 'LLDP');
    expect(malformedNetworkId.summary, contains('incomplete'));
  });

  test('LLDP shows decoded, duplicate, and unknown TLV values', () {
    final packet = decodeFrame(
      Uint8List.fromList([
        ...List<int>.filled(12, 0),
        0x88,
        0xcc,
        0x0a,
        3,
        111,
        110,
        101,
        0x0a,
        3,
        116,
        119,
        111,
        0x12,
        2,
        0xaa,
        0xbb,
        0,
        0,
      ]),
    );
    expect(packet.protocol, 'LLDP');
    expect(packet.details['tlv.0.System Name (0x05)'], 'one');
    expect(packet.details['tlv.1.System Name (0x05)'], 'two');
    expect(packet.details['tlv.2.Unknown (0x09)'], 'Raw aa bb');
  });

  test('LLDP decodes VLAN, aggregation, and MED PoE organization TLVs', () {
    List<int> tlv(List<int> value) => [
      0xfe | (value.length >> 8),
      value.length & 255,
      ...value,
    ];
    const dot1 = [0, 0x80, 0xc2];
    const dot3 = [0, 0x12, 0x0f];
    const med = [0, 0x12, 0xbb];
    final packet = decodeFrame(
      Uint8List.fromList([
        ...List<int>.filled(12, 0),
        0x88,
        0xcc,
        ...tlv([...dot1, 1, 0, 100]),
        ...tlv([...dot1, 3, 0, 100, 4, 84, 101, 115, 116]),
        ...tlv([...dot1, 6, 0, 200]),
        ...tlv([...dot1, 7, 3, 0, 0, 0, 42]),
        ...tlv([...dot3, 3, 1, 0, 0, 0, 9]),
        ...tlv([...med, 4, 0x71, 0, 129]),
        0,
        0,
      ]),
    );

    expect(packet.details['tlv.0.Port VLAN ID (native/PVID) (0x7f)'], '100');
    expect(packet.details['tlv.1.VLAN Name (0x7f)'], 'VID 100: Test');
    expect(packet.details['tlv.2.Management VID (0x7f)'], '200');
    expect(
      packet.details['tlv.3.Link Aggregation (0x7f)'],
      'Capable: yes, active: yes, aggregated port ID: 42',
    );
    expect(
      packet.details['tlv.4.Link Aggregation (0x7f)'],
      'Capable: yes, active: no, aggregated port ID: 9',
    );
    expect(
      packet.details['tlv.5.LLDP-MED Power via MDI (0x7f)'],
      'PD, source: PSE and local, priority: critical, power: 12.9 W',
    );
  });

  test('LLDP keeps malformed organization TLVs bounded and visible', () {
    final packet = decodeFrame(
      Uint8List.fromList([
        ...List<int>.filled(12, 0),
        0x88,
        0xcc,
        0xfe,
        8,
        0,
        0x80,
        0xc2,
        3,
        0,
        100,
        4,
        65,
        0xfe,
        6,
        0,
        0x12,
        0xbb,
        4,
        0x71,
        0,
        0,
        0,
      ]),
    );
    expect(
      packet.details['tlv.0.VLAN Name (0x7f)'],
      startsWith('Malformed: raw'),
    );
    expect(
      packet.details['tlv.1.LLDP-MED Power via MDI (0x7f)'],
      startsWith('Malformed: raw'),
    );
  });

  test('CDP shows decoded and unknown TLV values', () {
    final packet = decodeFrame(
      Uint8List.fromList([
        ...List<int>.filled(12, 0),
        0,
        35,
        0xaa,
        0xaa,
        3,
        0,
        0,
        0x0c,
        0x20,
        0,
        2,
        60,
        0,
        0,
        0,
        1,
        0,
        7,
        102,
        111,
        111,
        0,
        9,
        0,
        6,
        0,
        100,
        0,
        99,
        0,
        5,
        0xab,
        0,
        10,
        0,
        5,
        1,
      ]),
    );
    expect(packet.protocol, 'CDP');
    expect(packet.details['tlv.0.Device ID (0x0001)'], 'foo');
    expect(packet.details['tlv.1.Native VLAN (0x0009)'], '100');
    expect(packet.details['tlv.2.Unknown (0x0063)'], 'Raw ab');
    expect(packet.details['tlv.3.Duplex (0x000a)'], 'Full duplex');
  });

  test('noninitial IPv4 fragments do not expose transport ports', () {
    final frame = <int>[
      ...List<int>.filled(12, 0),
      0x08,
      0x00,
      0x45,
      0,
      0,
      28,
      0,
      0,
      0,
      1,
      64,
      6,
      0,
      0,
      10,
      0,
      0,
      1,
      10,
      0,
      0,
      2,
      0x04,
      0xd2,
      0,
      80,
      0,
      8,
      0,
      0,
    ];
    final decoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: frame.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(frame),
      ),
    );
    expect(decoded.protocol, 'IPv4');
    expect(decoded.sourcePort, isNull);
  });

  test('exposes IPv6 terminal protocol, unknown protocol, and partial Ethernet MACs', () {
    final ipv6 = <int>[
      ...List<int>.filled(12, 0),
      0x86,
      0xdd,
      0x60,
      0,
      0,
      0,
      0,
      16,
      60,
      64,
      ...List<int>.filled(32, 0),
      17,
      0,
      ...List<int>.filled(6, 0),
      0x12,
      0x34,
      0,
      53,
      0,
      8,
      0,
      0,
    ];
    final decoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 1,
        timestampUs: 0,
        originalLength: ipv6.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(ipv6),
      ),
    );
    expect(decoded.protocol, 'UDP');
    expect(decoded.ipProtocol, 17);
    expect(decoded.sourcePort, 0x1234);
    expect(decoded.sourceMac, '00:00:00:00:00:00');

    final unknown = <int>[
      ...List<int>.filled(12, 0),
      0x08,
      0x00,
      0x45,
      0,
      0,
      20,
      0,
      0,
      0,
      0,
      64,
      47,
      0,
      0,
      192,
      0,
      2,
      1,
      192,
      0,
      2,
      2,
    ];
    final unknownDecoded = decodeCapturePacket(
      CaptureRecord(
        sequence: 2,
        timestampUs: 0,
        originalLength: unknown.length,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(unknown),
      ),
    );
    expect(unknownDecoded.protocol, 'IP');
    expect(unknownDecoded.ipProtocol, 47);

    final short = decodeCapturePacket(
      CaptureRecord(
        sequence: 3,
        timestampUs: 0,
        originalLength: 14,
        direction: 0,
        truncated: false,
        bytes: Uint8List.fromList(List<int>.filled(8, 0)),
      ),
    );
    expect(short.destinationMac, '00:00:00:00:00:00');
    expect(short.sourceMac, isNull);
    expect(short.ipProtocol, isNull);
  });

  test(
    'bounds assemblies, expires partial batches, and suppresses duplicates',
    () {
      final parser = CaptureReassembler()..reset(sessionId: 9);
      for (var i = 0; i < 8; i++) {
        parser.add(fragment(9, i, 0, 2, [i], first: true));
      }
      parser.add(fragment(9, 8, 0, 2, [8], first: true));
      expect(parser.assemblyCount, 8);
      expect(parser.discardedBatches, 1);
      final expired = CaptureReassembler(timeout: Duration.zero)
        ..reset(sessionId: 9);
      expired.add(fragment(9, 1, 0, 2, [1], first: true));
      expired.expire();
      expect(expired.assemblyCount, 0);
      expect(expired.discardedBatches, 1);
      final body = record(20, const [1]);
      final full = fragment(
        9,
        10,
        0,
        body.length,
        body,
        first: true,
        last: true,
      );
      expect(parser.add(full).single.sequence, 20);
      expect(parser.add(full), isEmpty);
    },
  );

  test('rejects unknown fragment flags and conflicting overlaps', () {
    final parser = CaptureReassembler()..reset(sessionId: 4);
    final unknown = fragment(4, 1, 0, 1, [0], first: true, last: true)..[1] = 7;
    expect(parser.add(unknown), isEmpty);
    expect(parser.discardedBatches, 1);
    parser.add(fragment(4, 2, 0, 2, [1], first: true));
    parser.add(fragment(4, 2, 0, 2, [2], first: true));
    expect(parser.discardedBatches, 2);
    final full = record(1, const [1, 2]);
    expect(
      parser.add(fragment(4, 2, 0, full.length, full, first: true, last: true)),
      isEmpty,
    );
  });

  test('every truncated IPv4 TCP and IPv6 extension prefix decodes safely', () {
    final ipv4 = <int>[
      ...List<int>.filled(12, 0),
      0x08,
      0x00,
      0x45,
      0,
      0,
      40,
      0,
      0,
      0,
      0,
      64,
      6,
      0,
      0,
      192,
      0,
      2,
      1,
      192,
      0,
      2,
      2,
      0,
      80,
      0,
      443,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      0x50,
      0x02,
      0x20,
      0,
      0,
      0,
      0,
      0,
    ];
    final ipv6 = <int>[
      ...List<int>.filled(12, 0),
      0x86,
      0xdd,
      0x60,
      0,
      0,
      0,
      0,
      16,
      60,
      64,
      ...List<int>.filled(30, 0),
      0,
      0,
      17,
      0,
      ...List<int>.filled(6, 0),
      0,
      53,
      0,
      53,
      0,
      8,
      0,
      0,
    ];
    for (final frame in [ipv4, ipv6]) {
      for (var n = 0; n <= frame.length; n++) {
        expect(
          () => decodeCapturePacket(
            CaptureRecord(
              sequence: n,
              timestampUs: 0,
              originalLength: frame.length,
              direction: 0,
              truncated: false,
              bytes: Uint8List.fromList(frame.sublist(0, n)),
            ),
          ),
          returnsNormally,
        );
      }
    }
  });
}
