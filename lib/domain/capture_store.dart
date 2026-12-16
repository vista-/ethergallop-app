import 'dart:collection';

import 'package:ethergallop/domain/capture.dart';

/// Stores capture rows and keeps counters across reassembly resets.
class CaptureStore {
  /// Maximum number of records retained by the store.
  static const maximumRecords = 2000;

  final _records = ListQueue<CaptureRecord>();
  List<CaptureRecord>? _snapshot;
  int epoch = 0;
  final CaptureReassembler reassembler = CaptureReassembler();
  String? _deviceId;
  int? _firstTimestampUs;
  int _evicted = 0;
  int _discardedBatchesBase = 0;
  int _malformedBatchesBase = 0;
  int _batchGapsBase = 0;
  int _recordGapsBase = 0;

  /// Returns a read-only snapshot of stored records.
  List<CaptureRecord> get records => _snapshot ??= List.unmodifiable(_records);

  /// Timestamp of the first record added since the last row clear.
  int? get firstTimestampUs => _firstTimestampUs;

  /// Number of records removed after the store reached its limit.
  int get evicted => _evicted;

  /// Total discarded batches, including incomplete batches at reset.
  int get discardedBatches =>
      _discardedBatchesBase + reassembler.discardedBatches;

  /// Total malformed batches across reassembly resets.
  int get malformedBatches =>
      _malformedBatchesBase + reassembler.malformedBatches;

  /// Total batch sequence gaps across reassembly resets.
  int get batchGaps => _batchGapsBase + reassembler.batchGaps;

  /// Total record sequence gaps across reassembly resets.
  int get recordGaps => _recordGapsBase + reassembler.recordGaps;

  /// Clears rows only when they belong to a different connected device.
  void connectDevice(String id) {
    if (_deviceId != null && _deviceId != id) {
      clear(deviceId: id);
      resetForStart();
    }
  }

  /// Clears rows when a newly started capture reports a different session.
  void startReportedSession(String id) => clear(deviceId: id);

  /// Adds one record and evicts the oldest row when the store is full.
  void add(CaptureRecord record, {required String? deviceId}) {
    _deviceId ??= deviceId;
    _firstTimestampUs ??= record.timestampUs;
    if (_records.length == maximumRecords) {
      _records.removeFirst();
      _evicted++;
    }
    _snapshot = null;
    _records.add(record);
  }

  /// Clears rows and records the device that owns the next capture session.
  void clear({required String? deviceId}) {
    epoch++;
    _snapshot = null;
    _records.clear();
    _firstTimestampUs = null;
    _evicted = 0;
    _deviceId = deviceId;
  }

  /// Starts fresh counters and reassembly state for an explicit capture start.
  void resetForStart() {
    _discardedBatchesBase = 0;
    _malformedBatchesBase = 0;
    _batchGapsBase = 0;
    _recordGapsBase = 0;
    reassembler.reset();
  }

  /// Resets reassembly and retains its counters when the current session ends.
  void resetReassembly({required bool preserveCounters, int? sessionId}) {
    if (preserveCounters) {
      _discardedBatchesBase += reassembler.assemblyCount;
      _discardedBatchesBase += reassembler.discardedBatches;
      _malformedBatchesBase += reassembler.malformedBatches;
      _batchGapsBase += reassembler.batchGaps;
      _recordGapsBase += reassembler.recordGaps;
    }
    reassembler.reset(sessionId: sessionId);
  }
}
