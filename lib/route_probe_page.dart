import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show ContinuousRectangleBorder;
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'ethergallop_ble_client.dart';

enum _Destination { gateway, cloudflare, google, custom }

class RouteProbePage extends StatefulWidget {
  const RouteProbePage({super.key, required this.client});

  final EtherGallopClient client;

  @override
  RouteProbePageState createState() => RouteProbePageState();
}

class RouteProbePageState extends State<RouteProbePage> {
  static const _historyLimit = 10;
  static const _reportPingLimit = 10000;

  final _customHostController = TextEditingController();
  final _pingStats = _RoundStats();
  final Map<int, _RoundStats> _mtrStats = {};
  final List<_PingResult> _pingHistory = [];
  final List<_PingResult> _pingReportHistory = [];
  bool _pingReportTruncated = false;

  _Destination _destination = _Destination.gateway;
  bool _pingRunning = false;
  bool _pingRequestPending = false;
  bool _pingResultReady = false;
  bool _stopPingAfterResult = false;
  bool _mtrRunning = false;
  String? _pingHost;
  String? _mtrHost;
  int? _lastPingRevision;
  int _lastMtrRound = -1;

  @override
  void initState() {
    super.initState();
    widget.client.addListener(_onClientChanged);
  }

  @override
  void didUpdateWidget(covariant RouteProbePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      oldWidget.client.removeListener(_onClientChanged);
      widget.client.addListener(_onClientChanged);
    }
  }

  @override
  void dispose() {
    widget.client.removeListener(_onClientChanged);
    _customHostController.dispose();
    super.dispose();
  }

  String? get _selectedHost {
    switch (_destination) {
      case _Destination.gateway:
        final dhcp = widget.client.report?.section('dhcp');
        final gateway = dhcp?['gateway'];
        return dhcp?['valid'] == true && gateway is String && gateway.isNotEmpty
            ? gateway
            : null;
      case _Destination.cloudflare:
        return '1.1.1.1';
      case _Destination.google:
        return 'google.com';
      case _Destination.custom:
        final host = _customHostController.text.trim();
        return host.isEmpty ? null : host;
    }
  }

  bool get _otherProbeActive =>
      widget.client.report?.section('routeProbe')?['active'] == true &&
      !_pingRunning &&
      !_mtrRunning;

  bool get _connected => widget.client.status == DeviceStatus.connected;

  void _onClientChanged() {
    if (!_connected) {
      _pingRunning = false;
      _pingRequestPending = false;
      _pingResultReady = false;
      _stopPingAfterResult = false;
      _mtrRunning = false;
    }
    final report = widget.client.report;
    if (report != null) {
      final routeProbe = report.section('routeProbe');
      if (_pingRunning &&
          routeProbe?['mode'] == 'ping' &&
          routeProbe?['target'] == _pingHost &&
          routeProbe?['active'] != true &&
          report.revision != _lastPingRevision) {
        _lastPingRevision = report.revision;
        _recordPingResult(routeProbe, report.revision);
        _pingResultReady = true;
      }

      final round = routeProbe?['round'];
      if (_mtrRunning &&
          routeProbe?['mode'] == 'mtr' &&
          routeProbe?['target'] == _mtrHost &&
          round is int &&
          round > _lastMtrRound) {
        _lastMtrRound = round;
        _recordMtrRound(routeProbe);
      }
    }
    _advancePing();
    if (mounted) setState(() {});
  }

  void _recordPingResult(Map<String, dynamic>? routeProbe, int revision) {
    final hops = routeProbe?['hops'];
    final hop = hops is List && hops.isNotEmpty && hops.first is Map
        ? Map<String, dynamic>.from(hops.first as Map)
        : const <String, dynamic>{};
    final success = hop['status'] == 'echoReply';
    final rtt = success && hop['rttMs'] is num
        ? (hop['rttMs'] as num).toDouble()
        : null;
    _pingStats.record(rtt);
    _pingHistory.insert(
      0,
      _PingResult(
        number: _pingStats.sent,
        time: DateTime.now(),
        status: success ? 'Reply' : _pingStatus(hop['status']),
        responder: _asString(hop['responder']),
        rttMs: rtt,
      ),
    );
    if (_pingReportHistory.length < _reportPingLimit) {
      _pingReportHistory.add(_pingHistory.first);
    } else {
      _pingReportTruncated = true;
    }
    if (_pingHistory.length > _historyLimit) {
      _pingHistory.removeRange(_historyLimit, _pingHistory.length);
    }
  }

  void _recordMtrRound(Map<String, dynamic>? routeProbe) {
    final hops = routeProbe?['hops'];
    if (hops is! List) return;
    for (final value in hops) {
      if (value is! Map) continue;
      final hop = Map<String, dynamic>.from(value);
      final ttl = hop['ttl'];
      if (ttl is! int || ttl < 1 || ttl > 128) continue;
      final status = hop['status'];
      final gotReply =
          status != 'timeout' &&
          status != 'sendError' &&
          status != 'resolveError';
      final rtt = gotReply && hop['rttMs'] is num
          ? (hop['rttMs'] as num).toDouble()
          : null;
      _mtrStats.putIfAbsent(ttl, _RoundStats.new).record(rtt);
      final responder = hop['responder'];
      if (responder is String && responder.isNotEmpty) {
        _mtrStats[ttl]!.responder = responder;
      }
    }
  }

  void _advancePing() {
    if (!_pingResultReady || _pingRequestPending || !_pingRunning) return;
    _pingResultReady = false;
    if (_stopPingAfterResult) {
      _stopPingAfterResult = false;
      _pingRunning = false;
      return;
    }
    unawaited(_sendPing());
  }

  Future<void> _startPing() async {
    final host = _selectedHost;
    if (host == null) return;
    setState(() {
      _pingRunning = true;
      _pingHost = host;
      _pingStats.clear();
      _pingHistory.clear();
      _pingReportHistory.clear();
      _pingReportTruncated = false;
      _lastPingRevision = widget.client.report?.revision;
    });
    await _sendPing();
  }

  /// Builds the route-probe portion of the CLI report, without its title.
  String buildCliReport() {
    final sections = <String>[];
    if (_mtrStats.isNotEmpty) {
      final lines = <String>['MTR to ${_mtrHost ?? 'unknown'}'];
      lines.add('Hop Host Loss% Snt Last Avg Best Worst StDev');
      for (final entry
          in _mtrStats.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key))) {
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
    if (_pingReportHistory.isNotEmpty) {
      final lines = <String>['Ping to ${_pingHost ?? 'unknown'}'];
      for (final result in _pingReportHistory) {
        final host = result.responder.isEmpty
            ? (_pingHost ?? 'unknown')
            : result.responder;
        lines.add(
          result.rttMs == null
              ? 'Request timeout for icmp_seq=${result.number}'
              : '64 bytes from $host: icmp_seq=${result.number} '
                    'time=${_formatMs(result.rttMs)} ms',
        );
      }
      lines.add('--- ${_pingHost ?? 'unknown'} ping statistics ---');
      lines.add(
        '${_pingStats.sent} packets transmitted, ${_pingStats.received} received, '
        '${_pingStats.lossPercent.toStringAsFixed(1)}% packet loss',
      );
      lines.add(
        'rtt min/avg/max/mdev = ${_formatMs(_pingStats.minimum)}/'
        '${_formatMs(_pingStats.average)}/${_formatMs(_pingStats.maximum)}/'
        '${_formatMs(_pingStats.meanDeviation)} ms',
      );
      if (_pingReportTruncated) {
        lines.add(
          'Output truncated: first $_reportPingLimit ping results retained.',
        );
      }
      sections.add(lines.join('\n'));
    }
    return sections.join('\n\n');
  }

  Future<void> _sendPing() async {
    if (!_pingRunning || _pingRequestPending || _pingHost == null) return;
    _pingRequestPending = true;
    final accepted = await widget.client.ping(_pingHost!);
    _pingRequestPending = false;
    if (!mounted) return;
    if (!accepted) {
      setState(() {
        _pingRunning = false;
        _pingResultReady = false;
        _stopPingAfterResult = false;
      });
      return;
    }
    _advancePing();
    setState(() {});
  }

  void _stopPing() {
    setState(() {
      _stopPingAfterResult = true;
    });
    _advancePing();
  }

  Future<void> _startMtr() async {
    final host = _selectedHost;
    if (host == null) return;
    setState(() {
      _mtrRunning = true;
      _mtrHost = host;
      _mtrStats.clear();
      _lastMtrRound = -1;
    });
    final accepted = await widget.client.startMtr(host);
    if (!mounted) return;
    if (!accepted) {
      setState(() => _mtrRunning = false);
    }
  }

  Future<void> _stopMtr() async {
    if (await widget.client.stopRouteProbe() && mounted) {
      setState(() => _mtrRunning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedHost = _selectedHost;
    final canStart =
        _connected && !_pingRunning && !_mtrRunning && !_otherProbeActive;

    return SafeArea(
      top: true,
      // The native tab bar sits below this page, so don't add the
      // home-indicator inset a second time.
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          _ProbePanel(
            title: 'MTR',
            symbol: 'point.3.connected.trianglepath.dotted',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _destinationPicker(),
                if (widget.client.errorMessage != null) ...[
                  const SizedBox(height: 8),
                  _HintText(text: widget.client.errorMessage!, isError: true),
                ],
                if (_destination == _Destination.custom) ...[
                  const SizedBox(height: 12),
                  CupertinoTextField(
                    controller: _customHostController,
                    enabled: !_pingRunning && !_mtrRunning,
                    placeholder: 'IPv4 address or DNS hostname',
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    maxLength: 253,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                if (_destination == _Destination.gateway &&
                    selectedHost == null) ...[
                  const SizedBox(height: 8),
                  const _HintText(
                    text: 'Gateway unavailable; connect to a tester with an IPv4 lease.',
                  ),
                ],
                const SizedBox(height: 12),
                _RouteActionButton(
                  label: _mtrRunning ? 'Stop MTR' : 'Start MTR',
                  onPressed: _mtrRunning
                      ? () => unawaited(_stopMtr())
                      : canStart && selectedHost != null
                      ? () => unawaited(_startMtr())
                      : null,
                ),
                if (_mtrRunning || _mtrStats.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (_mtrStats.isEmpty)
                    const _HintText(text: 'Waiting for the first MTR round…')
                  else
                    _mtrTable(),
                ],
                if (!_connected) ...[
                  const SizedBox(height: 8),
                  const _HintText(
                    text: 'Connect to a tester to run route probes.',
                  ),
                ] else if (_otherProbeActive) ...[
                  const SizedBox(height: 8),
                  const _HintText(
                    text: 'A route probe is already active on the tester.',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProbePanel(
            title: 'Ping',
            symbol: 'arrow.down.left.arrow.up.right.circle',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  selectedHost == null
                      ? 'Select an available destination above.'
                      : 'Continuous ping to $selectedHost',
                  style: CupertinoTheme.of(context).textTheme.textStyle
                      .copyWith(
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                ),
                const SizedBox(height: 12),
                _RouteActionButton(
                  label: _pingRunning
                      ? _stopPingAfterResult
                            ? 'Stopping after current ping'
                            : 'Stop ping'
                      : 'Start continuous ping',
                  onPressed: _pingRunning
                      ? _stopPing
                      : canStart && selectedHost != null
                      ? () => unawaited(_startPing())
                      : null,
                ),
                if (_pingStats.sent > 0) ...[
                  const SizedBox(height: 14),
                  _pingSummary(),
                  const SizedBox(height: 8),
                  for (final result in _pingHistory) _pingRow(result),
                ] else if (_pingRunning) ...[
                  const SizedBox(height: 12),
                  const _HintText(text: 'Waiting for the first ping result…'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _destinationPicker() {
    final enabled = !_pingRunning && !_mtrRunning;
    return CNSegmentedControl(
      labels: const ['Gateway', '1.1.1.1', 'google.com', 'Custom'],
      selectedIndex: _destination.index,
      height: 52,
      color: CupertinoColors.systemBlue,
      enabled: enabled,
      onValueChanged: (index) =>
          setState(() => _destination = _Destination.values[index]),
    );
  }

  Widget _pingSummary() {
    return Text(
      '${_pingStats.received}/${_pingStats.sent} received · '
      '${_pingStats.lossPercent.toStringAsFixed(1)}% loss · '
      'min/avg/max = '
      '${_formatMs(_pingStats.minimum)}/${_formatMs(_pingStats.average)}/${_formatMs(_pingStats.maximum)} ms',
      key: const ValueKey('continuous-ping-summary'),
      style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
        fontSize: 9,
        fontFamily: "SF Mono",
        color: CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
    );
  }

  Widget _pingRow(_PingResult result) {
    final resultText = result.rttMs == null
        ? result.status
        : '${_formatMs(result.rttMs)} ms';
    final responder = result.responder.isEmpty
        ? _pingHost ?? ''
        : result.responder;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(
            '[${result.time.toIso8601String().substring(11, 19)}] ',
            style: CupertinoTheme.of(context).textTheme.textStyle
                .copyWith(fontFamily: 'SF Mono', fontSize: 13),
          ),
          Expanded(
            child: Text(
              '$responder: $resultText',
              softWrap: true,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                fontFamily: 'SF Mono',
                fontSize: 13,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mtrTable() {
    final style = CupertinoTheme.of(context).textTheme.textStyle
        .copyWith(fontSize: 12, fontFamily: "SF Mono");
    final headers = [
      '',
      'Host',
      'Loss%',
      'Snt',
      'Last',
      'Avg',
      'Best',
      'Wrst',
      'StDev',
    ];
    final columnWidths = <int, TableColumnWidth>{
      0: const FixedColumnWidth(38),
      1: const FixedColumnWidth(130),
      2: const FixedColumnWidth(38),
      3: const FixedColumnWidth(38),
      4: const FixedColumnWidth(58),
      5: const FixedColumnWidth(58),
      6: const FixedColumnWidth(58),
      7: const FixedColumnWidth(58),
      8: const FixedColumnWidth(58),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: columnWidths,
        children: [
          TableRow(
            children: [
              for (final header in headers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    header,
                    style: style.copyWith(fontWeight: FontWeight.w600),
                    textAlign: header == 'Host'
                        ? TextAlign.left
                        : TextAlign.right,
                  ),
                ),
            ],
          ),
          for (final entry
              in _mtrStats.entries.toList()
                ..sort((a, b) => a.key.compareTo(b.key)))
            TableRow(
              children: [
                _tableCell('${entry.key}.', style),
                _tableCell(
                  entry.value.responder.isEmpty ? '*' : entry.value.responder,
                  style,
                  alignLeft: true,
                ),
                _tableCell(
                  '${entry.value.lossPercent.toStringAsFixed(0)}%',
                  style,
                ),
                _tableCell('${entry.value.sent}', style),
                _tableCell(_formatMs(entry.value.last), style),
                _tableCell(_formatMs(entry.value.average), style),
                _tableCell(_formatMs(entry.value.minimum), style),
                _tableCell(_formatMs(entry.value.maximum), style),
                _tableCell(_formatMs(entry.value.standardDeviation), style),
              ],
            ),
        ],
      ),
    );
  }

  Widget _tableCell(String value, TextStyle style, {bool alignLeft = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Text(
          value,
          overflow: TextOverflow.ellipsis,
          textAlign: alignLeft ? TextAlign.left : TextAlign.right,
          style: style,
        ),
      );
}

class _RouteActionButton extends StatelessWidget {
  const _RouteActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: ExcludeSemantics(
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 48,
          onPressed: onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: ShapeDecoration(
              color: CupertinoColors.systemBlue
                  .resolveFrom(context)
                  .withValues(alpha: enabled ? 1 : 0.45),
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: CupertinoColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProbePanel extends StatelessWidget {
  const _ProbePanel({
    required this.title,
    required this.symbol,
    required this.child,
  });

  final String title;
  final String symbol;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
          context,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CNIcon(
                  symbol: CNSymbol(symbol),
                  size: 18,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _HintText extends StatelessWidget {
  const _HintText({required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
      fontSize: 13,
      color: isError
          ? CupertinoColors.systemRed.resolveFrom(context)
          : CupertinoColors.secondaryLabel.resolveFrom(context),
    ),
  );
}

class _PingResult {
  const _PingResult({
    required this.number,
    required this.time,
    required this.status,
    required this.responder,
    required this.rttMs,
  });

  final int number;
  final DateTime time;
  final String status;
  final String responder;
  final double? rttMs;
}

class _RoundStats {
  int sent = 0;
  int received = 0;
  double? last;
  double? minimum;
  double? maximum;
  double _mean = 0;
  double _sumSquaredDifferences = 0;
  String responder = '';

  double get lossPercent => sent == 0 ? 0 : (sent - received) * 100 / sent;

  double? get average => received == 0 ? null : _mean;

  double? get standardDeviation =>
      received < 2 ? null : math.sqrt(_sumSquaredDifferences / (received - 1));

  double? get meanDeviation =>
      received == 0 ? null : math.sqrt(_sumSquaredDifferences / received);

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

  void record(double? rttMs) {
    sent++;
    last = rttMs;
    if (rttMs == null) return;
    received++;
    minimum = minimum == null ? rttMs : math.min(minimum!, rttMs);
    maximum = maximum == null ? rttMs : math.max(maximum!, rttMs);
    final delta = rttMs - _mean;
    _mean += delta / received;
    _sumSquaredDifferences += delta * (rttMs - _mean);
  }
}

String _formatMs(double? value) =>
    value == null ? '*' : value.toStringAsFixed(1);

String _asString(dynamic value) => value is String ? value : '';

String _pingStatus(dynamic status) => switch (status) {
  'timeout' => 'Request timed out',
  'ttlExceeded' => 'TTL exceeded',
  'destinationUnreachable' => 'Destination unreachable',
  'resolveError' => 'DNS resolution failed',
  'sendError' => 'Probe send failed',
  'icmpError' => 'ICMP error',
  _ => 'No reply',
};
