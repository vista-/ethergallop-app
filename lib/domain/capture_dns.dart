// Small bounded decoder for RFC 1035 DNS messages and RFC 6762 mDNS traffic.
import 'dart:convert';

import 'package:ethergallop/domain/ipv6_format.dart';

/// Holds a DNS summary and decoded detail fields.
class DnsCaptureDecode {
  /// Creates a decoded DNS summary and detail map.
  const DnsCaptureDecode(this.summary, this.details);

  /// A short label for the decoded message.
  final String summary;

  /// Fields decoded from the message, keyed by their display names.
  final Map<String, String> details;
}

int _dns16(List<int> b, int p) => (b[p] << 8) | b[p + 1];

class _DnsName {
  const _DnsName(this.text, this.end);
  final String text;
  final int end;
}

/// Decodes a DNS or mDNS message in [packet] from [start] to [end].
///
/// Reads at most 256 bytes and returns any fields decoded before malformed or
/// incomplete data is found. The range must be within [packet].
DnsCaptureDecode decodeMdns(List<int> packet, int start, int end) {
  final limit = (start + 256).clamp(start, end).toInt();
  final d = <String, String>{};
  var incomplete = false;
  _DnsName name(int position) {
    var p = position, consumed = -1, total = 1, jumps = 0;
    final labels = <String>[];
    final visited = <int>{};
    while (true) {
      if (p >= limit) throw const FormatException('truncated DNS name');
      final size = packet[p++];
      if (size == 0) {
        if (consumed < 0) consumed = p;
        break;
      }
      if ((size & 0xc0) == 0xc0) {
        if (p >= limit) throw const FormatException('truncated DNS pointer');
        final target = ((size & 0x3f) << 8) | packet[p++];
        // Limit compression jumps and reject loops before following untrusted offsets.
        if (target >= limit - start || !visited.add(target) || ++jumps > 32) {
          throw const FormatException('invalid DNS pointer');
        }
        if (consumed < 0) consumed = p;
        p = start + target;
        continue;
      }
      if ((size & 0xc0) != 0 || size > 63 || p + size > limit) {
        throw const FormatException('invalid DNS label');
      }
      total += size + 1;
      if (total > 255) throw const FormatException('DNS name too long');
      labels.add(
        utf8
            .decode(packet.sublist(p, p + size), allowMalformed: true)
            .replaceAll('\\', '\\\\')
            .replaceAll('.', '\\.'),
      );
      p += size;
    }
    return _DnsName(labels.isEmpty ? '.' : labels.join('.'), consumed);
  }

  try {
    if (limit - start < 12) throw const FormatException('short DNS header');
    final id = _dns16(packet, start), flags = _dns16(packet, start + 2);
    final counts = List<int>.generate(
      4,
      (i) => _dns16(packet, start + 4 + i * 2),
    );
    final response = (flags & 0x8000) != 0;
    d['id'] = '0x${id.toRadixString(16).padLeft(4, '0')}';
    d['flags'] =
        '${response ? 'Response' : 'Query'} (0x${flags.toRadixString(16).padLeft(4, '0')})';
    final opcode = (flags >> 11) & 15, rcode = flags & 15;
    d['opcode'] =
        '${const {0: 'Standard query'}[opcode] ?? 'Opcode'} (0x${opcode.toRadixString(16)})';
    d['rcode'] =
        '${const {0: 'No error', 1: 'Format error', 2: 'Server failure', 3: 'Name error', 4: 'Not implemented', 5: 'Refused'}[rcode] ?? 'Unknown'} (0x${rcode.toRadixString(16)})';
    d['questions'] = '${counts[0]}';
    d['answers'] = '${counts[1]}';
    d['authorityRecords'] = '${counts[2]}';
    d['additionalRecords'] = '${counts[3]}';
    var p = start + 12, questionIndex = 0, recordIndex = 0;
    for (var section = 0; section < 4; section++) {
      final count = counts[section];
      if (count > 64) {
        // Cap work per section so packet counts cannot cause excessive parsing.
        incomplete = true;
        break;
      }
      for (var i = 0; i < count; i++) {
        final ownerName = name(p), owner = ownerName.text;
        p = ownerName.end;
        if (section == 0) {
          if (p + 4 > limit) throw const FormatException('short DNS question');
          final type = _dns16(packet, p),
              rawClass = _dns16(packet, p + 2),
              cls = rawClass & 0x7fff;
          p += 4;
          d['question${++questionIndex}'] =
              '$owner ${_typeName(type)} (0x${type.toRadixString(16).padLeft(4, '0')}) class ${_className(cls)} (0x${cls.toRadixString(16).padLeft(4, '0')})${(rawClass & 0x8000) != 0 ? ' QU' : ''}';
          continue;
        }
        if (p + 10 > limit) throw const FormatException('short DNS record');
        final type = _dns16(packet, p),
            cls = _dns16(packet, p + 2),
            ttl =
                (packet[p + 4] << 24) |
                (packet[p + 5] << 16) |
                (packet[p + 6] << 8) |
                packet[p + 7],
            size = _dns16(packet, p + 8),
            data = p + 10,
            recordEnd = data + size;
        if (recordEnd > limit) {
          throw const FormatException('truncated DNS record data');
        }
        var value = '';
        if (type == 12) {
          final target = name(data);
          if (target.end > recordEnd) {
            throw const FormatException('PTR exceeds record');
          }
          value = target.text;
        }
        if (type == 33) {
          if (size < 7) throw const FormatException('short SRV record');
          final target = name(data + 6);
          if (target.end > recordEnd) {
            throw const FormatException('SRV target exceeds record');
          }
          value =
              'priority ${_dns16(packet, data)} weight ${_dns16(packet, data + 2)} port ${_dns16(packet, data + 4)} target ${target.text}';
        }
        if (type == 16) {
          final strings = <String>[];
          var q = data;
          while (q < recordEnd) {
            final n = packet[q++];
            if (q + n > recordEnd) {
              throw const FormatException('bad TXT string');
            }
            strings.add(
              utf8.decode(packet.sublist(q, q + n), allowMalformed: true),
            );
            q += n;
          }
          value = strings.join(' ');
        }
        if (type == 1 && size == 4) value = packet.skip(data).take(4).join('.');
        if (type == 28 && size == 16) {
          value = formatIpv6Bytes(packet, data);
        }
        final sectionName = const [
          'question',
          'answer',
          'authority',
          'additional',
        ][section];
        d['$sectionName${++recordIndex}'] =
            '$owner ${_typeName(type)} (0x${type.toRadixString(16).padLeft(4, '0')}) class ${cls & 0x7fff} (0x${(cls & 0x7fff).toRadixString(16).padLeft(4, '0')}) ttl $ttl${(cls & 0x8000) != 0 ? ' cache-flush' : ''}${value.isEmpty ? '' : ' $value'}';
        p = recordEnd;
      }
    }
  } on FormatException catch (e) {
    incomplete = true;
    d['decode'] = e.message;
  }
  if (end - start > 256) incomplete = true;
  return DnsCaptureDecode(
    'mDNS ${d['flags']?.split(' ').first ?? 'message'}${incomplete ? ' (incomplete)' : ''}',
    d,
  );
}

String _typeName(int type) =>
    const {1: 'A', 12: 'PTR', 16: 'TXT', 28: 'AAAA', 33: 'SRV'}[type] ?? 'TYPE';
String _className(int cls) => const {1: 'IN'}[cls] ?? 'CLASS';
