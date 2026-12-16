import 'dart:typed_data';
import 'dart:convert';

import 'package:ethergallop/domain/capture_network_protocols.dart';
import 'package:ethergallop/domain/capture_dns.dart';
import 'package:ethergallop/domain/ipv6_format.dart';

import 'capture_transport.dart' show CaptureRecord;

part 'capture_dhcp.dart';

int _be16(List<int> b, int o) => (b[o] << 8) | b[o + 1];

/// Decoded packet fields used by capture rows, details, and display filters.
class CaptureDecodedPacket {
  /// Creates a decoded packet view.
  const CaptureDecodedPacket({
    required this.protocol,
    required this.source,
    required this.destination,
    required this.summary,
    required this.details,
    this.sourcePort,
    this.destinationPort,
    this.ipVersion,
    this.icmpType,
    this.sourceAddress,
    this.destinationAddress,
    this.sourceMac,
    this.destinationMac,
    this.ipProtocol,
    this.networkLayer = 'Ethernet',
    this.vlanIds = const [],
    this.etherType,
    this.transport,
  });

  /// Protocol label shown in the capture row.
  final String protocol;

  /// Source label shown in the capture row.
  final String source;

  /// Destination label shown in the capture row.
  final String destination;

  /// Short packet description shown in the capture row.
  final String summary;

  /// Decoded fields keyed by their display names.
  final Map<String, String> details;

  /// Transport source port, when one is available.
  final int? sourcePort;

  /// Transport destination port, when one is available.
  final int? destinationPort;

  /// IP version, when the packet has an IP header.
  final int? ipVersion;

  /// ICMP type, when the packet has an ICMP header.
  final int? icmpType;

  /// Source IP address without the display label.
  final String? sourceAddress;

  /// Destination IP address without the display label.
  final String? destinationAddress;

  /// Source Ethernet address, when one is available.
  final String? sourceMac;

  /// Destination Ethernet address, when one is available.
  final String? destinationMac;

  /// IP protocol number, when the packet has an IP header.
  final int? ipProtocol;

  /// Name of the decoded network layer.
  final String networkLayer;

  /// VLAN identifiers found in the Ethernet frame.
  final List<int> vlanIds;

  final int? etherType;

  /// Validated range within the captured IP payload. Absent for later fragments.
  final ({int start, int end})? transport;
}

