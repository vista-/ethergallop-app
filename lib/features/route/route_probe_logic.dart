import 'dart:math' as math;

/// Stores ping or hop response statistics for one probe target.
class RouteProbeStats {
  /// Number of probes sent, including losses.
  int sent = 0;

  /// Number of probes that returned a response.
  int received = 0;

  /// RTT of the most recent probe, or null after a loss.
  double? last;

  /// Lowest RTT among successful probes.
  double? minimum;

  /// Highest RTT among successful probes.
  double? maximum;
  double _mean = 0;
  double _sumSquaredDifferences = 0;

  /// Latest responder address, when known.
  String responder = '';

  /// Percentage of sent probes that did not return.
  double get lossPercent => sent == 0 ? 0 : (sent - received) * 100 / sent;

  /// Mean RTT, or null when no probe returned.
  double? get average => received == 0 ? null : _mean;

  /// Sample standard deviation, or null for fewer than two replies.
  double? get standardDeviation =>
      received < 2 ? null : math.sqrt(_sumSquaredDifferences / (received - 1));

  /// Population standard deviation, or null when no probe returned.
  double? get meanDeviation =>
      received == 0 ? null : math.sqrt(_sumSquaredDifferences / received);

  /// Resets all samples and the last responder.
  void clear() {
    sent = 0;
    received = 0;
    last = null;
    minimum = null;
    maximum = null;
    _mean = 0;
    _sumSquaredDifferences = 0;
    responder = '';
  }

  /// Records one probe. A null time counts as a lost packet.
  void record(double? rttMs) {
    sent++;
    last = rttMs;
    if (rttMs == null) return;
    received++;
    minimum = minimum == null ? rttMs : math.min(minimum!, rttMs);
    maximum = maximum == null ? rttMs : math.max(maximum!, rttMs);
    // Update mean and variance without storing each response time.
    final delta = rttMs - _mean;
    _mean += delta / received;
    _sumSquaredDifferences += delta * (rttMs - _mean);
  }
}

/// One ping result used by the route view and CLI report.
class RoutePingResult {
  /// Creates one result from a completed probe.
  const RoutePingResult({
    required this.number,
    required this.time,
    required this.status,
    required this.responder,
    required this.rttMs,
  });

  /// Sequence number shown in the ping history.
  final int number;

  /// Time when this result was recorded.
  final DateTime time;

  /// Status code supplied by the route report.
  final String status;

  /// Address of the responder, when one is available.
  final String responder;

  /// Round-trip time in milliseconds, when the tester reports one.
  final double? rttMs;
}

/// Builds the route-probe portion of the CLI report, without its title.
String buildRouteProbeCliReport({
  required Map<int, RouteProbeStats> mtrStats,
  required String? mtrHost,
  required List<RoutePingResult> pingHistory,
  required String? pingHost,
  required RouteProbeStats pingStats,
  required bool pingReportTruncated,
  required int reportPingLimit,
}) {
  final sections = <String>[];
  if (mtrStats.isNotEmpty) {
    final lines = <String>['MTR to ${mtrHost ?? 'unknown'}'];
    lines.add('Hop Host Loss% Snt Last Avg Best Worst StDev');
    for (final entry
        in mtrStats.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      final stats = entry.value;
      lines.add(
        '${entry.key}. ${stats.responder.isEmpty ? '*' : stats.responder} '
        '${stats.lossPercent.toStringAsFixed(0)}% ${stats.sent} '
        '${_formatMs(stats.last)} ${_formatMs(stats.average)} '
        '${_formatMs(stats.minimum)} ${_formatMs(stats.maximum)} '
        '${_formatMs(stats.standardDeviation)}',
      );
    }
    sections.add(lines.join('\n'));
  }
  if (pingHistory.isNotEmpty) {
    final lines = <String>['Ping to ${pingHost ?? 'unknown'}'];
    for (final result in pingHistory) {
      final host = result.responder.isEmpty
          ? (pingHost ?? 'unknown')
          : result.responder;
      lines.add(
        result.rttMs == null
            ? 'Request timeout for icmp_seq=${result.number}'
            : '64 bytes from $host: icmp_seq=${result.number} '
                  'time=${_formatMs(result.rttMs)} ms',
      );
    }
    lines.add('--- ${pingHost ?? 'unknown'} ping statistics ---');
    lines.add(
      '${pingStats.sent} packets transmitted, ${pingStats.received} received, '
      '${pingStats.lossPercent.toStringAsFixed(1)}% packet loss',
    );
    lines.add(
      'rtt min/avg/max/mdev = ${_formatMs(pingStats.minimum)}/'
      '${_formatMs(pingStats.average)}/${_formatMs(pingStats.maximum)}/'
      '${_formatMs(pingStats.meanDeviation)} ms',
    );
    if (pingReportTruncated) {
      lines.add(
        'Output truncated: first $reportPingLimit ping results retained.',
      );
    }
    sections.add(lines.join('\n'));
  }
  return sections.join('\n\n');
}

String _formatMs(double? value) =>
    value == null ? '*' : value.toStringAsFixed(1);
