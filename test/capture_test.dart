import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/capture.dart';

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

void main() {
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
      expect(decoded.sourcePort, 8080);
      expect(decoded.destinationAddress, '0:0:0:0:0:0:0:2');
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
