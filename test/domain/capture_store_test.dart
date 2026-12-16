import 'dart:typed_data';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/capture_store.dart';
import 'package:flutter_test/flutter_test.dart';

CaptureRecord _record(int sequence, int timestampUs) => CaptureRecord(
  sequence: sequence,
  timestampUs: timestampUs,
  originalLength: 1,
  direction: 0,
  truncated: false,
  bytes: Uint8List.fromList([sequence & 0xff]),
);

void main() {
  test('record snapshots stay immutable and are reused until a write', () {
    final store = CaptureStore();
    final first = store.records;
    expect(store.records, same(first));
    store.add(_record(1, 1), deviceId: 'a');
    expect(first, isEmpty);
    final after = store.records;
    expect(after, hasLength(1));
    expect(() => after.clear(), throwsUnsupportedError);
    final epoch = store.epoch;
    store.connectDevice('b');
    expect(store.epoch, greaterThan(epoch));
    expect(store.records, isEmpty);
  });

  test('keeps the newest 2000 records and preserves the first timestamp', () {
    final store = CaptureStore();
    for (var index = 0; index <= CaptureStore.maximumRecords; index++) {
      final timestamp = index == 0 ? 500 : (index == 1 ? 100 : index * 10);
      store.add(_record(index, timestamp), deviceId: 'device-a');
    }

    expect(store.records, hasLength(2000));
    expect(store.records.first.sequence, 1);
    expect(store.records.last.sequence, 2000);
    expect(store.firstTimestampUs, 500);
    expect(store.evicted, 1);
  });

  test('clears rows when ownership moves to another device or session', () {
    final store = CaptureStore()
      ..add(_record(1, 100), deviceId: 'device-a')
      ..connectDevice('device-b');
    expect(store.records, isEmpty);
    expect(store.firstTimestampUs, isNull);
    expect(store.evicted, 0);

    store
      ..add(_record(2, 200), deviceId: 'device-b')
      ..startReportedSession('device-b');
    expect(store.records, isEmpty);
    expect(store.firstTimestampUs, isNull);
  });

  test(
    'preserves counters across reassembly reset and clears them on start',
    () {
      final store = CaptureStore();
      store.reassembler
        ..discardedBatches = 2
        ..malformedBatches = 3
        ..batchGaps = 4
        ..recordGaps = 5;

      store.resetReassembly(preserveCounters: true, sessionId: 7);
      expect(store.discardedBatches, 2);
      expect(store.malformedBatches, 3);
      expect(store.batchGaps, 4);
      expect(store.recordGaps, 5);

      store.resetForStart();
      expect(store.discardedBatches, 0);
      expect(store.malformedBatches, 0);
      expect(store.batchGaps, 0);
      expect(store.recordGaps, 0);
    },
  );
}
