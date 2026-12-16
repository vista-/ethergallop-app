/// Small bounded decoders for common link and routing control packets.
library;

import 'package:ethergallop/domain/ipv6_format.dart';

/// Holds a network protocol summary and decoded detail fields.
class NetworkPacketDecode {
  /// Creates a decoded network control packet view.
  const NetworkPacketDecode(this.protocol, this.summary, this.details);

  /// The protocol name shown for this packet.
  final String protocol;

  /// A short label for the decoded packet.
  final String summary;

  /// Fields decoded from the packet, keyed by their display names.
  final Map<String, String> details;
}

int _be16(List<int> b, int p) => (b[p] << 8) | b[p + 1];
int _be32(List<int> b, int p) =>
    (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3];
String _ip4(List<int> b, int p) =>
    '${b[p]}.${b[p + 1]}.${b[p + 2]}.${b[p + 3]}';
String _id(List<int> b, int p, int n) =>
    b.skip(p).take(n).map((v) => v.toRadixString(16).padLeft(2, '0')).join(':');
String _text(List<int> b, int p, int n) =>
    String.fromCharCodes(b.skip(p).take(n).takeWhile((v) => v != 0));
String _hex(List<int> b) => b.isEmpty
    ? '(empty)'
    : b.map((v) => v.toRadixString(16).padLeft(2, '0')).join(' ');
String _lldpId(
  List<int> b,
  int p,
  int n,
  int subtype, {
  required bool chassis,
}) {
  const chassisLabels = {
    1: 'Chassis component',
    2: 'Interface alias',
    3: 'Port component',
    4: 'MAC address',
    5: 'Network address',
    6: 'Interface name',
    7: 'Locally assigned',
  };
  const portLabels = {
    1: 'Interface alias',
    2: 'Port component',
    3: 'MAC address',
    4: 'Network address',
    5: 'Interface name',
    6: 'Agent circuit ID',
    7: 'Locally assigned',
  };
  final labels = chassis ? chassisLabels : portLabels;
  final label = labels[subtype] ?? 'Unknown subtype';
  final macSubtype = chassis ? 4 : 3, networkSubtype = chassis ? 5 : 4;
  final value = subtype == macSubtype && n == 7
      ? b
            .skip(p + 1)
            .take(6)
            .map((v) => v.toRadixString(16).padLeft(2, '0'))
            .join(':')
      : subtype == networkSubtype && n == 6 && b[p + 1] == 1
      ? _ip4(b, p + 2)
      : subtype == networkSubtype && n == 18 && b[p + 1] == 2
      ? formatIpv6Bytes(b, p + 2)
      : subtype == networkSubtype
      ? b
            .skip(p + 1)
            .take(n - 1)
            .map((v) => v.toRadixString(16).padLeft(2, '0'))
            .join(':')
      : _text(b, p + 1, n - 1);
  return '$label (0x${subtype.toRadixString(16).padLeft(2, '0')}): $value';
}

const _ospfTypes = <int, String>{
  1: 'Hello',
  2: 'Database Description',
  3: 'Link State Request',
  4: 'Link State Update',
  5: 'Link State Acknowledgment',
};

/// Decodes the OSPF header fields available in [b] from [p] to [end].
///
/// Returns fields that fit in the captured range and marks short or malformed
/// headers in the summary. The range must be within [b].
NetworkPacketDecode decodeOspf(List<int> b, int p, int end) {
  if (end - p < 1) {
    return const NetworkPacketDecode('OSPF', 'Incomplete OSPF header', {});
  }
  final version = b[p];
  final minimum = version == 2
      ? 24
      : version == 3
      ? 16
      : 0;
  if (minimum == 0) {
    return NetworkPacketDecode('OSPF', 'Unsupported OSPF version $version', {
      'version': '$version',
    });
  }
  if (end - p < 4) {
    return NetworkPacketDecode('OSPF', 'Incomplete OSPFv$version header', {
      'version':
          'OSPFv$version (0x${version.toRadixString(16).padLeft(2, '0')})',
    });
  }
  final type = b[p + 1], length = _be16(b, p + 2);
  final d = <String, String>{
    'version': 'OSPFv$version (0x${version.toRadixString(16).padLeft(2, '0')})',
    'type':
        '${_ospfTypes[type] ?? 'Unknown'} (0x${type.toRadixString(16).padLeft(2, '0')})',
    'length': '$length',
  };
  if (length < minimum) {
    // A packet length shorter than its version's fixed header cannot be valid.
    return NetworkPacketDecode('OSPF', 'Malformed OSPFv$version length', d);
  }
  if (end - p < minimum) {
    return NetworkPacketDecode('OSPF', 'Incomplete OSPFv$version header', d);
  }
  d['routerId'] = _ip4(b, p + 4);
  d['areaId'] = _ip4(b, p + 8);
  if (version == 3) {
    d['instanceId'] = '${b[p + 14]}';
  }
  final complete = end - p >= length;
  return NetworkPacketDecode(
    'OSPF',
    'OSPFv$version ${_ospfTypes[type] ?? 'type $type'}${complete ? '' : ' (packet incomplete)'}',
    d,
  );
}

