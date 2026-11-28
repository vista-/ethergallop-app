import 'dart:typed_data';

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

class CaptureStatus {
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

  final bool active;
  final int sessionId,
      observed,
      queued,
      overflowDropped,
      transmitted,
      transportDiscarded,
      queueDepth,
      queueCapacity;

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

class CaptureRecord {
  CaptureRecord({
    required this.sequence,
    required this.timestampUs,
    required this.originalLength,
    required this.direction,
    required bool truncated,
    required Uint8List bytes,
  }) : truncated = truncated || bytes.length < originalLength,
       bytes = Uint8List.fromList(bytes);
  final int sequence, timestampUs, originalLength, direction;
  final bool truncated;
  final Uint8List bytes;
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

class CaptureReassembler {
  CaptureReassembler({this.timeout = const Duration(seconds: 5)});
  final Duration timeout;
  final Map<String, _Assembly> _assemblies = {};
  final Set<String> _completed = {};
  final List<String> _recentCompleted = [];
  int? _sessionId, _lastBatch, _lastRecord;
  int discardedBatches = 0, malformedBatches = 0, batchGaps = 0, recordGaps = 0;
  int get assemblyCount => _assemblies.length;

  void reset({int? sessionId}) {
    _assemblies.clear();
    _completed.clear();
    _recentCompleted.clear();
    _lastBatch = null;
    _lastRecord = null;
    _sessionId = sessionId;
    discardedBatches = malformedBatches = batchGaps = recordGaps = 0;
  }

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
      if (captured > 256 ||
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

class CaptureDecodedPacket {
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
  });
  final String protocol, source, destination, summary;
  final Map<String, String> details;
  final int? sourcePort, destinationPort, ipVersion, icmpType;
  final String? sourceAddress, destinationAddress;
  final String? sourceMac, destinationMac;
  final int? ipProtocol;
}

CaptureDecodedPacket decodeCapturePacket(CaptureRecord record) {
  final b = record.bytes;
  String mac(int o) => b
      .skip(o)
      .take(6)
      .map((v) => v.toRadixString(16).padLeft(2, '0'))
      .join(':');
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
  while ((type == 0x8100 || type == 0x88a8 || type == 0x9100) &&
      vlanDepth < 4) {
    if (b.length < p + 4) {
      return result('VLAN', srcMac, dstMac, 'Incomplete VLAN header');
    }
    type = _be16(b, p + 2);
    p += 4;
    vlanDepth++;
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
          : 'operation $op'}',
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
    return out('IPv4', s, d, 'IPv4 fragment', {
      'fragmentOffset': '${frag & 0x1fff}',
    });
  }
  return _decodeTransport(b, q, end, proto, s, d, out, {'ttl': '${b[p + 8]}'});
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
  String addr(int o) {
    final a = <String>[];
    for (var i = 0; i < 16; i += 2) {
      a.add(_be16(b, o + i).toRadixString(16));
    }
    return a.join(':');
  }

  final s = addr(p + 8),
      d = addr(p + 24),
      end = (p + 40 + _be16(b, p + 4)).clamp(p + 40, b.length).toInt();
  var nh = b[p + 6], q = p + 40, depth = 0;
  while (<int>{0, 43, 60, 51, 44, 135, 139, 140}.contains(nh) && depth++ < 8) {
    if (q + 2 > end) {
      return out('IPv6', s, d, 'Incomplete IPv6 extension header');
    }
    final old = nh;
    nh = b[q];
    if (old == 44) {
      if (q + 8 > end) {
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
        'flags': '0x${f.toRadixString(16)}',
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
    final details = {'length': '$len', ...ipDetails};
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
  if (proto == 1 || proto == 58) {
    if (p + 4 > end) {
      return out(
        proto == 1 ? 'ICMP' : 'ICMPv6',
        s,
        d,
        'Incomplete ICMP header',
      );
    }
    final type = b[p];
    return out(
      proto == 1 ? 'ICMP' : 'ICMPv6',
      s,
      d,
      'ICMP type $type',
      {'code': '${b[p + 1]}', ...ipDetails},
      null,
      null,
      type,
    );
  }
  return out(proto == 59 ? 'IPv6' : 'IP', s, d, 'Protocol $proto', ipDetails);
}

int _u32be(List<int> b, int p) =>
    (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3];
