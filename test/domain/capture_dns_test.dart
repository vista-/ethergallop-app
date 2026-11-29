import 'package:ethergallop/domain/capture_dns.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('decodes compressed DNS-SD PTR, SRV, TXT, A and AAAA records', () {
    final b = <int>[0, 0, 0x84, 0, 0, 1, 0, 5, 0, 0, 0, 0];
    // _demo._tcp.local question, followed by owner-name pointers.
    b.addAll([
      5,
      95,
      100,
      101,
      109,
      111,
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
    ]);
    void rr(int type, List<int> rdata) {
      b.addAll([
        0xc0,
        0x0c,
        type >> 8,
        type & 255,
        0x80,
        1,
        0,
        0,
        0,
        120,
        rdata.length >> 8,
        rdata.length & 255,
        ...rdata,
      ]);
    }

    rr(12, [4, 76, 97, 109, 112, 0xc0, 0x0c]);
    rr(33, [0, 0, 0, 0, 0x1f, 0x90, 0xc0, 0x0c]);
    rr(16, [3, 107, 61, 118]);
    rr(1, [192, 0, 2, 8]);
    rr(28, [0x20, 1, 0x0d, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8]);
    final decoded = decodeMdns(b, 0, b.length);
    expect(decoded.summary, contains('Response'));
    expect(decoded.details['answer1'], contains('Lamp._demo._tcp.local'));
    expect(decoded.details['answer2'], contains('port 8080'));
    expect(decoded.details['answer2'], contains('target _demo._tcp.local'));
    expect(decoded.details['answer3'], contains('k=v'));
    expect(decoded.details['answer4'], contains('192.0.2.8'));
    expect(decoded.details['answer5'], contains('2001:db8::8'));
  });

  test('retains header and reports bad compression and truncated RDATA', () {
    final cycle = [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0xc0, 0x0c, 0, 12, 0, 1];
    final badPointer = decodeMdns(cycle, 0, cycle.length);
    expect(badPointer.summary, contains('incomplete'));
    expect(badPointer.details['id'], '0x0000');
    final shortRecord = [
      0,
      0,
      0x84,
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
      12,
      0,
      1,
      0,
      0,
      0,
      1,
      0,
      8,
      0xc0,
    ];
    expect(
      decodeMdns(shortRecord, 0, shortRecord.length).summary,
      contains('incomplete'),
    );
  });

  test(
    'all prefixes of compressed response remain bounded and retain fields',
    () {
      final message = <int>[
        0,
        0,
        0x84,
        0,
        0,
        1,
        0,
        1,
        0,
        0,
        0,
        0,
        1,
        97,
        0,
        0,
        12,
        0,
        1,
        0xc0,
        0x0c,
        0,
        1,
        0x80,
        1,
        0,
        0,
        0,
        1,
        0,
        4,
        192,
        0,
        2,
        9,
      ];
      for (var end = 0; end <= message.length; end++) {
        final decoded = decodeMdns(message, 0, end);
        expect(decoded.summary, isNotEmpty, reason: 'prefix $end');
      }
      final tail = [
        ...message,
        0xc0,
        0x0c,
        0,
        12,
        0x80,
        1,
        0,
        0,
        0,
        1,
        0,
        3,
        0xc0,
      ];
      tail[7] = 2;
      final partial = decodeMdns(tail, 0, tail.length);
      expect(partial.summary, contains('incomplete'));
      expect(partial.details['answer1'], contains('192.0.2.9'));
    },
  );

  test('compression offsets are relative to a nonzero DNS start', () {
    final message = <int>[
      0,
      0,
      0x84,
      0,
      0,
      1,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
      97,
      0,
      0,
      12,
      0,
      1,
      0xc0,
      0x0c,
      0,
      1,
      0x80,
      1,
      0,
      0,
      0,
      1,
      0,
      4,
      192,
      0,
      2,
      9,
    ];
    final prefixed = [8, 8, 8, ...message];
    final decoded = decodeMdns(prefixed, 3, prefixed.length);
    expect(decoded.details['answer1'], contains('a A'));
  });

  test('rejects hostile pointers, labels, names, counts, and RDLENGTHs', () {
    final malformedNames = <List<int>>[
      [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0xc0, 0xff, 0, 1, 0, 1],
      [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0x40, 0, 0, 1, 0, 1],
      [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0xc0, 0x0c, 0, 1, 0, 1],
    ];
    final longName = [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0];
    for (var i = 0; i < 4; i++) {
      longName.add(63);
      longName.addAll(List.filled(63, 97));
    }
    longName.addAll([0, 0, 1, 0, 1]);
    malformedNames.add(longName);
    final tooMany = [0, 0, 0, 0, 0, 65, 0, 0, 0, 0, 0, 0];
    for (final message in [...malformedNames, tooMany]) {
      expect(
        decodeMdns(message, 0, message.length).summary,
        contains('incomplete'),
      );
    }

    List<int> rr(int type, List<int> data) => [
      0,
      0,
      0x84,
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
      type >> 8,
      type & 255,
      0x80,
      1,
      0,
      0,
      0,
      1,
      data.length >> 8,
      data.length & 255,
      ...data,
    ];
    for (final message in [
      rr(12, [0xc0]),
      rr(33, [0, 0, 0, 0, 0, 80]),
      rr(16, [4, 97]),
    ]) {
      expect(
        decodeMdns(message, 0, message.length).summary,
        contains('incomplete'),
      );
    }
  });
}
