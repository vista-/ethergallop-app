import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

/// Holds a validated report envelope and its raw data sections.
///
/// Use [fromBytes] for decoded device data. Keep [data] for compatibility
/// with report fields that do not have typed accessors.
class EtherGallopReport {
  /// Creates a report from an already validated revision and data map.
  const EtherGallopReport({
    required this.revision,
    required this.data,
    this.version = 1,
  });

  /// Identifies the report snapshot used by chunk transfer.
  final int revision;

  /// Report schema version.
  final int version;

  /// Stores report fields as decoded JSON values.
  final Map<String, dynamic> data;

  /// Whether the tester reports an active Ethernet link.
  bool get linkUp => version == 1
      ? data['linkUp'] as bool
      : section('connection')!['linkUp'] as bool;

  /// Whether the tester reports a configured IPv4 address.
  bool get ipv4Configured => version == 1
      ? data['ipv4Configured'] as bool
      : section('connection')!['ipv4']['configured'] as bool;

  /// Whether the tester reports a configured IPv6 address.
  bool get ipv6Configured =>
      version == 2 && section('connection')!['ipv6']['configured'] as bool;

  /// IPv6 connection details exposed by schema v2.
  Map<String, dynamic>? get ipv6Connection =>
      version == 2 ? _map(section('connection')?['ipv6']) : null;

  /// Whether this snapshot allows a manual diagnostic pass.
  bool get canRunDiagnostics =>
      linkUp && (version == 1 || ipv4Configured || ipv6Configured);

  /// IPv4 DHCP lease object, when present.
  Map<String, dynamic>? get ipv4Dhcp => version == 1
      ? section('dhcp')
      : _map(_map(section('connection')?['ipv4'])?['dhcp']);

  /// IPv4 diagnostics. Version 1 retains its combined legacy map.
  Map<String, dynamic>? get ipv4Diagnostics =>
      version == 1 ? section('netdiag') : _map(section('netdiag')?['ipv4']);

  /// IPv6 diagnostics, when present in version 2.
  Map<String, dynamic>? get ipv6Diagnostics =>
      version == 2 ? _map(section('netdiag')?['ipv6']) : null;

  /// Diagnostic snapshot uptime, kept separate from family maps in version 2.
  Object? get diagnosticsUptimeS => section('netdiag')?['uptimeS'];

  /// Returns the DHCP gateway when the field is a string.
  String? get dhcpGateway {
    final value = ipv4Dhcp?['gateway'];
    return value is String ? value : null;
  }

  /// Whether the report marks route probing as active.
  bool get routeProbeActive => section('routeProbe')?['active'] == true;

  /// Returns a named object section, or null when the section is absent or invalid.
  Map<String, dynamic>? section(String name) => _map(data[name]);

  static Map<String, dynamic>? _map(Object? value) =>
      value is Map<String, dynamic> ? value : null;

  /// Decodes and validates a version 1 or 2 report envelope from UTF-8 JSON bytes.
  ///
  /// Throws [FormatException] when the envelope, revision, or link state is invalid.
  factory EtherGallopReport.fromBytes(List<int> bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Report envelope must be a JSON object.');
    }
    final version = decoded['version'];
    if (version is! int || (version != 1 && version != 2)) {
      throw FormatException(
        'Unsupported report version: ${decoded['version']}',
      );
    }

    final revision = decoded['revision'];
    final data = decoded['data'];
    if (revision is! int ||
        revision < 0 ||
        revision > 0xffffffff ||
        data is! Map<String, dynamic>) {
      throw const FormatException(
        'Report envelope has invalid revision or data.',
      );
    }
    if (version == 1) {
      if (data['linkUp'] is! bool || data['ipv4Configured'] is! bool) {
        throw const FormatException('Report data has invalid link state.');
      }
    } else {
      final connection = data['connection'];
      if (connection is! Map<String, dynamic> ||
          connection['linkUp'] is! bool ||
          connection['ipv4'] is! Map<String, dynamic> ||
          connection['ipv6'] is! Map<String, dynamic> ||
          (connection['ipv4'] as Map)['configured'] is! bool ||
          (connection['ipv6'] as Map)['configured'] is! bool) {
        throw const FormatException(
          'Report data has invalid connection state.',
        );
      }
    }

