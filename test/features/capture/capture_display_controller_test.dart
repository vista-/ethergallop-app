import 'dart:typed_data';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/capture/capture_display_controller.dart';
import 'package:flutter_test/flutter_test.dart';

CaptureRecord _record(int sequence) => CaptureRecord(
  sequence: sequence,
  timestampUs: sequence,
  originalLength: 1,
  direction: 0,
  truncated: false,
  bytes: Uint8List(1),
);

CaptureDecodedPacket _decode(CaptureRecord record) => CaptureDecodedPacket(
  protocol: record.sequence.isEven ? 'TCP' : 'UDP',
  source: '',
  destination: '',
  summary: '',
  details: const {},
);

void main() {
  test('filter errors keep the last valid filter', () {
    final controller = CaptureDisplayController();
    final records = [_record(1), _record(2)];

    controller.setFilter('tcp');
    expect(
      controller.displayedRecords(records, _decode).map((r) => r.sequence),
      [2],
    );

    controller.setFilter('tcp &&');
    expect(controller.filterError, isNotNull);
    expect(
      controller.displayedRecords(records, _decode).map((r) => r.sequence),
      [2],
    );

    controller.setFilter('');
    expect(controller.filterError, isNull);
  });

  test('paused rows keep order and resume with the newest records', () {
    final controller = CaptureDisplayController();
    final records = [_record(1), _record(2), _record(3)];

    expect(
      controller.displayedRecords(records, _decode).map((r) => r.sequence),
      [3, 2, 1],
    );
    controller.pause(records);
    records.add(_record(4));
    expect(controller.isPaused, isTrue);
    expect(
      controller.displayedRecords(records, _decode).map((r) => r.sequence),
      [3, 2, 1],
    );

    controller.resume();
    expect(controller.isPaused, isFalse);
    expect(
      controller.displayedRecords(records, _decode).map((r) => r.sequence),
      [4, 3, 2, 1],
    );
  });
}
