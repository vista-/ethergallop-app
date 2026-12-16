import '../../fixtures/report_frames.dart';

import 'package:ethergallop/data/ble/generated/report.pb.dart';
import 'package:ethergallop/data/ble/report_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all shared notification bytes and ProtoJSON fields match', () {
    for (final e in [
      ...fixture['initial'],
      ...fixture['dualStack'],
      ...fixture['linkLoss'],
      fixture['lldpWithdrawal'],
    ]) {
      final transfer = ReportTransfer(e['mtu'] - 3);
      final frames = (e['frames'] as List).cast<String>();
      for (final f in frames.reversed.skip(1)) {
        expect(transfer.add(hexBytes(f)), isNull);
      }
      final result = transfer.add(hexBytes(frames.last))!;
      expect(result.id, e['section']);
      expect(result.revision, e['revision']);
      final expected = Section()..mergeFromProto3Json(e['expected']);
      expect(result.value, expected);
      expect(result.value.isFrozen, isTrue);
    }
  });
  test('refresh requests are exact and invalid IDs cannot be written', () {
    expect(refreshRequest(0), hexBytes(fixture['refreshAll']));
    expect(refreshRequest(6), hexBytes(fixture['refreshLldp']));
    expect(() => refreshRequest(9), throwsRangeError);
    for (final invalid in fixture['invalidWrites']) {
      for (var id = 0; id <= 8; id++) {
        expect(refreshRequest(id), isNot(hexBytes(invalid)));
      }
    }
  });
  test('interleaving, identical overlap, stale and wrapped revisions', () {
    final t = ReportTransfer(20);
    final first = frame(5, 0xffffffff, [72], size: 2);
    expect(t.add(first), isNull);
    expect(t.add(frame(6, 4, [72, 1]))!.value.clear_9, isTrue);
    expect(t.add(first), isNull);
    expect(t.add(frame(5, 0xffffffff, [1], offset: 1, size: 2))!.id, 5);
    expect(() => t.add(frame(5, 0, [72, 1])), throwsFormatException);
    expect(t.add(frame(5, 1, [72, 1]))!.revision, 1);
    expect(() => t.add(frame(5, 0x80000001, [72, 1])), throwsFormatException);
    expect(t.add(first), isNull);
  });
  test('reject invalid ranges, conflicting bytes and invalid oneofs', () {
    final t = ReportTransfer(20);
    for (final b in [
      <int>[],
      frame(1, 1, []),
      frame(9, 1, [72, 1]),
      frame(5, 1, [72, 1])..[0] = 2,
      frame(5, 1, [1], size: 8193),
      frame(5, 1, [1], size: 0),
      frame(5, 1, [1], offset: 1),
      frame(5, 1, List.filled(11, 0)),
      frame(4, 1, [72, 1]),
      frame(5, 1, [72, 0]),
      frame(6, 1, [10, 0]),
      frame(6, 1, [10]),
    ]) {
      expect(() => t.add(b), throwsA(isA<Exception>()));
    }
    t.add(frame(5, 2, [72], size: 2));
    expect(() => t.add(frame(5, 2, [1], size: 2)), throwsFormatException);
    t.add(frame(5, 3, [72], size: 2));
    expect(() => t.add(frame(5, 3, [72], size: 3)), throwsFormatException);
    expect(t.add(frame(5, 4, [72], size: 8192)), isNull);
  });
}
