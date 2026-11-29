import 'dart:typed_data';
import 'dart:convert';

import 'package:ethergallop/domain/capture_network_protocols.dart';
import 'package:ethergallop/domain/capture_dns.dart';
import 'package:ethergallop/domain/ipv6_format.dart';

const int _u32 = 0xffffffff;

int _u16(List<int> b, int o) => b[o] | (b[o + 1] << 8);
int _be16(List<int> b, int o) => (b[o] << 8) | b[o + 1];
int _u32le(List<int> b, int o) =>
    (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) & _u32;
int _u64le(List<int> b, int o) {
  var n = 0;
  for (var i = 7; i >= 0; i--) {
    n = (n << 8) | b[o + i];
  }
  return n;
}

/// Capture counters and queue state reported by the device.
///
/// [parse] accepts the version 1, 32-byte status payload.
class CaptureStatus {
  /// Creates an immutable snapshot of device capture status.
  const CaptureStatus({
    required this.active,
    required this.sessionId,
    required this.observed,
    required this.queued,
    required this.overflowDropped,
    required this.transmitted,
    required this.transportDiscarded,
    required this.queueDepth,
    required this.queueCapacity,
  });

  /// True while the tester captures packets.
  final bool active;

  /// Identifier of the current capture session.
  final int sessionId;

  /// Number of packets observed by the tester.
  final int observed;

  /// Number of packets added to the tester's capture queue.
  final int queued;

  /// Number of packets lost when the tester queue was full.
  final int overflowDropped;

  /// Number of packets sent from the tester's capture queue.
  final int transmitted;

  /// Number of packets discarded by the transport.
  final int transportDiscarded;

  /// Current number of packets in the tester queue.
  final int queueDepth;

  /// Maximum number of packets that the tester queue can hold.
  final int queueCapacity;

  /// Parses one version 1 capture status payload.
  ///
  /// Throws [FormatException] when its size, version, flags, or queue counts are invalid.
  static CaptureStatus parse(List<int> bytes) {
    if (bytes.length != 32 ||
        bytes[0] != 1 ||
        bytes[1] > 1 ||
        _u16(bytes, 28) > _u16(bytes, 30)) {
      throw FormatException('Invalid capture status');
    }
    return CaptureStatus(
      active: bytes[1] == 1,
      sessionId: _u32le(bytes, 4),
      observed: _u32le(bytes, 8),
      queued: _u32le(bytes, 12),
      overflowDropped: _u32le(bytes, 16),
      transmitted: _u32le(bytes, 20),
      transportDiscarded: _u32le(bytes, 24),
      queueDepth: _u16(bytes, 28),
      queueCapacity: _u16(bytes, 30),
    );
  }
}

/// One captured frame and its device metadata.
///
/// [bytes] contains the captured portion; [originalLength] may be larger.
class CaptureRecord {
  /// Creates a record and copies [bytes] to protect it from caller mutation.
  CaptureRecord({
    required this.sequence,
    required this.timestampUs,
    required this.originalLength,
    required this.direction,
    required bool truncated,
    required Uint8List bytes,
  }) : truncated = truncated || bytes.length < originalLength,
       bytes = Uint8List.fromList(bytes);

  /// Record sequence number supplied by the tester.
  final int sequence;

  /// Device timestamp in microseconds.
  final int timestampUs;

  /// Packet length before capture truncation.
  final int originalLength;

  /// Packet direction code supplied by the tester.
  final int direction;

  /// True when the tester marks truncation or [bytes] is shorter than [originalLength].
  final bool truncated;

  /// Captured packet bytes.
  final Uint8List bytes;

  /// Number of bytes in [bytes].
  int get capturedLength => bytes.length;
}

class _Assembly {
  _Assembly(this.session, this.sequence, this.total, this.created)
    : data = Uint8List(total),
      present = List<bool>.filled(total, false);
  final int session, sequence, total, created;
  final Uint8List data;
  final List<bool> present;
}

/// Reassembles bounded capture fragments into complete records.
///
/// A session change requires [reset]. Incomplete assemblies expire after [timeout].
class CaptureReassembler {
  /// Creates a reassembler with a five-second assembly timeout by default.
  CaptureReassembler({this.timeout = const Duration(seconds: 5)});

  /// Maximum time to hold an incomplete fragment assembly.
  final Duration timeout;
  final Map<String, _Assembly> _assemblies = {};
  final Set<String> _completed = {};
  final List<String> _recentCompleted = [];
  int? _sessionId, _lastBatch, _lastRecord;

  /// Number of incomplete batches discarded during reassembly.
  int discardedBatches = 0;

  /// Number of batches with invalid fragment data.
  int malformedBatches = 0;

  /// Number of missing batch sequence numbers.
  int batchGaps = 0;

  /// Number of missing record sequence numbers.
  int recordGaps = 0;

  /// Number of incomplete batches still held in memory.
  int get assemblyCount => _assemblies.length;

  /// Clears assemblies, sequence history, and counters for a new capture session.
  void reset({int? sessionId}) {
    _assemblies.clear();
    _completed.clear();
    _recentCompleted.clear();
    _lastBatch = null;
    _lastRecord = null;
    _sessionId = sessionId;
    discardedBatches = malformedBatches = batchGaps = recordGaps = 0;
  }

