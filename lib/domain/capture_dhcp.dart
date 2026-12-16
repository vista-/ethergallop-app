part of 'capture_packet.dart';

const _dhcp4Types = <int, String>{
  1: 'Discover',
  2: 'Offer',
  3: 'Request',
  4: 'Decline',
  5: 'ACK',
  6: 'NAK',
  7: 'Release',
  8: 'Inform',
  9: 'Force Renew',
  10: 'Lease Query',
  11: 'Lease Unassigned',
  12: 'Lease Unknown',
  13: 'Lease Active',
};
const _dhcp4Options = <int, String>{
  1: 'Subnet Mask',
  3: 'Router',
  6: 'DNS Servers',
  12: 'Host Name',
  15: 'Domain Name',
  51: 'Lease Time',
  53: 'Message Type',
  54: 'Server Identifier',
  55: 'Parameter Request List',
  58: 'Renewal Time',
  59: 'Rebinding Time',
  61: 'Client Identifier',
};
const _dhcp6Types = <int, String>{
  1: 'Solicit',
  2: 'Advertise',
  3: 'Request',
  4: 'Confirm',
  5: 'Renew',
  6: 'Rebind',
  7: 'Reply',
  8: 'Release',
  9: 'Decline',
  10: 'Reconfigure',
  11: 'Information Request',
  12: 'Relay Forward',
  13: 'Relay Reply',
  14: 'Lease Query',
  15: 'Lease Query Reply',
};
const _dhcp6Options = <int, String>{
  1: 'Client Identifier',
  2: 'Server Identifier',
  3: 'IA_NA',
  4: 'IA_TA',
  5: 'IA Address',
  6: 'Option Request',
  7: 'Preference',
  8: 'Elapsed Time',
  9: 'Relay Message',
  11: 'Authentication',
  13: 'Status Code',
  14: 'Rapid Commit',
  23: 'DNS Servers',
  24: 'Domain Search List',
};

String _hexBytes(List<int> bytes) => bytes.isEmpty
    ? '(empty)'
    : bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join(' ');

String _ipv4Options(List<int> bytes) => List.generate(
  bytes.length ~/ 4,
  (i) => bytes.skip(i * 4).take(4).join('.'),
).join(', ');

/// Returns a readable DHCPv4 option label, including its numeric code.
String dhcp4OptionName(int code) =>
    '${_dhcp4Options[code] ?? 'Option $code'} (0x${code.toRadixString(16).padLeft(2, '0')})';

/// Decodes supported DHCPv4 option values and marks malformed lengths.
String decodeDhcp4OptionValue(int code, List<int> value) {
  String malformed() =>
      '${_hexBytes(value)} (malformed length ${value.length})';
  if (code == 1 || code == 54) {
    return value.length == 4 ? value.join('.') : malformed();
  }
  if (code == 3 || code == 6) {
    return value.isNotEmpty && value.length % 4 == 0
        ? _ipv4Options(value)
        : malformed();
  }
  if (code == 12 || code == 15) return utf8.decode(value, allowMalformed: true);
  if (code == 51 || code == 58 || code == 59) {
    return value.length == 4 ? '${_u32be(value, 0)} seconds' : malformed();
  }
  if (code == 53) {
    return value.length == 1
        ? '${_dhcp4Types[value[0]] ?? 'Unknown'} (0x${value[0].toRadixString(16).padLeft(2, '0')})'
        : malformed();
  }
  if (code == 55) {
    return value.isEmpty
        ? malformed()
        : value
              .map(
                (v) =>
                    '${_dhcp4Options[v] ?? 'Option $v'} (0x${v.toRadixString(16).padLeft(2, '0')})',
              )
              .join(', ');
  }
  if (code == 61) {
    return value.length >= 2
        ? 'Hardware type ${value[0]}: ${_hexBytes(value.sublist(1))}'
        : malformed();
  }
  return _hexBytes(value);
}