/// Decodes common Ethernet, VLAN, IP, transport, and discovery protocols.
///
/// Truncated or unsupported data produces a partial result instead of an exception.
CaptureDecodedPacket decodeCapturePacket(CaptureRecord record) {
  final b = record.bytes;
  String mac(int o) => b
      .skip(o)
      .take(6)
      .map((v) => v.toRadixString(16).padLeft(2, '0'))
      .join(':');
  final vlanIds = <int>[];
  int? etherType;
  ({int start, int end})? transport;
  var networkLayer = 'Ethernet';
  CaptureDecodedPacket result(
    String proto,
    String src,
    String dst,
    String summary, [
    Map<String, String> details = const {},
    int? sp,
    int? dp,
    int? ver,
    int? type,
    String? sa,
    String? da,
    int? ipProtocol,
  ]) => CaptureDecodedPacket(
    protocol: proto,
    source: src,
    destination: dst,
    summary: summary,
    details: details,
    sourcePort: sp,
    destinationPort: dp,
    ipVersion: ver,
    icmpType: type,
    sourceAddress: sa,
    destinationAddress: da,
    sourceMac: b.length >= 12 ? mac(6) : null,
    destinationMac: b.length >= 6 ? mac(0) : null,
    ipProtocol: ipProtocol,
    networkLayer: ver == 4
        ? 'IPv4'
        : ver == 6
        ? 'IPv6'
        : networkLayer,
    vlanIds: List.unmodifiable(vlanIds),
    etherType: etherType,
    transport: transport,
  );
  if (b.length < 14) {
    return result(
      'Ethernet',
      'Unavailable',
      'Unavailable',
      'Incomplete Ethernet header',
    );
  }
  final srcMac = mac(6), dstMac = mac(0);
  var type = _be16(b, 12), p = 14, vlanDepth = 0;
  // Limit nested tags so malformed frames cannot force unbounded parsing.
  while ((type == 0x8100 || type == 0x88a8 || type == 0x9100) &&
      vlanDepth < 4) {
    if (b.length < p + 2) {
      return result('VLAN', srcMac, dstMac, 'Incomplete VLAN header');
    }
    vlanIds.add(_be16(b, p) & 0x0fff);
    if (b.length < p + 4) {
      return result('VLAN', srcMac, dstMac, 'Incomplete VLAN header');
    }
    type = _be16(b, p + 2);
    p += 4;
    vlanDepth++;
  }
  if (type == 0x8100 || type == 0x88a8 || type == 0x9100) {
    return result('VLAN', srcMac, dstMac, 'VLAN tag chain limit (4 tags)');
  }
  etherType = type;
  var frameEnd = b.length;
  if (type <= 1500) {
    frameEnd = (p + type).clamp(p, b.length).toInt();
    if (p + 3 > frameEnd) {
      return result(
        'Ethernet',
        srcMac,
        dstMac,
        'Incomplete IEEE 802.3 LLC header',
      );
    }
    final dsap = b[p], ssap = b[p + 1], control = b[p + 2];
    if (dsap == 0xfe && ssap == 0xfe && control == 3) {
      networkLayer = 'ISO';
      if (p + 4 <= frameEnd && b[p + 3] == 0x83) {
        final decoded = decodeIsis(b, p + 3, frameEnd);
        return result(
          decoded.protocol,
          srcMac,
          dstMac,
          decoded.summary,
          decoded.details,
        );
      }
      return result('Ethernet', srcMac, dstMac, 'ISO LLC');
    }
    if (dsap == 0x42 && ssap == 0x42 && control == 3) {
      final decoded = decodeStp(b, p + 3, frameEnd);
      return result(
        decoded.protocol,
        srcMac,
        dstMac,
        decoded.summary,
        decoded.details,
      );
    }
    if (dsap == 0xaa && ssap == 0xaa && control == 3) {
      if (p + 8 > frameEnd) {
        return result('SNAP', srcMac, dstMac, 'Incomplete SNAP header');
      }
      if (b[p + 3] == 0 &&
          b[p + 4] == 0 &&
          b[p + 5] == 0x0c &&
          _be16(b, p + 6) == 0x2000) {
        final decoded = decodeCdp(b, p + 8, frameEnd);
        return result(
          decoded.protocol,
          srcMac,
          dstMac,
          decoded.summary,
          decoded.details,
        );
      }
    }
    return result('Ethernet', srcMac, dstMac, 'IEEE 802.3 length $type');
  }
  if (type == 0x88cc) {
    final decoded = decodeLldp(b, p, frameEnd);
    return result(
      decoded.protocol,
      srcMac,
      dstMac,
      decoded.summary,
      decoded.details,
    );
  }
  if (type == 0x0806) {
    if (b.length < p + 8) {
      return result('ARP', srcMac, dstMac, 'Incomplete ARP header');
    }
    final hlen = b[p + 4], plen = b[p + 5], size = 8 + 2 * hlen + 2 * plen;
    if (_be16(b, p) != 1 ||
        _be16(b, p + 2) != 0x0800 ||
        hlen != 6 ||
        plen != 4) {
      return result('ARP', srcMac, dstMac, 'Unsupported ARP address format');
    }
    if (hlen == 0 || plen == 0 || b.length < p + size) {
      return result('ARP', srcMac, dstMac, 'Incomplete ARP addresses');
    }
    final op = _be16(b, p + 6),
        sha = b.sublist(p + 8, p + 8 + hlen),
        spa = b.sublist(p + 8 + hlen, p + 8 + hlen + plen),
        tpa = b.sublist(p + size - plen, p + size);
    String addr(List<int> x) => x.map((v) => v.toString()).join('.');
    return result(
      'ARP',
      addr(spa),
      addr(tpa),
      'ARP ${op == 1
          ? 'request'
          : op == 2
          ? 'reply'
          : 'operation $op'} (0x${op.toRadixString(16).padLeft(4, '0')})',
      {
        'senderMac': sha
            .map((v) => v.toRadixString(16).padLeft(2, '0'))
            .join(':'),
        'targetMac': b
            .sublist(p + 8 + hlen + plen, p + size - plen)
            .map((v) => v.toRadixString(16).padLeft(2, '0'))
            .join(':'),
      },
      null,
      null,
      null,
      null,
      addr(spa),
      addr(tpa),
    );
  }
  void bounds(int start, int end) {
    transport = (start: start, end: end);
  }

  if (type == 0x0800) return _decodeV4(b, p, srcMac, dstMac, result, bounds);
  if (type == 0x86dd) return _decodeV6(b, p, srcMac, dstMac, result, bounds);
  return result(
    'Ethernet',
    srcMac,
    dstMac,
    'EtherType 0x${type.toRadixString(16).padLeft(4, '0')}',
  );
}

