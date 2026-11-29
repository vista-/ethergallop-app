import 'dart:typed_data';

import 'package:ethergallop/domain/capture.dart';

/// Builds a classic microsecond-resolution PCAP containing Ethernet frames.
///
/// Timestamps start at the earliest captured timestamp because device clocks lack
/// a wall-clock origin. The file uses a synthetic 1970 epoch and a 384-byte snap length.
/// Throws [ArgumentError] for negative timestamps or invalid record lengths.
Uint8List buildPcap(List<CaptureRecord> records) {
  const snapLength = 384;
  const maxUint32 = 0xffffffff;

  var firstTimestamp = 0;
  if (records.isNotEmpty) {
    firstTimestamp = records.first.timestampUs;
    for (final record in records) {
      if (record.timestampUs < 0) {
        throw ArgumentError('Capture timestamps must be non-negative');
      }
      if (record.timestampUs < firstTimestamp) {
        firstTimestamp = record.timestampUs;
      }
      if (record.bytes.length > snapLength ||
          record.originalLength < record.bytes.length ||
          record.originalLength > maxUint32) {
        throw ArgumentError('Invalid capture record length');
      }
    }
  }

  final size = 24 + records.fold<int>(0, (sum, r) => sum + 16 + r.bytes.length);
  final output = Uint8List(size);
  final data = ByteData.sublistView(output);
  data.setUint32(0, 0xa1b2c3d4, Endian.little);
  data.setUint16(4, 2, Endian.little);
  data.setUint16(6, 4, Endian.little);
  data.setUint32(16, snapLength, Endian.little);
  data.setUint32(20, 1, Endian.little); // LINKTYPE_ETHERNET

  var offset = 24;
  for (final record in records) {
    final relativeUs = record.timestampUs - firstTimestamp;
    final seconds = relativeUs ~/ 1000000;
    if (seconds > maxUint32) {
      throw ArgumentError('Capture timestamp exceeds PCAP range');
    }
    // Device timestamps lack wall-clock origin; timestamps use a synthetic 1970 epoch.
    data.setUint32(offset, seconds, Endian.little);
    data.setUint32(offset + 4, relativeUs % 1000000, Endian.little);
    data.setUint32(offset + 8, record.bytes.length, Endian.little);
    data.setUint32(offset + 12, record.originalLength, Endian.little);
    output.setRange(
      offset + 16,
      offset + 16 + record.bytes.length,
      record.bytes,
    );
    offset += 16 + record.bytes.length;
  }
  return output;
}