/// Decodes LLDP type, length, and value fields in [b] from [p] to [end].
///
/// Returns fields decoded before a truncated TLV or header is found. The range
/// must be within [b].
NetworkPacketDecode decodeLldp(List<int> b, int p, int end) {
  var q = p;
  var index = 0;
  final d = <String, String>{};
  final rows = <String, String>{};
  const names = {
    0: 'End of LLDPDU',
    1: 'Chassis ID',
    2: 'Port ID',
    3: 'Time To Live',
    4: 'Port Description',
    5: 'System Name',
    6: 'System Description',
    7: 'System Capabilities',
    8: 'Management Address',
  };
  while (q + 2 <= end) {
    final h = _be16(b, q), type = h >> 9, len = h & 0x1ff;
    q += 2;
    if (q + len > end) {
      // Keep the available bytes so a truncated TLV remains inspectable.
      final available = b.sublist(q, end);
      rows['tlv.$index.${names[type] ?? 'Unknown'} (0x${type.toRadixString(16).padLeft(2, '0')})'] =
          'Malformed: truncated; raw ${_hex(available)}';
      return NetworkPacketDecode('LLDP', 'LLDP incomplete TLV', {
        ...d,
        ...rows,
        'tlv': 'Type $type value truncated',
      });
    }
    final value = b.sublist(q, q + len);
    final org = type == 127 ? _lldpOrganizationTlv(value) : null;
    final label = org?.$1 ?? names[type] ?? 'Unknown';
    final key =
        'tlv.$index.$label (0x${type.toRadixString(16).padLeft(2, '0')})';
    if (type == 0 && len == 0) {
      rows[key] = 'End of LLDPDU';
      return NetworkPacketDecode(
        'LLDP',
        'LLDP${d['systemName'] == null ? '' : ' ${d['systemName']}'}',
        {...d, ...rows},
      );
    }
    if (type == 1 && len > 1) {
      d['chassisId'] = _lldpId(value, 0, len, value[0], chassis: true);
      rows[key] = d['chassisId']!;
    } else if (type == 2 && len > 1) {
      d['portId'] = _lldpId(value, 0, len, value[0], chassis: false);
      rows[key] = d['portId']!;
    } else if (type == 3 && len == 2) {
      d['ttl'] = '${_be16(value, 0)} seconds';
      rows[key] = d['ttl']!;
    } else if (type == 5) {
      d['systemName'] = _text(value, 0, len);
      rows[key] = d['systemName']!;
    } else if (type == 4 || type == 6) {
      rows[key] = _text(value, 0, len);
    } else if (type == 7 && len == 4) {
      rows[key] =
          'Supported 0x${_be16(value, 0).toRadixString(16).padLeft(4, '0')}, enabled 0x${_be16(value, 2).toRadixString(16).padLeft(4, '0')}';
    } else if ((type == 1 || type == 2) && len <= 1 || type == 3 && len != 2) {
      rows[key] = 'Malformed: raw ${_hex(value)}';
    } else if (type == 7) {
      rows[key] = 'Malformed: raw ${_hex(value)}';
    } else if (org != null) {
      rows[key] = org.$2;
    } else {
      rows[key] = 'Raw ${_hex(value)}';
    }
    q += len;
    index++;
  }
  return NetworkPacketDecode('LLDP', 'LLDP incomplete TLV header', {
    ...d,
    ...rows,
  });
}