String _dhcp6OptionValue(int code, List<int> value) {
  String malformed() =>
      '${_hexBytes(value)} (malformed length ${value.length})';
  if (code == 13) {
    if (value.length < 2) return malformed();
    final status = _be16(value, 0);
    final name =
        const {
          0: 'Success',
          1: 'UnspecFail',
          2: 'NoAddrsAvail',
          3: 'NoBinding',
          4: 'NotOnLink',
          5: 'UseMulticast',
          6: 'NoPrefixAvail',
        }[status] ??
        'Unknown';
    return '$name (0x${status.toRadixString(16).padLeft(4, '0')})${value.length > 2 ? ': ${utf8.decode(value.sublist(2), allowMalformed: true)}' : ''}';
  }
  if (code == 23) {
    return value.isNotEmpty && value.length % 16 == 0
        ? List.generate(
            value.length ~/ 16,
            (i) => _ipv6Address(value, i * 16),
          ).join(', ')
        : malformed();
  }
  if (code == 7) return value.length == 1 ? '${value[0]}' : malformed();
  if (code == 8) return value.length == 2 ? '${_be16(value, 0)}' : malformed();
  if (code == 6) {
    return value.isNotEmpty && value.length % 2 == 0
        ? List.generate(value.length ~/ 2, (i) {
            final n = _be16(value, i * 2);
            return '${_dhcp6Options[n] ?? 'Option $n'} (0x${n.toRadixString(16).padLeft(4, '0')})';
          }).join(', ')
        : malformed();
  }
  if (code == 14) return value.isEmpty ? 'Enabled' : malformed();
  return _hexBytes(value);
}

CaptureDecodedPacket _decodeDhcpV4(
  Uint8List b,
  int p,
  int end,
  String s,
  String dst,
  int sp,
  int dp,
  _TransportFactory out,
  Map<String, String> details,
  bool moreFragments,
) {
  final d = Map<String, String>.from(details);
  String incomplete(String why) => 'BOOTP / DHCPv4 candidate: $why';
  if (moreFragments) {
    d['options'] = 'Unavailable: IPv4 fragmented';
    return out(
      'DHCPv4',
      s,
      dst,
      incomplete('fragment; options unavailable'),
      d,
      sp,
      dp,
    );
  }
  if (end - p < 1) {
    d['dhcp'] = 'Incomplete BOOTP header';
    return out(
      'DHCPv4',
      s,
      dst,
      incomplete('incomplete BOOTP header'),
      d,
      sp,
      dp,
    );
  }
  final op = b[p];
  d['bootpOperation'] = op == 1
      ? 'Boot Request (0x01)'
      : op == 2
      ? 'Boot Reply (0x02)'
      : 'Unknown (0x${op.toRadixString(16).padLeft(2, '0')})';
  if (end - p >= 8) {
    d['transactionId'] =
        '0x${_u32be(b, p + 4).toRadixString(16).padLeft(8, '0')}';
  }
  if (end - p >= 10) d['seconds'] = '${_be16(b, p + 8)}';
  if (end - p >= 12) {
    d['bootpFlags'] = '0x${_be16(b, p + 10).toRadixString(16).padLeft(4, '0')}';
  }
  for (final field in <(int, String)>[
    (12, 'clientAddress'),
    (16, 'yourAddress'),
    (20, 'serverAddress'),
    (24, 'relayAddress'),
  ]) {
    if (end - p >= field.$1 + 4) {
      d[field.$2] = List.generate(4, (i) => b[p + field.$1 + i]).join('.');
    }
  }
  if (end - p >= 44) {
    d['clientHardwareAddress'] = b
        .skip(p + 28)
        .take(b[p + 2].clamp(0, 16).toInt())
        .map((v) => v.toRadixString(16).padLeft(2, '0'))
        .join(':');
  }
  if (end - p < 240) {
    final reason = b.length >= 256
        ? 'Not captured (capture prefix limit)'
        : 'Incomplete BOOTP header';
    d['options'] = '$reason; options unavailable';
    d['messageType'] = '$reason; message type unavailable';
    return out(
      'DHCPv4',
      s,
      dst,
      incomplete('BOOTP header; options not captured'),
      d,
      sp,
      dp,
    );
  }
  if (_u32be(b, p + 236) != 0x63825363) {
    d['options'] = 'Unavailable: DHCP cookie missing';
    return out(
      'DHCPv4',
      s,
      dst,
      'BOOTP candidate (DHCP cookie missing)',
      d,
      sp,
      dp,
    );
  }
  if (end <= p + 240) {
    d['options'] = 'Not captured (capture prefix limit)';
    d['messageType'] = 'Not captured (capture prefix limit)';
    return out(
      'DHCPv4',
      s,
      dst,
      'DHCPv4 candidate (options not captured)',
      d,
      sp,
      dp,
    );
  }
  final optionNames = <String>[];
  final optionDetails = <String, String>{};
  var optionIndex = 0;
  var q = p + 240, ended = false;
  while (q < end) {
    final code = b[q++];
    if (code == 0) continue;
    if (code == 255) {
      ended = true;
      break;
    }
    if (q >= end) {
      d['options'] =
          '${optionNames.join(', ')}${optionNames.isEmpty ? '' : '; '}Incomplete option $code: missing length';
      break;
    }
    final length = b[q++];
    if (q + length > end) {
      d['options'] =
          '${optionNames.join(', ')}${optionNames.isEmpty ? '' : '; '}Incomplete ${_dhcp4Options[code] ?? 'option $code'}: value truncated';
      break;
    }
    optionNames.add(dhcp4OptionName(code));
    final value = b.sublist(q, q + length);
    optionDetails['tlv.$optionIndex.${optionNames.last}'] =
        decodeDhcp4OptionValue(code, value);
    optionIndex++;
    if (code == 53 && length == 1) {
      final type = _dhcp4Types[value[0]];
      d['messageType'] =
          '${type ?? 'Unknown'} (0x${value[0].toRadixString(16).padLeft(2, '0')})';
    }
    if (code == 54 && length == 4) d['serverIdentifier'] = value.join('.');
    q += length;
  }
  d.putIfAbsent(
    'options',
    () => ended
        ? (optionNames.isEmpty ? 'None' : optionNames.join(', '))
        : (optionNames.isEmpty
              ? 'Options ended without End marker'
              : '${optionNames.join(', ')}; options ended without End marker'),
  );
  d.putIfAbsent('messageType', () => 'Not present');
  d.addAll(optionDetails);
  return out('DHCPv4', s, dst, 'DHCPv4 ${d['messageType']}', d, sp, dp);
}

