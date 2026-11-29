import 'package:ethergallop/domain/ethergallop_report.dart';

/// Coordinates chunk retries, revision changes, and report assembly.
class ReportTransfer {
  /// Downloads one report snapshot while the caller's connection stays current.
  ///
  /// Returns null when the connection changes or no fresh descriptor is available.
  /// Throws transfer errors so the BLE client can keep its existing error messages.
  static Future<EtherGallopReport?> download(
    ReportTransferDescriptor descriptor, {
    required int staleRetries,
    required bool Function() isCurrent,
    required bool Function() notificationsReady,
    required int? Function() sessionRevision,
    required Future<ReportTransferDescriptor?> Function() readLatestDescriptor,
    required Future<ReportChunkFrame> Function(int revision, int index)
    requestChunk,
    required void Function(String message) trace,
  }) async {
    if (!notificationsReady()) {
      throw StateError('Report notifications are not enabled.');
    }
    var currentDescriptor = descriptor;
    for (var restart = staleRetries; ; restart++) {
      final frames = <ReportChunkFrame>[];
      var restartTransfer = false;
      for (var index = 0; index < currentDescriptor.chunkCount; index++) {
        if (!isCurrent()) return null;
        if (!notificationsReady()) {
          throw StateError('Report notifications are not enabled.');
        }
        if (sessionRevision() != currentDescriptor.revision) {
          if (restart >= 2) {
            throw StateError('Report changed repeatedly during transfer.');
          }
          final latest = await readLatestDescriptor();
          if (!isCurrent() || latest == null) return null;
          currentDescriptor = latest;
          restartTransfer = true;
          break;
        }
        final frame = await requestChunk(currentDescriptor.revision, index);
        if (!isCurrent()) return null;
        trace(
          'response index=$index revision=${frame.revision} '
          'stale=${frame.isStale} bytes=${frame.payload.length}',
        );
        if (frame.isStale || frame.revision != currentDescriptor.revision) {
          if (restart >= 2) {
            throw StateError('Report changed repeatedly during transfer.');
          }
          final latest = await readLatestDescriptor();
          if (!isCurrent() || latest == null) return null;
          currentDescriptor = latest;
          trace('restarting from revision ${currentDescriptor.revision}');
          restartTransfer = true;
          break;
        }
        frames.add(frame);
      }

      if (restartTransfer) continue;
      if (isCurrent()) {
        final report = ReportProtocol.assemble(currentDescriptor, frames);
        trace('assembled revision=${report.revision}');
        return report;
      }
      return null;
    }
  }
}
