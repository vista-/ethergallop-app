import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/capture_filter.dart';

/// Owns the capture page's filter and paused packet selection.
class CaptureDisplayController {
  static const _limit = 2000;
  int _pausedEpoch = 0;
  CaptureFilter? _filter;
  String? _filterError;
  List<CaptureRecord>? _pausedRecords;

  /// Returns the latest filter error, or null when the input is valid.
  String? get filterError => _filterError;

  /// Returns whether the controller holds a paused packet snapshot.
  bool get isPaused => _pausedRecords != null;

  /// Parses [value] and keeps the previous filter when parsing fails.
  void setFilter(String value) {
    try {
      _filter = value.trim().isEmpty ? null : CaptureFilter.parse(value);
      _filterError = null;
    } on FormatException catch (error) {
      _filterError = error.message;
    }
  }

  /// Holds the newest 2,000 records in display order until [resume] runs.
  void pause(List<CaptureRecord> records, {int epoch = 0}) {
    _pausedEpoch = epoch;
    _pausedRecords ??= records.reversed.take(_limit).toList(growable: false);
  }

  /// Returns the display to the newest live records.
  void resume() {
    _pausedRecords = null;
  }

  /// Returns records in display order after applying the filter and 2,000-row limit.
  List<CaptureRecord> displayedRecords(
    List<CaptureRecord> records,
    CaptureDecodedPacket Function(CaptureRecord) decode, {
    int epoch = 0,
  }) {
    if (_pausedEpoch != epoch) resume();
    return (_pausedRecords ?? records.reversed)
        .take(_limit)
        .where(
          (record) =>
              _filter == null || _filter!.matches(record, decode(record)),
        )
        .toList(growable: false);
  }
}