(String, String)? _lldpOrganizationTlv(List<int> value) {
  if (value.length < 4) return null;
  final ieee8021 = value[0] == 0 && value[1] == 0x80 && value[2] == 0xc2;
  final ieee8023 = value[0] == 0 && value[1] == 0x12 && value[2] == 0x0f;
  final med = value[0] == 0 && value[1] == 0x12 && value[2] == 0xbb;
  final subtype = value[3];
  final malformed = 'Malformed: raw ${_hex(value)}';

  if (ieee8021 && (subtype == 1 || subtype == 6)) {
    final label = subtype == 1
        ? 'Port VLAN ID (native/PVID)'
        : 'Management VID';
    return (label, value.length == 6 ? '${_be16(value, 4)}' : malformed);
  }
  if (ieee8021 && subtype == 3) {
    if (value.length < 7 || value[6] != value.length - 7) {
      return ('VLAN Name', malformed);
    }
    return (
      'VLAN Name',
      'VID ${_be16(value, 4)}: ${_text(value, 7, value[6])}',
    );
  }
  if (ieee8021 && subtype == 7 || ieee8023 && subtype == 3) {
    if (value.length != 9) return ('Link Aggregation', malformed);
    final status = value[4];
    return (
      'Link Aggregation',
      'Capable: ${status & 1 != 0 ? 'yes' : 'no'}, active: ${status & 2 != 0 ? 'yes' : 'no'}, aggregated port ID: ${_be32(value, 5)}',
    );
  }
  if (med && subtype == 4) {
    if (value.length != 7) return ('LLDP-MED Power via MDI', malformed);
    final flags = value[4];
    final type = flags >> 6;
    final source = (flags >> 4) & 3;
    final priority = flags & 15;
    final typeName = switch (type) {
      0 => 'PSE',
      1 => 'PD',
      _ => 'reserved ($type)',
    };
    final sourceName = switch (source) {
      0 => 'unknown',
      1 => type == 1 ? 'PSE' : 'primary',
      2 => type == 1 ? 'local' : 'backup',
      3 => type == 1 ? 'PSE and local' : 'reserved',
      _ => 'unknown',
    };
    final priorityName = switch (priority) {
      0 => 'unknown',
      1 => 'critical',
      2 => 'high',
      3 => 'low',
      _ => 'reserved ($priority)',
    };
    return (
      'LLDP-MED Power via MDI',
      '$typeName, source: $sourceName, priority: $priorityName, power: ${(_be16(value, 5) / 10).toStringAsFixed(1)} W',
    );
  }
  return null;
}

/// Decodes the CDP header and TLVs in [b] from [p] to [end].
///
/// Returns fields decoded before a truncated or malformed TLV is found. The
/// range must be within [b].
NetworkPacketDecode decodeCdp(List<int> b, int p, int end) {
  final d = <String, String>{};
  if (end - p < 4) {
    return const NetworkPacketDecode('CDP', 'Incomplete CDP header', {});
  }
  final version = b[p], ttl = b[p + 1];
  d['version'] =
      'CDP $version (0x${version.toRadixString(16).padLeft(2, '0')})';
  d['ttl'] = '$ttl seconds';
  var q = p + 4;
  var index = 0;
  final rows = <String, String>{};
  const names = {
    1: 'Device ID',
    2: 'Addresses',
    3: 'Port ID',
    4: 'Capabilities',
    5: 'Software Version',
    6: 'Platform',
    7: 'IP Prefix',
    8: 'VTP Management Domain',
    9: 'Native VLAN',
    10: 'Duplex',
    11: 'VoIP VLAN Reply',
  };
  while (q < end) {
    if (end - q < 4) {
      return NetworkPacketDecode('CDP', 'CDP incomplete TLV header', {
        ...d,
        ...rows,
      });
    }
    final type = _be16(b, q), len = _be16(b, q + 2);
    if (len < 4 || q + len > end) {
      // A TLV must include its four-byte header and fit in the capture.
      final raw = b.sublist(q + 4 < end ? q + 4 : end, end);
      rows['tlv.$index.${names[type] ?? 'Unknown'} (0x${type.toRadixString(16).padLeft(4, '0')})'] =
          'Malformed: truncated; raw ${_hex(raw)}';
      return NetworkPacketDecode('CDP', 'CDP incomplete TLV', {
        ...d,
        ...rows,
        'tlv': 'Type 0x${type.toRadixString(16)} value truncated',
      });
    }
    final value = q + 4, n = len - 4;
    if (type == 1) {
      d['deviceId'] = _text(b, value, n);
    }
    if (type == 3) {
      d['portId'] = _text(b, value, n);
    }
    if (type == 6) {
      d['platform'] = _text(b, value, n);
    }
    final label = names[type] ?? 'Unknown';
    final key =
        'tlv.$index.$label (0x${type.toRadixString(16).padLeft(4, '0')})';
    rows[key] = switch (type) {
      1 || 3 || 5 || 6 || 8 => _text(b, value, n),
      4 when n == 4 => '0x${_be32(b, value).toRadixString(16).padLeft(8, '0')}',
      9 when n == 2 => '${_be16(b, value)}',
      10 when n == 1 && b[value] <= 1 =>
        b[value] == 1 ? 'Full duplex' : 'Half duplex',
      4 || 9 || 10 => 'Malformed: raw ${_hex(b.sublist(value, value + n))}',
      _ => 'Raw ${_hex(b.sublist(value, value + n))}',
    };
    q += len;
    index++;
  }
  return NetworkPacketDecode(
    'CDP',
    'CDP${d['deviceId'] == null ? '' : ' ${d['deviceId']}'}',
    {...d, ...rows},
  );
}

