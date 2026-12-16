import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/data/ble/ota_protocol.dart';

void main() {
  test('compressed START carries raw identity and encoded size', () {
    final value = OtaProtocol.compressedStartValue(
      boardId: 2,
      rawSize: 16385,
      sha256: List<int>.generate(32, (index) => index),
      encodedSize: 1234,
    );
    final data = ByteData.sublistView(value);
    expect(value, hasLength(42));
    expect(value[0], OtaProtocol.compressedStart);
    expect(value[1], 2);
    expect(data.getUint32(2, Endian.little), 16385);
    expect(value.sublist(6, 38), List<int>.generate(32, (index) => index));
    expect(data.getUint32(38, Endian.little), 1234);
  });

  test('compressed stream is independently zlib encoded in 16 KiB blocks', () {
    final raw = List<int>.generate(16385, (index) => index % 251);
    final fullBlock = OtaProtocol.compressBlocks(raw.sublist(0, 16384));
    final encoded = OtaProtocol.compressBlocks(raw);
    final bytes = ByteData.sublistView(encoded);
    var cursor = 0;
    final decoded = <int>[];
    for (final expectedLength in [16384, 1]) {
      final length = bytes.getUint16(cursor, Endian.little);
      expect(length, inInclusiveRange(1, 16402));
      cursor += 2;
      decoded.addAll(
        ZLibDecoder().convert(encoded.sublist(cursor, cursor + length)),
      );
      cursor += length;
      expect(decoded.length, expectedLength == 1 ? 16385 : 16384);
    }
    expect(cursor, encoded.length);
    expect(decoded, raw);
    expect(encoded.sublist(0, fullBlock.length), fullBlock);
    expect(
      fullBlock.length,
      ByteData.sublistView(fullBlock).getUint16(0, Endian.little) + 2,
    );
    expect(() => OtaProtocol.compressBlocks([]), throwsArgumentError);
  });

  test('compressed cursor requires and parses eight little endian bytes', () {
    final cursor = OtaCursor.parse([2, 0, 0, 0, 1, 0, 0, 0]);
    expect(cursor.consumed, 2);
    expect(cursor.checkpoint, 1);
    expect(() => OtaCursor.parse([1, 2]), throwsFormatException);
    expect(
      () => OtaCursor.parse([1, 0, 0, 0, 2, 0, 0, 0]),
      throwsFormatException,
    );
  });
}