CaptureDecodedPacket _decodeDhcpV6(
  Uint8List b,
  int p,
  int end,
  String s,
  String dst,
  int sp,
  int dp,
  _TransportFactory out,
  Map<String, String> details,
) {
  final d = Map<String, String>.from(details);
  if (p >= end) {
    return out('DHCPv6', s, dst, 'DHCPv6 header incomplete', d, sp, dp);
  }
  final type = b[p], name = _dhcp6Types[type] ?? 'Unknown';
  d['messageType'] = '$name (0x${type.toRadixString(16).padLeft(2, '0')})';
  var q = p + 1;
  if (type == 12 || type == 13) {
    if (end - q < 33) {
      return out('DHCPv6', s, dst, 'DHCPv6 relay header incomplete', d, sp, dp);
    }
    d['hopCount'] = '${b[q++]}';
    d['linkAddress'] = _ipv6Address(b, q);
    q += 16;
    d['peerAddress'] = _ipv6Address(b, q);
    q += 16;
  } else {
    if (end - q < 3) {
      return out(
        'DHCPv6',
        s,
        dst,
        'DHCPv6 transaction ID incomplete',
        d,
        sp,
        dp,
      );
    }
    d['transactionId'] =
        '0x${b[q].toRadixString(16).padLeft(2, '0')}${b[q + 1].toRadixString(16).padLeft(2, '0')}${b[q + 2].toRadixString(16).padLeft(2, '0')}';
    q += 3;
  }
  final options = <String>[];
  final optionDetails = <String, String>{};
  var optionIndex = 0;
  while (q < end) {
    if (end - q < 4) {
      d['options'] =
          '${options.isEmpty ? '' : '${options.join(', ')}; '}Incomplete option header';
      break;
    }
    final code = _be16(b, q), length = _be16(b, q + 2);
    q += 4;
    if (q + length > end) {
      d['options'] =
          '${options.isEmpty ? '' : '${options.join(', ')}; '}Incomplete ${_dhcp6Options[code] ?? 'option $code'}: value truncated';
      break;
    }
    final label = _dhcp6Options[code] ?? 'Option $code';
    options.add('$label (0x${code.toRadixString(16).padLeft(4, '0')})');
    optionDetails['tlv.$optionIndex.${options.last}'] = _dhcp6OptionValue(
      code,
      b.sublist(q, q + length),
    );
    optionIndex++;
    if (code == 13 && length >= 2) {
      final status = _be16(b, q);
      d['statusCode'] =
          '${const {0: 'Success', 1: 'UnspecFail', 2: 'NoAddrsAvail', 3: 'NoBinding', 4: 'NotOnLink', 5: 'UseMulticast', 6: 'NoPrefixAvail'}[status] ?? 'Unknown'} (0x${status.toRadixString(16).padLeft(4, '0')})';
      if (length > 2) {
        d['statusMessage'] = String.fromCharCodes(
          b.skip(q + 2).take(length - 2).where((v) => v >= 32 && v < 127),
        );
      }
    }
    q += length;
  }
  d.putIfAbsent(
    'options',
    () => options.isEmpty
        ? (d.containsKey('payload') ? 'Not fully captured' : 'None')
        : '${options.join(', ')}${d.containsKey('payload') ? '; additional data not captured' : ''}',
  );
  d.addAll(optionDetails);
  return out('DHCPv6', s, dst, 'DHCPv6 ${d['messageType']}', d, sp, dp);
}
