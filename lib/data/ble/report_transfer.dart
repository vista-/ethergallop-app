import 'dart:typed_data';

import 'generated/report.pb.dart';

/// Compare only within one connection and one section.
bool newer(int next, int previous) {
  final delta = (next - previous) & 0xffffffff;
  return delta > 0 && delta < 0x80000000;
}

List<int> refreshRequest(int id) {
  RangeError.checkValueInInterval(id, 0, 8, 'section');
  return [3, id];
}

class ReportTransfer {
  ReportTransfer(this.maxValueLength);
  final int maxValueLength;
  final _pending = <int, _Assembly>{};
  final _latest = <int, int>{};

  bool hasPending(int id) => _pending.containsKey(id);

  void discard(int id) => _pending.remove(id);

  ({int id, int revision, Section value})? add(List<int> bytes) {
    if (bytes.length <= 10 ||
        bytes.length > maxValueLength ||
        bytes.length > 512 ||
        bytes.first != 3 ||
        bytes[1] < 1 ||
        bytes[1] > 8) {
      throw const FormatException('Invalid Report v3 header');
    }
    final id = bytes[1];
    final h = ByteData.sublistView(Uint8List.fromList(bytes));
    final rev = h.getUint32(2, Endian.little);
    if (rev == 0) throw const FormatException('Zero report revision');
    final offset = h.getUint16(6, Endian.little);
    final size = h.getUint16(8, Endian.little);
    final last = _latest[id];
    if (last != null && rev != last) {
      if (((rev - last) & 0xffffffff) == 0x80000000) {
        throw const FormatException('Ambiguous report revision');
      }
      if (!newer(rev, last)) return null;
    }
    if (size < 1 || size > 8192 || offset + bytes.length - 10 > size) {
      throw const FormatException('Invalid section bounds');
    }
    if (last != rev) {
      discard(id);
      _latest[id] = rev;
    }
    final assembly = _pending.putIfAbsent(id, () => _Assembly(size));
    try {
      if (assembly.data.length != size) {
        throw const FormatException('Inconsistent section size');
      }
      for (var i = 10; i < bytes.length; i++) {
        final at = offset + i - 10;
        if (assembly.present[at] != 0) {
          if (assembly.data[at] != bytes[i]) {
            throw const FormatException('Conflicting report bytes');
          }
          continue;
        }
        assembly.data[at] = bytes[i];
        assembly.present[at] = 1;
        assembly.remaining--;
      }
      if (assembly.remaining != 0) return null;
      discard(id);
      final section = Section.fromBuffer(assembly.data);
      final payload = section.whichPayload();
      if (!(payload == Section_Payload.clear_9 && section.clear_9 && id >= 5) &&
          payload != Section_Payload.values[id - 1]) {
        throw const FormatException('Mismatched Report payload');
      }
      section.freeze();
      return (id: id, revision: rev, value: section);
    } on Exception {
      discard(id);
      rethrow;
    }
  }
}

class _Assembly {
  _Assembly(this.remaining)
    : data = Uint8List(remaining),
      present = Uint8List(remaining);
  final Uint8List data, present;
  int remaining;
}
