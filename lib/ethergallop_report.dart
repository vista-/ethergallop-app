import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

class EtherGallopReport {
  const EtherGallopReport({required this.revision, required this.data});

  final int revision;
  final Map<String, dynamic> data;

  bool get linkUp => data['linkUp'] as bool;
  bool get ipv4Configured => data['ipv4Configured'] as bool;

  Map<String, dynamic>? section(String name) {
    final value = data[name];
    return value is Map<String, dynamic> ? value : null;
  }

  factory EtherGallopReport.fromBytes(List<int> bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Report envelope must be a JSON object.');
    }
    if (decoded['version'] != 1) {
      throw FormatException('Unsupported report version: ${decoded['version']}');
    }

    final revision = decoded['revision'];
    final data = decoded['data'];
    if (revision is! int || revision < 0 || data is! Map<String, dynamic>) {
      throw const FormatException('Report envelope has invalid revision or data.');
    }
    if (data['linkUp'] is! bool || data['ipv4Configured'] is! bool) {
      throw const FormatException('Report data has invalid link state.');
    }

    return EtherGallopReport(revision: revision, data: data);
  }
}

class ReportTransferDescriptor {
  const ReportTransferDescriptor({
    required this.revision,
    required this.chunkCount,
    required this.totalLength,
  });

  final int revision;
  final int chunkCount;
  final int totalLength;

  factory ReportTransferDescriptor.parse(List<int> bytes) {
    if (bytes.length != 12) {
      throw const FormatException('Report descriptor must be 12 bytes.');
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    if (data.getUint16(4, Endian.little) != 0xffff) {
      throw const FormatException('Invalid report descriptor index.');
    }

    final descriptor = ReportTransferDescriptor(
      revision: data.getUint32(0, Endian.little),
      chunkCount: data.getUint16(6, Endian.little),
      totalLength: data.getUint32(8, Endian.little),
    );
    if (descriptor.chunkCount == 0 ||
        descriptor.totalLength == 0 ||
        descriptor.totalLength > 1024 * 1024 ||
        descriptor.chunkCount > descriptor.totalLength) {
      throw const FormatException('Invalid report descriptor size.');
    }
    return descriptor;
  }
}

class ReportChunkFrame {
  const ReportChunkFrame({
    required this.revision,
    required this.index,
    required this.chunkCount,
    required this.totalLength,
    required this.payload,
  });

  final int revision;
  final int index;
  final int chunkCount;
  final int totalLength;
  final List<int> payload;

  bool get isStale => chunkCount == 0;

  factory ReportChunkFrame.parse(List<int> bytes) {
    if (bytes.length < 12) {
      throw const FormatException('Report chunk frame must be at least 12 bytes.');
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final frame = ReportChunkFrame(
      revision: data.getUint32(0, Endian.little),
      index: data.getUint16(4, Endian.little),
      chunkCount: data.getUint16(6, Endian.little),
      totalLength: data.getUint32(8, Endian.little),
      payload: bytes.sublist(12),
    );
    if (frame.isStale) {
      if (frame.payload.isNotEmpty) {
        throw const FormatException('Invalid stale report frame.');
      }
    } else if (frame.index >= frame.chunkCount || frame.totalLength == 0) {
      throw const FormatException('Invalid report chunk header.');
    }
    return frame;
  }
}

class ReportProtocol {
  static const maximumReportLength = 1024 * 1024;

  static Future<ReportChunkFrame> requestChunk({
    required Stream<ReportChunkFrame> frames,
    required int revision,
    required int index,
    required Future<void> Function() sendRequest,
    Duration timeout = const Duration(seconds: 8),
    int maxRetries = 2,
  }) async {
    if (maxRetries < 0) {
      throw ArgumentError.value(maxRetries, 'maxRetries');
    }
    for (var attempt = 0; ; attempt++) {
      final response = Completer<ReportChunkFrame>();
      final subscription = frames.listen((frame) {
        if (!response.isCompleted &&
            (frame.isStale ||
                frame.revision != revision ||
                (frame.revision == revision && frame.index == index))) {
          response.complete(frame);
        }
      }, onError: (Object error, StackTrace stackTrace) {
        if (!response.isCompleted) {
          response.completeError(error, stackTrace);
        }
      });
      try {
        await sendRequest();
        return await response.future.timeout(timeout);
      } on TimeoutException {
        if (attempt >= maxRetries) {
          throw TimeoutException(
            'Report chunk $index timed out after ${attempt + 1} attempts.',
          );
        }
      } finally {
        await subscription.cancel();
      }
    }
  }

  static List<int> chunkRequest(int revision, int index) {
    final data = ByteData(6)
      ..setUint32(0, revision, Endian.little)
      ..setUint16(4, index, Endian.little);
    return data.buffer.asUint8List();
  }

  static EtherGallopReport assemble(
    ReportTransferDescriptor descriptor,
    Iterable<ReportChunkFrame> frames,
  ) {
    if (descriptor.totalLength > maximumReportLength) {
      throw const FormatException('Report exceeds the supported size.');
    }

    final chunks = List<List<int>?>.filled(descriptor.chunkCount, null);
    for (final frame in frames) {
      if (frame.isStale ||
          frame.revision != descriptor.revision ||
          frame.chunkCount != descriptor.chunkCount ||
          frame.totalLength != descriptor.totalLength ||
          frame.index >= chunks.length ||
          chunks[frame.index] != null) {
        throw const FormatException('Report chunks do not match the descriptor.');
      }
      chunks[frame.index] = frame.payload;
    }
    if (chunks.any((chunk) => chunk == null)) {
      throw const FormatException('Report is missing one or more chunks.');
    }

    final bytes = chunks.expand((chunk) => chunk!).toList(growable: false);
    if (bytes.length != descriptor.totalLength) {
      throw const FormatException('Report byte length does not match descriptor.');
    }
    final report = EtherGallopReport.fromBytes(bytes);
    if (report.revision != descriptor.revision) {
      throw const FormatException('Report revision does not match descriptor.');
    }
    return report;
  }
}
