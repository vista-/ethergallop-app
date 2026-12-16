import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

List<int> hexBytes(String s) => [
  for (int i = 0; i < s.length; i += 2)
    int.parse(s.substring(i, i + 2), radix: 16),
];
final fixture = jsonDecode(
  File('test/fixtures/report-v3.json').readAsStringSync(),
) as Map<String, dynamic>;

List<int> frame(
  int id,
  int revision,
  List<int> bytes, {
  int offset = 0,
  int? size,
}) {
  final h = ByteData(10)
    ..setUint8(0, 3)
    ..setUint8(1, id)
    ..setUint32(2, revision, Endian.little)
    ..setUint16(6, offset, Endian.little)
    ..setUint16(8, size ?? bytes.length, Endian.little);
  return [...h.buffer.asUint8List(), ...bytes];
}