typedef _PacketFactory = CaptureDecodedPacket Function(
  String,
  String,
  String,
  String, [
  Map<String, String>,
  int?,
  int?,
  int?,
  int?,
  String?,
  String?,
  int?,
]);
typedef _TransportFactory = CaptureDecodedPacket Function(
  String,
  String,
  String,
  String, [
  Map<String, String>,
  int?,
  int?,
  int?,
]);

CaptureDecodedPacket _decodeV4(
  Uint8List b,
  int p,
  String sm,
  String dm,
  _PacketFactory r,
  void Function(int, int) bounds,
) {
  int? ipProtocol;
  CaptureDecodedPacket out(
    String proto,
    String s,
    String d,
    String text, [
    Map<String, String> details = const {},
    int? sp,
    int? dp,
    int? type,
  ]) => r(
    proto,
    s,
    d,
    text,
    details,
    sp,
    dp,
    4,
    type,
    s == sm && d == dm ? null : s,
    s == sm && d == dm ? null : d,
    ipProtocol,
  );
  if (b.length < p + 20) {
    return r(
      'IPv4',
      sm,
      dm,
      'Incomplete IPv4 header',
      const {},
      null,
      null,
      4,
      null,
      null,
      null,
    );
  }
  final ihl = (b[p] & 15) * 4, total = _be16(b, p + 2);
  if ((b[p] >> 4) != 4 || ihl < 20 || b.length < p + ihl || total < ihl) {
    return out('IPv4', sm, dm, 'Malformed IPv4 header');
  }
  final s = List.generate(4, (i) => '${b[p + 12 + i]}').join('.'),
      d = List.generate(4, (i) => '${b[p + 16 + i]}').join('.');
  var proto = b[p + 9], q = p + ihl;
  ipProtocol = proto;
  final end = (p + total).clamp(q, b.length).toInt();
  final frag = _be16(b, p + 6);
  if ((frag & 0x1fff) != 0) {
    // Later fragments do not start with the transport header.
    return out('IPv4', s, d, 'IPv4 fragment', {
      'fragmentOffset': '${frag & 0x1fff}',
    });
  }
  if (proto == 2 && (frag & 0x2000) != 0) {
    return out('IPv4', s, d, 'IPv4 fragment', {
      'fragmentOffset': '0',
      'ipv4MoreFragments': 'true',
    });
  }
  bounds(q, end);
  return _decodeTransport(b, q, end, proto, s, d, out, {
    'ttl': '${b[p + 8]}',
    if ((frag & 0x2000) != 0) 'ipv4MoreFragments': 'true',
    if (p + total > b.length) '_ipv4PayloadTruncated': 'true',
  });
}

