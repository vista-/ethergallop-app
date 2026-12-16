import 'dart:io';
import 'dart:typed_data';

/// Wire constants and parsers for the EtherGallop BLE OTA service.
abstract final class OtaProtocol {
  static const serviceId = '7B9E4D4E-1A6B-4E81-9A6D-454748000007';
  static const controlId = '7B9E4D4E-1A6B-4E81-9A6D-454748000008';
  static const dataId = '7B9E4D4E-1A6B-4E81-9A6D-454748000009';
  static const statusId = '7B9E4D4E-1A6B-4E81-9A6D-45474800000A';
  static const compressedDataId = '7B9E4D4E-1A6B-4E81-9A6D-45474800000B';

  static const start = 1;
  static const end = 2;
  static const activate = 3;
  static const abort = 4;
  static const compressedStart = 5;
  static const _rawBlockSize = 16384;
  static const _maxCompressedBlockSize = 16402;

  static Uint8List compressedStartValue({
    required int boardId,
    required int rawSize,
    required List<int> sha256,
    required int encodedSize,
  }) {
    if (boardId < 1 ||
        boardId > 255 ||
        rawSize < 1 ||
        rawSize > 2 * 1024 * 1024 ||
        sha256.length != 32 ||
        encodedSize < 1 ||
        encodedSize >
            ((rawSize + _rawBlockSize - 1) ~/ _rawBlockSize) *
                (_maxCompressedBlockSize + 2)) {
      throw ArgumentError('Invalid compressed OTA START metadata.');
    }
    final value = Uint8List(42);
    final data = ByteData.sublistView(value)
      ..setUint8(0, compressedStart)
      ..setUint8(1, boardId)
      ..setUint32(2, rawSize, Endian.little);
    value.setRange(6, 38, sha256);
    data.setUint32(38, encodedSize, Endian.little);
    return value;
  }

  static Uint8List compressBlocks(List<int> raw) {
    if (raw.isEmpty) throw ArgumentError('Firmware image is empty.');
    final output = BytesBuilder(copy: false);
    final encoder = ZLibEncoder(level: 6);
    for (var offset = 0; offset < raw.length; offset += _rawBlockSize) {
      final encoded = encoder.convert(
        raw.sublist(offset, (offset + _rawBlockSize).clamp(0, raw.length)),
      );
      if (encoded.length > _maxCompressedBlockSize) {
        throw StateError('Compressed OTA block exceeds the tester limit.');
      }
      output.add([encoded.length & 0xff, encoded.length >> 8]);
      output.add(encoded);
    }
    return output.takeBytes();
  }

  static Uint8List startValue({
    required int boardId,
    required int size,
    required List<int> sha256,
  }) {
    if (boardId < 1 ||
        boardId > 255 ||
        size < 1 ||
        size > 2 * 1024 * 1024 ||
        sha256.length != 32) {
      throw ArgumentError('Invalid OTA START metadata.');
    }
    final value = Uint8List(38);
    ByteData.sublistView(value)
      ..setUint8(0, start)
      ..setUint8(1, boardId)
      ..setUint32(2, size, Endian.little);
    value.setRange(6, 38, sha256);
    return value;
  }

  static Uint8List dataValue(int offset, List<int> payload) {
    if (offset < 0 ||
        offset > 0xffffffff ||
        payload.isEmpty ||
        payload.length > 512) {
      throw ArgumentError('Invalid OTA data chunk.');
    }
    final value = Uint8List(payload.length + 4);
    ByteData.sublistView(value).setUint32(0, offset, Endian.little);
    value.setRange(4, value.length, payload);
    return value;
  }
}

/// OTA status, parsed from either an 11-byte notification or 43-byte read.
class OtaStatus {
  const OtaStatus({
    required this.state,
    required this.error,
    required this.committedOffset,
    required this.totalSize,
    required this.sha256,
    required this.bootConfirmed,
    required this.isFull,
  });

  final int state;
  final int error;
  final int committedOffset;
  final int totalSize;
  final List<int>? sha256;
  final bool bootConfirmed;
  final bool isFull;

  bool get isKnownState => state >= 0 && state <= 6;
  bool get isKnownError => error >= 0 && error <= 8;
  bool get hasError => error != 0;

  factory OtaStatus.parse(List<int> bytes) {
    if (bytes.length != 11 && bytes.length != 43) {
      throw FormatException(
        'OTA Status must be 11 or 43 bytes, got ${bytes.length}.',
      );
    }
    final value = Uint8List.fromList(bytes);
    final data = ByteData.sublistView(value);
    return OtaStatus(
      state: value[0],
      error: value[1],
      committedOffset: data.getUint32(2, Endian.little),
      totalSize: data.getUint32(6, Endian.little),
      sha256: value.length == 43 ? value.sublist(10, 42) : null,
      bootConfirmed: value[value.length == 43 ? 42 : 10] == 1,
      isFull: value.length == 43,
    );
  }
}

/// Compressed transfer cursors: consumed stream position and flashed checkpoint.
class OtaCursor {
  const OtaCursor(this.consumed, this.checkpoint);
  final int consumed;
  final int checkpoint;

  factory OtaCursor.parse(List<int> bytes) {
    if (bytes.length != 8) {
      throw FormatException('OTA cursor must be 8 bytes, got ${bytes.length}.');
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final consumed = data.getUint32(0, Endian.little);
    final checkpoint = data.getUint32(4, Endian.little);
    if (checkpoint > consumed) {
      throw FormatException('OTA checkpoint cannot exceed consumed bytes.');
    }
    return OtaCursor(consumed, checkpoint);
  }
}
