import 'dart:typed_data';

import 'package:ethergallop/data/ble/ota_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('START and DATA encode unsigned little-endian wire values', () {
    final start = OtaProtocol.startValue(
      boardId: 2,
      size: 0x123456,
      sha256: List<int>.generate(32, (index) => index),
    );
    expect(start, hasLength(38));
    expect(start.sublist(0, 6), [1, 2, 0x56, 0x34, 0x12, 0]);
    expect(start.sublist(6), List<int>.generate(32, (index) => index));

    final data = OtaProtocol.dataValue(0x12345678, [4, 5]);
    expect(data, [0x78, 0x56, 0x34, 0x12, 4, 5]);
  });

  test(
    'status parses short notifications and full digest reads separately',
    () {
      final notification = Uint8List(11)
        ..[0] = 1
        ..[1] = 0
        ..[10] = 1;
      ByteData.sublistView(notification)
        ..setUint32(2, 256, Endian.little)
        ..setUint32(6, 1024, Endian.little);
      final short = OtaStatus.parse(notification);
      expect(short.committedOffset, 256);
      expect(short.totalSize, 1024);
      expect(short.bootConfirmed, isTrue);
      expect(short.sha256, isNull);

      final full = Uint8List(43)
        ..[0] = 3
        ..[42] = 1;
      full.setRange(10, 42, List<int>.filled(32, 0xa5));
      final complete = OtaStatus.parse(full);
      expect(complete.state, 3);
      expect(complete.sha256, List<int>.filled(32, 0xa5));
      expect(complete.bootConfirmed, isTrue);
      expect(complete.isFull, isTrue);
      expect(() => OtaStatus.parse([1, 2, 3]), throwsFormatException);
    },
  );
}