CaptureDecodedPacket _decodeV6(
  Uint8List b,
  int p,
  String sm,
  String dm,
  _PacketFactory r,
  void Function(int, int) bounds,
) {
  int? ipProtocol;
  CaptureDecodedPacket out(
    String proto,
    String s,
    String d,
    String text, [
    Map<String, String> details = const {},
    int? sp,
    int? dp,
    int? type,
  ]) => r(
    proto,
    s,
    d,
    text,
    details,
    sp,
    dp,
    6,
    type,
    s == sm && d == dm ? null : s,
    s == sm && d == dm ? null : d,
    ipProtocol,
  );
  if (b.length < p + 40 || b[p] >> 4 != 6) {
    return r(
      'IPv6',
      sm,
      dm,
      'Incomplete or malformed IPv6 header',
      const {},
      null,
      null,
      6,
      null,
      null,
      null,
    );
  }
  final s = formatIpv6Bytes(b, p + 8),
      d = formatIpv6Bytes(b, p + 24),
      end = (p + 40 + _be16(b, p + 4)).clamp(p + 40, b.length).toInt();
  var nh = b[p + 6], q = p + 40, depth = 0;
  // Limit extension traversal so malformed input cannot require unbounded work.
  while (<int>{0, 43, 60, 51, 44, 135, 139, 140}.contains(nh) && depth++ < 8) {
    if (q + 2 > end) {
      ipProtocol = nh;
      return out('IPv6', s, d, 'Incomplete IPv6 extension header');
    }
    final old = nh;
    nh = b[q];
    if (old == 44) {
      if (q + 8 > end) {
        ipProtocol = nh;
        return out('IPv6', s, d, 'Incomplete IPv6 fragment');
      }
      final f = _be16(b, q + 2);
      if ((f & 0xfff8) != 0) {
        return out('IPv6', s, d, 'IPv6 fragment');
      }
      q += 8;
    } else {
      final size = old == 51 ? (b[q + 1] + 2) * 4 : (b[q + 1] + 1) * 8;
      if (q + size > end) {
        ipProtocol = nh;
        return out('IPv6', s, d, 'Incomplete IPv6 extension header');
      }
      q += size;
    }
  }
  if (depth > 8) {
    return out('IPv6', s, d, 'IPv6 extension chain limit');
  }
  ipProtocol = nh;
  bounds(q, end);
  return _decodeTransport(b, q, end, nh, s, d, out, {
    'hopLimit': '${b[p + 7]}',
  });
}