/// Decodes the IS-IS common header and selected PDU fields in [b] from [p] to
/// [end].
///
/// Returns fields available in the captured range and labels incomplete or
/// malformed headers. The range must be within [b].
NetworkPacketDecode decodeIsis(List<int> b, int p, int end) {
  if (end - p < 1) {
    return const NetworkPacketDecode('IS-IS', 'Incomplete IS-IS header', {});
  }
  if (end - p < 8) {
    return const NetworkPacketDecode(
      'IS-IS',
      'Incomplete IS-IS common header',
      {},
    );
  }
  if (b[p] != 0x83 || b[p + 2] != 1 || b[p + 5] != 1) {
    // These fixed common-header values identify the IS-IS encapsulation.
    return const NetworkPacketDecode(
      'IS-IS',
      'Malformed IS-IS common header',
      {},
    );
  }
  final hlen = b[p + 1],
      type = b[p + 4] & 0x1f,
      names = <int, String>{
        15: 'Level 1 LAN Hello',
        16: 'Level 2 LAN Hello',
        17: 'Point-to-Point Hello',
        18: 'Level 1 Link State PDU',
        20: 'Level 2 Link State PDU',
      };
  final isHello = type == 15 || type == 16 || type == 17;
  final lengthOffset = isHello ? 17 : 8;
  if (end - p < lengthOffset + 2) {
    return NetworkPacketDecode('IS-IS', 'Incomplete IS-IS PDU header', {
      'pduType': names[type] ?? 'Unknown',
    });
  }
  final pduLength = _be16(b, p + lengthOffset);
  final minHeader = type == 15 || type == 16
      ? 27
      : type == 17
      ? 20
      : (type == 18 || type == 20)
      ? 27
      : 10;
  final d = <String, String>{
    'pduType':
        '${names[type] ?? 'Unknown'} (0x${type.toRadixString(16).padLeft(2, '0')})',
    'headerLength': '$hlen',
    'length': '$pduLength',
  };
  if (hlen < minHeader || pduLength < hlen || pduLength < minHeader) {
    return NetworkPacketDecode('IS-IS', 'Malformed IS-IS PDU length', d);
  }
  if (p + pduLength > end) {
    d['capture'] = 'PDU truncated';
  }
  if (isHello) {
    if (b[p + 3] == 0 || b[p + 3] == 6) {
      if (hlen >= 15 && end - p >= 15 && p + 15 <= p + pduLength) {
        d['systemId'] = _id(b, p + 9, 6);
      }
    }
  } else if ((type == 18 || type == 20) && hlen >= 18 && end - p >= 18) {
    d['systemId'] = _id(b, p + 12, 6);
  }
  return NetworkPacketDecode(
    'IS-IS',
    'IS-IS ${names[type] ?? 'PDU type $type'}',
    d,
  );
}

