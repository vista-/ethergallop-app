import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/features/sharing/pcap_export.dart';
import 'package:ethergallop/domain/capture.dart';

CaptureRecord record(int timestamp, List<int> bytes, int originalLength) =>
    CaptureRecord(
      sequence: 0,
      timestampUs: timestamp,
      originalLength: originalLength,
      direction: 0,
      truncated: bytes.length < originalLength,
      bytes: Uint8List.fromList(bytes),
    );

void main() {
  test('writes classic little-endian Ethernet PCAP and packet records', () {
    final pcap = buildPcap([
      record(9000001, [1, 2, 3], 60),
      record(10000000, [4, 5], 2),
      record(9500000, [6], 1),
    ]);
    final data = ByteData.sublistView(pcap);

    expect(pcap.length, 24 + 19 + 18 + 17);
    expect(data.getUint32(0, Endian.little), 0xa1b2c3d4);
    expect(data.getUint16(4, Endian.little), 2);
    expect(data.getUint16(6, Endian.little), 4);
    expect(data.getUint32(16, Endian.little), 384);
    expect(data.getUint32(20, Endian.little), 1);

    var offset = 24;
    expect(data.getUint32(offset, Endian.little), 0);
    expect(data.getUint32(offset + 4, Endian.little), 0);
    expect(data.getUint32(offset + 8, Endian.little), 3);
    expect(data.getUint32(offset + 12, Endian.little), 60);
    expect(pcap.sublist(offset + 16, offset + 19), [1, 2, 3]);

    offset += 19;
    expect(data.getUint32(offset, Endian.little), 0);
    expect(data.getUint32(offset + 4, Endian.little), 999999);
    expect(pcap.sublist(offset + 16, offset + 18), [4, 5]);

    offset += 18;
    expect(data.getUint32(offset, Endian.little), 0);
    expect(data.getUint32(offset + 4, Endian.little), 499999);
    expect(pcap[offset + 16], 6);
  });

  test('empty capture has a valid global header', () {
    final pcap = buildPcap(const []);
    expect(pcap.length, 24);
    expect(ByteData.sublistView(pcap).getUint32(20, Endian.little), 1);
  });

  test('accepts legacy and maximum capture sizes, rejects larger frames', () {
    for (final length in [256, 384]) {
      final pcap = buildPcap([record(0, List.filled(length, 0), length)]);
      final data = ByteData.sublistView(pcap);
      expect(data.getUint32(16, Endian.little), 384);
      expect(data.getUint32(32, Endian.little), length);
    }
    expect(
      () => buildPcap([record(0, List.filled(385, 0), 385)]),
      throwsArgumentError,
    );
  });

  test('rejects out-of-range timestamps and invalid lengths', () {
    expect(
      () => buildPcap([
        record(0, [], 0),
        record(0xffffffff * 1000000 + 1000000, [], 0),
      ]),
      throwsArgumentError,
    );
    expect(
      () => buildPcap([
        record(0, [1], 0),
      ]),
      throwsArgumentError,
    );
  });
}