CaptureDecodedPacket _decodeTransport(
  Uint8List b,
  int p,
  int end,
  int proto,
  String s,
  String d,
  _TransportFactory out, [
  Map<String, String> ipDetails = const {},
]) {
  if (proto == 6) {
    if (p + 20 > end) {
      return out('TCP', s, d, 'Incomplete TCP header');
    }
    final sp = _be16(b, p), dp = _be16(b, p + 2), hlen = (b[p + 12] >> 4) * 4;
    if (hlen < 20 || p + hlen > end) {
      return out('TCP', s, d, 'Malformed or incomplete TCP header');
    }
    final f = ((b[p + 12] & 1) << 8) | b[p + 13];
    final flagNames = <String>[
      if ((f & 0x100) != 0) 'NS',
      if ((f & 0x080) != 0) 'CWR',
      if ((f & 0x040) != 0) 'ECE',
      if ((f & 0x020) != 0) 'URG',
      if ((f & 0x010) != 0) 'ACK',
      if ((f & 0x008) != 0) 'PSH',
      if ((f & 0x004) != 0) 'RST',
      if ((f & 0x002) != 0) 'SYN',
      if ((f & 0x001) != 0) 'FIN',
    ];
    return out(
      'TCP',
      s,
      d,
      'TCP $sp → $dp',
      {
        'headerLength': '$hlen',
        'sequence': '${_u32be(b, p + 4)}',
        'acknowledgment': '${_u32be(b, p + 8)}',
        'window': '${_be16(b, p + 14)}',
        'flags':
            '${flagNames.isEmpty ? 'None' : flagNames.join(', ')} (0x${f.toRadixString(16).padLeft(3, '0')})',
        ...ipDetails,
      },
      sp,
      dp,
    );
  }
  if (proto == 17) {
    if (p + 8 > end) {
      return out('UDP', s, d, 'Incomplete UDP header');
    }
    final sp = _be16(b, p), dp = _be16(b, p + 2), len = _be16(b, p + 4);
    if (len < 8) {
      return out('UDP', s, d, 'Malformed UDP length');
    }
    final details = {
      'length': '$len',
      ...Map.fromEntries(
        ipDetails.entries.where((e) => e.key != 'ipv4MoreFragments'),
      ),
      if (p + len > end) 'payload': 'Truncated by capture/IP length',
    };
    final udpEnd = (p + len).clamp(p + 8, end).toInt();
    if (sp == 1900 || dp == 1900) {
      if (ipDetails['ipv4MoreFragments'] == 'true') {
        return out(
          'SSDP',
          s,
          d,
          'SSDP UDP $sp → $dp (fragmented payload)',
          details,
          sp,
          dp,
        );
      }
      final payloadEnd = (p + len).clamp(p + 8, end).toInt();
      final available = payloadEnd - (p + 8);
      final prefixEnd = (p + 8 + available.clamp(0, 256)).toInt();
      final text = utf8.decode(
        b.sublist(p + 8, prefixEnd),
        allowMalformed: true,
      );
      final lines = text.split(RegExp(r'\r?\n'));
      final first = lines.isEmpty ? '' : lines.first.trim();
      final headers = <String, String>{};
      var completeHeaders = false;
      for (var i = 1; i < lines.length; i++) {
        final line = lines[i];
        if (i == lines.length - 1 && !text.endsWith('\n')) break;
        if (line.isEmpty) {
          completeHeaders = true;
          break;
        }
        final colon = line.indexOf(':');
        if (colon > 0) {
          final key = line.substring(0, colon).trim().toUpperCase();
          if (const {
            'ST',
            'NT',
            'NTS',
            'USN',
            'LOCATION',
            'CACHE-CONTROL',
            'MAN',
          }.contains(key)) {
            headers[key] = line.substring(colon + 1).trim();
          }
        }
      }
      final incomplete = p + len > end || available > 256 || !completeHeaders;
      return out(
        'SSDP',
        s,
        d,
        'SSDP ${first.isEmpty ? '(empty)' : first}${incomplete ? ' (incomplete)' : ''}',
        {
          ...details,
          'startLine': first.isEmpty ? '(unavailable)' : first,
          ...headers.map(
            (k, v) => MapEntry(k.toLowerCase().replaceAll('-', ''), v),
          ),
          if (available > 256) 'payload': 'Display limited to 256 bytes',
        },
        sp,
        dp,
      );
    }
    if ((sp == 67 && (dp == 68 || dp == 67)) || (sp == 68 && dp == 67)) {
      return _decodeDhcpV4(
        b,
        p + 8,
        udpEnd,
        s,
        d,
        sp,
        dp,
        out,
        details,
        ipDetails['ipv4MoreFragments'] == 'true',
      );
    }
    if ((sp == 546 && dp == 547) || (sp == 547 && (dp == 546 || dp == 547))) {
      return _decodeDhcpV6(b, p + 8, udpEnd, s, d, sp, dp, out, details);
    }
    if (sp == 5353 || dp == 5353) {
      if (ipDetails['ipv4MoreFragments'] == 'true') {
        return out(
          'UDP',
          s,
          d,
          'UDP $sp → $dp (fragmented payload)',
          details,
          sp,
          dp,
        );
      }
      final decoded = decodeMdns(b, p + 8, udpEnd);
      final summary = p + len > end && !decoded.summary.contains('(incomplete)')
          ? '${decoded.summary} (incomplete)'
          : decoded.summary;
      return out(
        'mDNS',
        s,
        d,
        summary,
        {...details, ...decoded.details},
        sp,
        dp,
      );
    }
    return out(
      'UDP',
      s,
      d,
      p + len > end ? 'UDP $sp → $dp (payload incomplete)' : 'UDP $sp → $dp',
      details,
      sp,
      dp,
    );
  }
  if (proto == 2) {
    if (p + 8 > end) return out('IGMP', s, d, 'Incomplete IGMP header');
    final type = b[p], code = b[p + 1];
    final names = const {
      0x11: 'Membership Query',
      0x12: 'Membership Report v1',
      0x16: 'Membership Report v2',
      0x17: 'Leave Group',
      0x22: 'Membership Report v3',
    };
    String ipv4(int o) => '${b[o]}.${b[o + 1]}.${b[o + 2]}.${b[o + 3]}';
    if (type == 0x11) {
      if (p + 12 <= end) {
        final sources = _be16(b, p + 10),
            needed = p + 12 + _be16(b, p + 10) * 4;
        if (needed > end) {
          return out(
            'IGMP',
            s,
            d,
            'Malformed IGMPv3 query (source list truncated)',
            {'type': 'Membership Query (0x11)'},
          );
        }
        return out('IGMP', s, d, 'Membership Query v3 (0x11)', {
          'type': 'Membership Query v3 (0x11)',
          'maxResponseCode': '${b[p + 1]}',
          'groupAddress': ipv4(p + 4),
          'suppress': '${(b[p + 8] & 8) != 0}',
          'robustness': '${b[p + 8] & 7}',
          'queryIntervalCode': '${b[p + 9]}',
          'sourceCount': '$sources',
        });
      }
      if (end - p != 8 || ipDetails['_ipv4PayloadTruncated'] == 'true') {
        return out('IGMP', s, d, 'Incomplete IGMP query (version unavailable)');
      }
      final version = code == 0 ? 'v1' : 'v2';
      return out('IGMP', s, d, 'Membership Query $version (0x11)', {
        'type': 'Membership Query $version (0x11)',
        'maxResponseCode':
            '$code (0x${code.toRadixString(16).padLeft(2, '0')})',
        'groupAddress': ipv4(p + 4),
      });
    }
    final group = type == 0x22 ? null : ipv4(p + 4);
    final name = names[type] ?? 'Unknown message';
    if (type == 0x22) {
      final count = _be16(b, p + 6);
      var q = p + 8;
      for (var i = 0; i < count; i++) {
        if (q + 8 > end) {
          return out(
            'IGMP',
            s,
            d,
            'Malformed IGMPv3 report (group record truncated)',
            {'type': 'Membership Report v3 (0x22)', 'groupCount': '$count'},
          );
        }
        final sources = _be16(b, q + 2), aux = b[q + 1];
        q += 8 + sources * 4 + aux * 4;
        if (q > end) {
          return out(
            'IGMP',
            s,
            d,
            'Malformed IGMPv3 report (record data truncated)',
            {'type': 'Membership Report v3 (0x22)', 'groupCount': '$count'},
          );
        }
      }
      final groups = <String>[];
      q = p + 8;
      for (var i = 0; i < count; i++) {
        groups.add(ipv4(q + 4));
        q += 8 + _be16(b, q + 2) * 4 + b[q + 1] * 4;
      }
      return out('IGMP', s, d, '$name (0x22)', {
        'type': '$name (0x22)',
        'reserved': '0x${_be16(b, p + 4).toRadixString(16).padLeft(4, '0')}',
        'groupCount': '$count',
        if (groups.isNotEmpty) 'groupAddresses': groups.join(', '),
      });
    }
    return out(
      'IGMP',
      s,
      d,
      '$name (0x${type.toRadixString(16).padLeft(2, '0')})',
      {
        'type': '$name (0x${type.toRadixString(16).padLeft(2, '0')})',
        'maxResponseCode':
            '$code (0x${code.toRadixString(16).padLeft(2, '0')})',
        'groupAddress': group!,
      },
    );
  }
  if (proto == 1 || proto == 58) {
    if (p + 4 > end) {
      return out(
        proto == 1 ? 'ICMP' : 'ICMPv6',
        s,
        d,
        'Incomplete ICMP header',
      );
    }
    final type = b[p], code = b[p + 1];
    final isV6 = proto == 58;
    final typeName = (isV6 ? _icmpV6Types : _icmpV4Types)[type];
    final codeName =
        (isV6 ? _icmpV6Codes : _icmpV4Codes)[type]?[code] ??
        (code == 0 &&
                (type == 0 ||
                    type == 8 ||
                    type == 128 ||
                    type == 129 ||
                    (isV6 && type >= 133 && type <= 137) ||
                    (isV6 && type == 2))
            ? 'No Code'
            : null);
    return out(
      isV6 ? 'ICMPv6' : 'ICMP',
      s,
      d,
      '${isV6 ? 'ICMPv6' : 'ICMPv4'} ${typeName ?? 'Unknown type'} (type $type)',
      {
        'code':
            '${codeName ?? 'Unknown code'} (0x${code.toRadixString(16).padLeft(2, '0')})',
        'icmpType':
            '${typeName ?? 'Unknown type'} (0x${type.toRadixString(16).padLeft(2, '0')})',
        ...ipDetails,
      },
      null,
      null,
      type,
    );
  }
  if (proto == 89) {
    final decoded = decodeOspf(b, p, end);
    return out(decoded.protocol, s, d, decoded.summary, {
      ...decoded.details,
      ...ipDetails,
    });
  }
  return out(
    proto == 59 ? 'IPv6' : 'IP',
    s,
    d,
    'Protocol ${captureIpProtocolLabel(proto)}',
    ipDetails,
  );
}

