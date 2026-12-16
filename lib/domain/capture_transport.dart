import 'dart:typed_data';

const int _u32 = 0xffffffff;

int _u16(List<int> b, int o) => b[o] | (b[o + 1] << 8);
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