  /// Discards assemblies that have reached [timeout].
  void expire() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final ttl = timeout.inMicroseconds;
    final expired = _assemblies.entries
        .where((e) => now - e.value.created >= ttl)
        .toList();
    for (final e in expired) {
      _assemblies.remove(e.key);
      discardedBatches++;
    }
  }

  /// Adds one fragment and returns records only when a full batch is available.
  ///
  /// Invalid, conflicting, or foreign-session fragments increase discard counts.
  /// Completed duplicate fragments return no records.
  List<CaptureRecord> add(List<int> fragment) {
    expire();
    if (fragment.length < 16 || fragment[0] != 1 || (fragment[1] & 0xfc) != 0) {
      discardedBatches++;
      return const [];
    }
    final flags = fragment[1],
        session = _u32le(fragment, 2),
        seq = _u32le(fragment, 6);
    final offset = _u16(fragment, 10),
        total = _u16(fragment, 12),
        n = fragment.length - 16;
    if (total == 0 ||
        total > 1024 ||
        n == 0 ||
        offset + n > total ||
        ((flags & 1) != 0) != (offset == 0) ||
        ((flags & 2) != 0) != (offset + n == total) ||
        (_sessionId != null && session != _sessionId)) {
      discardedBatches++;
      return const [];
    }
    _sessionId ??= session;
    final key = '$session:$seq';
    if (_completed.contains(key)) return const [];
    var a = _assemblies[key];
    if (a == null) {
      if (_assemblies.length >= 8) {
        // Bound memory when fragments for many batches arrive before completion.
        final oldest = _assemblies.keys.first;
        _assemblies.remove(oldest);
        discardedBatches++;
      }
      a = _Assembly(session, seq, total, DateTime.now().microsecondsSinceEpoch);
      _assemblies[key] = a;
    } else if (a.total != total) {
      _assemblies.remove(key);
      discardedBatches++;
      _rememberCompleted(key);
      return const [];
    }
    for (var i = 0; i < n; i++) {
      final p = offset + i, v = fragment[16 + i];
      if (a.present[p] && a.data[p] != v) {
        _assemblies.remove(key);
        discardedBatches++;
        _rememberCompleted(key);
        return const [];
      }
      a.data[p] = v;
      a.present[p] = true;
    }
    if (a.present.any((v) => !v)) return const [];
    _assemblies.remove(key);
    _rememberCompleted(key);
    try {
      final records = _parseBatch(a.data);
      final previous = _lastBatch;
      if (previous != null) {
        // Half-range ordering handles 32-bit sequence wrap without treating old batches as new.
        final delta = (seq - previous) & _u32;
        if (delta > 0 && delta < 0x80000000) {
          if (delta > 1) batchGaps += delta - 1;
          _lastBatch = seq;
        }
      } else {
        _lastBatch = seq;
      }
      return records;
    } on FormatException {
      malformedBatches++;
      return const [];
    }
  }

  void _rememberCompleted(String key) {
    _completed.add(key);
    _recentCompleted.add(key);
    if (_recentCompleted.length > 64) {
      _completed.remove(_recentCompleted.removeAt(0));
    }
  }

  List<CaptureRecord> _parseBatch(Uint8List batch) {
    final records = <CaptureRecord>[];
    var p = 0;
    while (p < batch.length) {
      if (batch.length - p < 18) {
        throw const FormatException('Short record header');
      }
      final seq = _u32le(batch, p), timestamp = _u64le(batch, p + 4);
      final original = _u16(batch, p + 12), captured = _u16(batch, p + 14);
      final direction = batch[p + 16], flags = batch[p + 17];
      if (captured > 384 ||
          captured > original ||
          direction > 1 ||
          (flags & 0xfe) != 0 ||
          captured > batch.length - p - 18) {
        throw const FormatException('Invalid record');
      }
      records.add(
        CaptureRecord(
          sequence: seq,
          timestampUs: timestamp,
          originalLength: original,
          direction: direction,
          truncated: (flags & 1) != 0 || captured < original,
          bytes: Uint8List.sublistView(batch, p + 18, p + 18 + captured),
        ),
      );
      p += 18 + captured;
    }
    var previous = _lastRecord;
    for (final record in records) {
      final seq = record.sequence;
      if (previous == null) {
        previous = seq;
        continue;
      }
      final delta = (seq - previous) & _u32;
      if (delta > 0 && delta < 0x80000000) {
        if (delta > 1) recordGaps += delta - 1;
        previous = seq;
      }
    }
    _lastRecord = previous;
    return records;
  }
}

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
  if (type == 0x0800) return _decodeV4(b, p, srcMac, dstMac, result);
  if (type == 0x86dd) return _decodeV6(b, p, srcMac, dstMac, result);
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
  if (depth >= 8) {
    return out('IPv6', s, d, 'IPv6 extension chain limit');
  }
  ipProtocol = nh;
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
  if (code == 1 || code == 54)
    return value.length == 4 ? value.join('.') : malformed();
  if (code == 3 || code == 6)
    return value.isNotEmpty && value.length % 4 == 0
        ? _ipv4Options(value)
        : malformed();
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
  if (code == 23)
    return value.isNotEmpty && value.length % 16 == 0
        ? List.generate(
            value.length ~/ 16,
            (i) => _ipv6Address(value, i * 16),
          ).join(', ')
        : malformed();
  if (code == 7) return value.length == 1 ? '${value[0]}' : malformed();
  if (code == 8) return value.length == 2 ? '${_be16(value, 0)}' : malformed();
  if (code == 6)
    return value.isNotEmpty && value.length % 2 == 0
        ? List.generate(value.length ~/ 2, (i) {
            final n = _be16(value, i * 2);
            return '${_dhcp6Options[n] ?? 'Option $n'} (0x${n.toRadixString(16).padLeft(4, '0')})';
          }).join(', ')
        : malformed();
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