    return EtherGallopReport(revision: revision, version: version, data: data);
  }
}

/// Describes the revision, chunk count, and byte length of one report transfer.
class ReportTransferDescriptor {
  /// Creates a descriptor with values supplied by the transfer header.
  const ReportTransferDescriptor({
    required this.revision,
    required this.chunkCount,
    required this.totalLength,
  });

  /// Report revision shared by every chunk.
  final int revision;

  /// Number of chunks required to assemble the report.
  final int chunkCount;

  /// Expected report size in bytes.
  final int totalLength;

  /// Parses the fixed 12-byte little-endian descriptor.
  ///
  /// Rejects invalid indexes, empty transfers, and sizes above one MiB.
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

/// Holds one report chunk or a stale-frame marker from the device.
class ReportChunkFrame {
  /// Creates a frame from parsed header values and its payload.
  const ReportChunkFrame({
    required this.revision,
    required this.index,
    required this.chunkCount,
    required this.totalLength,
    required this.payload,
  });

  /// Report revision attached to this frame.
  final int revision;

  /// Zero-based position of this payload in the report.
  final int index;

  /// Number of chunks declared by this frame.
  final int chunkCount;

  /// Total report size declared by this frame.
  final int totalLength;

  /// Bytes carried after the 12-byte frame header.
  final List<int> payload;

  /// Whether this frame marks a stale report instead of carrying a chunk.
  bool get isStale => chunkCount == 0;

  /// Parses a little-endian chunk frame and validates its header.
  ///
  /// A stale marker must have no payload. A data frame must have a valid index and size.
  factory ReportChunkFrame.parse(List<int> bytes) {
    if (bytes.length < 12) {
      throw const FormatException(
        'Report chunk frame must be at least 12 bytes.',
      );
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

/// Encodes report requests and validates chunk transfers from the tester.
class ReportProtocol {
  /// Maximum report size accepted during assembly.
  static const maximumReportLength = 1024 * 1024;

  /// Requests one chunk and waits for a matching frame, retrying on timeout.
  ///
  /// A stale marker or frame from another revision ends the wait for that attempt.
  /// [maxRetries] counts retries after the first request. Stream errors propagate.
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
      final subscription = frames.listen(
        (frame) {
          if (!response.isCompleted &&
              (frame.isStale ||
                  frame.revision != revision ||
                  (frame.revision == revision && frame.index == index))) {
            response.complete(frame);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!response.isCompleted) {
            response.completeError(error, stackTrace);
          }
        },
      );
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

  /// Encodes a chunk request as a six-byte little-endian revision and index.
  static List<int> chunkRequest(int revision, int index) {
    final data = ByteData(6)
      ..setUint32(0, revision, Endian.little)
      ..setUint16(4, index, Endian.little);
    return data.buffer.asUint8List();
  }

  /// Validates and joins all frames, then decodes the report envelope.
  ///
  /// Rejects missing, duplicate, stale, mismatched, oversized, or incomplete chunks.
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
        throw const FormatException(
          'Report chunks do not match the descriptor.',
        );
      }
      chunks[frame.index] = frame.payload;
    }
    if (chunks.any((chunk) => chunk == null)) {
      throw const FormatException('Report is missing one or more chunks.');
    }

    final bytes = chunks.expand((chunk) => chunk!).toList(growable: false);
    if (bytes.length != descriptor.totalLength) {
      throw const FormatException(
        'Report byte length does not match descriptor.',
      );
    }
    final report = EtherGallopReport.fromBytes(bytes);
    if (report.revision != descriptor.revision) {
      throw const FormatException('Report revision does not match descriptor.');
    }
    return report;
  }
}