int _u32be(List<int> b, int p) =>
    (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3];

// Names follow the IANA protocol and ICMP/DHCP parameter registries.
// https://www.iana.org/assignments/protocol-numbers
// https://www.iana.org/assignments/icmp-parameters
// https://www.iana.org/assignments/icmpv6-parameters
// https://www.iana.org/assignments/bootp-dhcp-parameters
// https://www.iana.org/assignments/dhcpv6-parameters
const _icmpV4Types = <int, String>{
  0: 'Echo Reply',
  3: 'Destination Unreachable',
  4: 'Source Quench',
  5: 'Redirect',
  8: 'Echo Request',
  9: 'Router Advertisement',
  10: 'Router Solicitation',
  11: 'Time Exceeded',
  12: 'Parameter Problem',
  13: 'Timestamp Request',
  14: 'Timestamp Reply',
};
const _icmpV4Codes = <int, Map<int, String>>{
  3: {
    0: 'Network Unreachable',
    1: 'Host Unreachable',
    3: 'Port Unreachable',
    4: 'Fragmentation Needed',
  },
  5: {
    0: 'Redirect for Network',
    1: 'Redirect for Host',
    3: 'Redirect for TOS/Host',
  },
  11: {0: 'TTL Exceeded', 1: 'Fragment Reassembly Time Exceeded'},
  12: {
    0: 'Pointer Indicates Error',
    1: 'Missing Required Option',
    2: 'Bad Length',
  },
};
const _icmpV6Types = <int, String>{
  1: 'Destination Unreachable',
  2: 'Packet Too Big',
  3: 'Time Exceeded',
  4: 'Parameter Problem',
  128: 'Echo Request',
  129: 'Echo Reply',
  133: 'Router Solicitation',
  134: 'Router Advertisement',
  135: 'Neighbor Solicitation',
  136: 'Neighbor Advertisement',
  137: 'Redirect',
};
const _icmpV6Codes = <int, Map<int, String>>{
  1: {
    0: 'No Route',
    1: 'Administratively Prohibited',
    3: 'Address Unreachable',
    4: 'Port Unreachable',
  },
  3: {0: 'Hop Limit Exceeded', 1: 'Fragment Reassembly Time Exceeded'},
  4: {
    0: 'Erroneous Header Field',
    1: 'Unrecognized Next Header',
    2: 'Unrecognized IPv6 Option',
  },
};

String _ipv6Address(List<int> b, int p) => formatIpv6Bytes(b, p);

const _ipProtocolNames = <int, String>{
  1: 'ICMP',
  2: 'IGMP',
  4: 'IPv4 encapsulation',
  6: 'TCP',
  17: 'UDP',
  41: 'IPv6 encapsulation',
  43: 'IPv6 routing',
  44: 'IPv6 fragment',
  47: 'GRE',
  50: 'ESP',
  51: 'AH',
  58: 'ICMPv6',
  59: 'IPv6 no next header',
  60: 'IPv6 destination options',
  89: 'OSPF',
  132: 'SCTP',
};

/// Returns the known name for an IP protocol number, or its numeric label.
String captureIpProtocolLabel(int number) =>
    '${_ipProtocolNames[number] ?? 'Unknown'} (0x${number.toRadixString(16).padLeft(2, '0')})';