/// Decodes supported STP, RSTP, and MSTP BPDU fields in [b] from [p] to [end].
///
/// Returns fields available in the captured range and labels unsupported,
/// incomplete, or malformed BPDUs. The range must be within [b].
NetworkPacketDecode decodeStp(List<int> b, int p, int end) {
  if (end - p < 4) {
    return const NetworkPacketDecode('STP', 'Incomplete STP BPDU header', {});
  }
  final pid = _be16(b, p), version = b[p + 2], type = b[p + 3];
  if (pid != 0) {
    return NetworkPacketDecode(
      'STP',
      'Unknown BPDU protocol ID 0x${pid.toRadixString(16).padLeft(4, '0')}',
      {'protocolId': '0x${pid.toRadixString(16).padLeft(4, '0')}'},
    );
  }
  if (version != 0 && version != 2 && version != 3) {
    return NetworkPacketDecode('STP', 'Unsupported STP BPDU version $version', {
      'version': '$version',
      'type': '$type',
    });
  }
  final proto = version == 0
      ? 'STP'
      : version == 2
      ? 'RSTP'
      : 'MSTP';
  final typeName = version == 0 && type == 0
      ? 'Configuration'
      : version == 0 && type == 0x80
      ? 'Topology Change Notification'
      : type == 2
      ? 'Rapid/Multiple Spanning Tree'
      : 'Unknown';
  final d = <String, String>{
    'version': '$proto (0x${version.toRadixString(16).padLeft(2, '0')})',
    'bpduType': '$typeName (0x${type.toRadixString(16).padLeft(2, '0')})',
  };
  final valid =
      (version == 0 && (type == 0 || type == 0x80)) ||
      ((version == 2 || version == 3) && type == 2);
  if (!valid) {
    // BPDU types are defined by version; other combinations are unsupported.
    return NetworkPacketDecode(proto, '$proto BPDU type unsupported', d);
  }
  if (version == 0 && type == 0x80) {
    return NetworkPacketDecode(
      proto,
      '$proto Topology Change Notification BPDU',
      d,
    );
  }
  if (end - p < 5) {
    return NetworkPacketDecode(proto, 'Incomplete $proto BPDU', d);
  }
  final f = b[p + 4];
  final role = (f >> 2) & 3;
  final flags = <String>[
    if ((f & 0x01) != 0) 'Topology Change',
    if (version != 0 && (f & 0x02) != 0) 'Proposal',
    if (version != 0 && role != 0)
      'Port Role ${const {1: 'Alternate/Backup', 2: 'Root', 3: 'Designated'}[role]}',
    if ((f & 0x10) != 0 && version != 0) 'Learning',
    if ((f & 0x20) != 0 && version != 0) 'Forwarding',
    if ((f & 0x40) != 0 && version != 0) 'Agreement',
    if ((f & 0x80) != 0 && (version == 0 || version == 2))
      'Topology Change Acknowledgment',
  ];
  d['flags'] =
      '${flags.isEmpty ? 'None' : flags.join(', ')} (0x${f.toRadixString(16).padLeft(2, '0')})';
  if (end - p < (version == 0 ? 35 : 36)) {
    return NetworkPacketDecode(proto, 'Incomplete $proto BPDU', d);
  }
  d['rootId'] = '0x${_id(b, p + 5, 8).replaceAll(':', '')}';
  d['rootPathCost'] = '${_be32(b, p + 13)}';
  d['bridgeId'] = '0x${_id(b, p + 17, 8).replaceAll(':', '')}';
  d['portId'] = '0x${_be16(b, p + 25).toRadixString(16).padLeft(4, '0')}';
  if (version == 2 && b[p + 35] != 0) {
    return NetworkPacketDecode(proto, 'Malformed RSTP version 1 length', d);
  }
  if (version == 3) {
    if (end - p < 38) {
      return NetworkPacketDecode(
        proto,
        'Incomplete MSTP configuration header',
        d,
      );
    }
    final v1Length = b[p + 35], v3Length = _be16(b, p + 36);
    d['version1Length'] = '$v1Length';
    d['version3Length'] = '$v3Length';
    if (v1Length != 0 || v3Length < 64 || v3Length > end - p - 38) {
      return NetworkPacketDecode(
        proto,
        'Malformed or incomplete MSTP configuration',
        d,
      );
    }
  }
  return NetworkPacketDecode(proto, '$proto BPDU', d);
}
