import 'dart:async';

import 'package:flutter/cupertino.dart';

import 'ethergallop_ble_client.dart';
import 'ethergallop_report.dart';
import 'connectivity_progress_controller.dart';
import 'dashboard_connectivity_panels.dart';

/// Displays tester connectivity, diagnostics, LLDP, and connection controls.
class DashboardPage extends StatefulWidget {
  /// Creates a dashboard that reads and controls [client].
  const DashboardPage({super.key, required this.client});

  /// Client that supplies tester status and report data.
  final EtherGallopClient client;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final ConnectivityProgressController _connectivityProgress;
  bool _connectivityExpanded = false;
  bool _diagnosticsExpanded = false;
  bool _lldpExpanded = false;

  @override
  void initState() {
    super.initState();
    _connectivityProgress = ConnectivityProgressController(widget.client);
  }

  @override
  void dispose() {
    _connectivityProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: true,
      bottom: false,

      child: AnimatedBuilder(
        animation: _connectivityProgress,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final report = widget.client.report;
            final connection = ConnectionPanel(client: widget.client);
            final ethernet = EthernetPanel(
              client: widget.client,
              report: report,
              connectivityReportPending: _connectivityProgress.pending,
              expanded: _connectivityExpanded,
              onToggle: () => setState(
                () => _connectivityExpanded = !_connectivityExpanded,
              ),
            );
            final diagnostics = _DiagnosticsPanel(
              client: widget.client,
              report: report,
              expanded: _diagnosticsExpanded,
              onToggle: () =>
                  setState(() => _diagnosticsExpanded = !_diagnosticsExpanded),
            );
            final lldp = _LldpPanel(
              report: report,
              expanded: _lldpExpanded,
              onToggle: () => setState(() => _lldpExpanded = !_lldpExpanded),
            );

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 100),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.client.errorMessage != null) ...[
                          const SizedBox(height: 16),
                          _ErrorBanner(message: widget.client.errorMessage!),
                          const SizedBox(height: 16),
                        ],
                        // Use two columns only when the viewport can fit them.
                        if (constraints.maxWidth >= 760)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    ethernet,
                                    const SizedBox(height: 16),
                                    lldp,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(child: diagnostics),
                            ],
                          )
                        else ...[
                          ethernet,
                          const SizedBox(height: 16),
                          diagnostics,
                          const SizedBox(height: 16),
                          lldp,
                        ],
                        const SizedBox(height: 16),
                        connection,
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DiagnosticsPanel extends StatelessWidget {
  const _DiagnosticsPanel({
    required this.client,
    required this.report,
    required this.expanded,
    required this.onToggle,
  });

  final EtherGallopClient client;
  final EtherGallopReport? report;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final diagnostics = report?.section('netdiag');
    return DashboardPanel(
      title: 'IP diagnostics',
      symbol: 'gauge.open.with.lines.needle.67percent.and.arrowtriangle',
      expanded: expanded,
      onToggle: onToggle,
      summary: Column(
        children: [
          if (diagnostics == null)
            const DashboardEmptyDetail(text: 'No diagnostics report yet.')
          else ...[
            _PingSummaryRow(
              label: 'Gateway ping',
              ping: diagnostics['pingGateway'],
            ),
            _PingSummaryRow(
              label: '1.1.1.1 ping',
              ping: diagnostics['ping1111'],
            ),
            _TcpSummary(result: diagnostics['tcpGoogle80']),
            _StunSummary(result: diagnostics['stun']),
          ],
        ],
      ),
      footer: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: DashboardButtonClip(
              child: CupertinoButton.filled(
                borderRadius: BorderRadius.zero,
                onPressed:
                    client.status == DeviceStatus.connected &&
                        report?.linkUp == true &&
                        !client.diagnosticsRequested
                    ? () => unawaited(client.runDiagnostics())
                    : null,
                child: client.diagnosticsRequested
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CupertinoActivityIndicator(radius: 8),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Run diagnostics',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    : const Text('Run diagnostics'),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (diagnostics == null) ...[
            const DashboardEmptyDetail(text: 'No diagnostics report yet.'),
          ] else ...[
            DashboardDataRow(
              label: 'Captive portal',
              value: _captivePortal(diagnostics['captivePortal']),
            ),
            _ExternalIpRow(result: diagnostics['externalIp']),
            _PmtudRow(result: diagnostics['pmtud']),
            const _DetailSectionTitle(title: 'Gateway ping'),
            _PingRow(label: 'Results', ping: diagnostics['pingGateway']),
            const _DetailSectionTitle(title: '1.1.1.1 ping'),
            _PingRow(label: 'Results', ping: diagnostics['ping1111']),
            const _DetailSectionTitle(title: 'Google ping with DNS + TCP'),
            _PingRow(label: 'Results', ping: diagnostics['pingGoogle']),
            _TcpRow(result: diagnostics['tcpGoogle80']),
            const _DetailSectionTitle(title: 'STUN'),
            _StunRow(result: diagnostics['stun'], showTitle: false),
            const _DetailSectionTitle(title: 'Pass'),
            DashboardDataRow(
              label: 'Uptime at pass',
              value: dashboardDuration(diagnostics['uptimeS']),
            ),
          ],
        ],
      ),
    );
  }
}

class _LldpPanel extends StatelessWidget {
  const _LldpPanel({
    required this.report,
    required this.expanded,
    required this.onToggle,
  });

  final EtherGallopReport? report;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final neighbor = report?.section('lldp');
    return DashboardPanel(
      title: 'LLDP neighbor',
      symbol: 'rectangle.connected.to.line.below',
      expanded: expanded,
      onToggle: onToggle,
      summary: neighbor == null
          ? const DashboardEmptyDetail(text: 'No LLDP neighbor detected.')
          : Column(
              children: [
                DashboardDataRow(
                  label: 'System name',
                  value: dashboardText(neighbor['systemName']),
                ),
                DashboardDataRow(
                  label: 'Port name',
                  value: dashboardText(neighbor['portDescription']),
                ),
                DashboardDataRow(
                  label: 'VLAN ID',
                  value: neighbor['pvidPresent'] == true
                      ? dashboardText(neighbor['pvid'])
                      : 'Not advertised',
                ),
              ],
            ),
      child: neighbor == null
          ? const DashboardEmptyDetail(text: 'No LLDP neighbor detected.')
          : Column(
              children: [
                DashboardDataRow(
                  label: 'System name',
                  value: dashboardText(neighbor['systemName']),
                ),
                DashboardDataRow(
                  label: 'Port name',
                  value: dashboardText(neighbor['portDescription']),
                ),
                DashboardDataRow(
                  label: 'Description',
                  value: dashboardText(neighbor['systemDescription']),
                ),
                DashboardDataRow(
                  label: 'VLAN ID',
                  value: neighbor['pvidPresent'] == true
                      ? dashboardText(neighbor['pvid'])
                      : 'Not advertised',
                ),
                DashboardDataRow(
                  label: 'Expires in',
                  value: dashboardDuration(neighbor['ttlS']),
                ),
              ],
            ),
    );
  }
}

class _PingRow extends StatelessWidget {
  const _PingRow({required this.label, required this.ping});

  final String label;
  final dynamic ping;

  @override
  Widget build(BuildContext context) {
    if (ping is! Map<String, dynamic>) {
      return DashboardDataRow(label: label, value: 'Not run');
    }
    if (ping['ran'] != true) {
      return DashboardDataRow(label: label, value: 'Not run');
    }
    final received = _packetCount(ping['received']);
    final sent = _packetCount(ping['sent']);
    final color = received == 0
        ? CupertinoColors.systemRed.resolveFrom(context)
        : received == sent && sent > 0
        ? CupertinoColors.systemGreen.resolveFrom(context)
        : CupertinoColors.systemYellow.resolveFrom(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: CupertinoTheme.of(context).textTheme.textStyle,
                ),
              ),
              Text(
                '$received/$sent',
                style: CupertinoTheme.of(context).textTheme.textStyle
                    .copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          DashboardDataRow(
            label: 'RTT average',
            value: _milliseconds(ping['rttAvgMs']),
          ),
          DashboardDataRow(
            label: 'RTT range',
            value: _rttRange(ping['rttMinMs'], ping['rttMaxMs']),
          ),
          DashboardDataRow(
            label: 'Jitter',
            value: _milliseconds(ping['jitterMs']),
          ),
        ],
      ),
    );
  }
}

class _TcpRow extends StatelessWidget {
  const _TcpRow({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    final ran = result is Map<String, dynamic> && result['ran'] == true;
    final ok = ran && result['ok'] == true;
    final label = 'Google TCP :${ran ? result['port'] ?? 80 : 80}';
    final value = !ran
        ? 'Not run'
        : ok
        ? 'Success ${_milliseconds(result['connectMs'])}'
        : 'Failed';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: ran
                    ? (ok
                          ? CupertinoColors.systemGreen.resolveFrom(context)
                          : CupertinoColors.systemRed.resolveFrom(context))
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TcpSummary extends StatelessWidget {
  const _TcpSummary({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    final ran = result is Map<String, dynamic> && result['ran'] == true;
    final ok = ran && result['ok'] == true;
    final style = CupertinoTheme.of(context).textTheme.textStyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Google DNS + TCP',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            !ran
                ? 'Not run'
                : ok
                ? 'Success'
                : 'Failed',
            maxLines: 1,
            softWrap: false,
            style: style.copyWith(
              color: ran
                  ? (ok
                        ? CupertinoColors.systemGreen.resolveFrom(context)
                        : CupertinoColors.systemRed.resolveFrom(context))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _StunRow extends StatelessWidget {
  const _StunRow({required this.result, this.showTitle = true});

  final dynamic result;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return DashboardDataRow(
        label: showTitle ? 'STUN' : 'Results',
        value: 'Not run',
      );
    }
    final received = _packetCount(result['received']);
    final sent = _packetCount(result['sent']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'STUN',
              style: CupertinoTheme.of(context).textTheme.textStyle,
            ),
          ),
        Semantics(
          label:
              '$received of $sent packets received; ${_percent(result['lossPct'])}% loss',
          child: ExcludeSemantics(
            child: _PacketDistributionBar(received: received, sent: sent),
          ),
        ),
        _StunPacketsRow(
          received: received,
          sent: sent,
          lossPct: result['lossPct'],
        ),
        DashboardDataRow(
          label: 'RTT average',
          value: _milliseconds(result['rttAvgMs']),
        ),
        DashboardDataRow(
          label: 'RTT range',
          value: _rttRange(result['rttMinMs'], result['rttMaxMs']),
        ),
        DashboardDataRow(
          label: 'Jitter',
          value: _milliseconds(result['jitterMs']),
        ),
        DashboardDataRow(
          label: 'Out of order',
          value:
              '${_packetCount(result['outOfOrder'])} (${_percent(result['outOfOrderPct'])}%)',
        ),
      ],
    );
  }
}

class _StunPacketsRow extends StatelessWidget {
  const _StunPacketsRow({
    required this.received,
    required this.sent,
    required this.lossPct,
  });

  final int received;
  final int sent;
  final dynamic lossPct;

  @override
  Widget build(BuildContext context) {
    final style = CupertinoTheme.of(context).textTheme.textStyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              'Packets',
              style: style.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$received/$sent received · '),
                    TextSpan(
                      text: '${_percent(lossPct)}%',
                      style: style.copyWith(
                        color: _lossColor(context, lossPct),
                      ),
                    ),
                    const TextSpan(text: ' loss'),
                  ],
                ),
                softWrap: false,
                textAlign: TextAlign.right,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PacketDistributionBar extends StatelessWidget {
  const _PacketDistributionBar({required this.received, required this.sent});

  final int received;
  final int sent;

  @override
  Widget build(BuildContext context) {
    final ratio = sent == 0 ? 0.0 : (received / sent).clamp(0.0, 1.0);
    return ClipRRect(
      key: const ValueKey('stun-packet-distribution-bar'),
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: sent == 0
                  ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
                  : CupertinoColors.systemRed.resolveFrom(context),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                heightFactor: 1,
                child: ColoredBox(
                  color: CupertinoColors.systemGreen.resolveFrom(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PingSummaryRow extends StatelessWidget {
  const _PingSummaryRow({required this.label, required this.ping});

  final String label;
  final dynamic ping;

  @override
  Widget build(BuildContext context) {
    final ran = ping is Map<String, dynamic> && ping['ran'] == true;
    final received = ran ? _packetCount(ping['received']) : 0;
    final sent = ran ? _packetCount(ping['sent']) : 0;
    final status = !ran
        ? 'Not run'
        : ran && received == 0
        ? 'Failed'
        : '$received/$sent';
    final color = ran && received == 0
        ? CupertinoColors.systemRed.resolveFrom(context)
        : ran && received > 0 && received == sent
        ? CupertinoColors.systemGreen.resolveFrom(context)
        : ran && received > 0
        ? CupertinoColors.systemYellow.resolveFrom(context)
        : CupertinoColors.secondaryLabel.resolveFrom(context);
    final latency = ran && received > 0 ? _milliseconds(ping['rttAvgMs']) : '—';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              status,
              textAlign: TextAlign.right,
              style: CupertinoTheme.of(context).textTheme.textStyle
                  .copyWith(color: color),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Text(
              latency,
              textAlign: TextAlign.right,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: ran && received > 0
                    ? CupertinoColors.systemGreen.resolveFrom(context)
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StunSummary extends StatelessWidget {
  const _StunSummary({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    final ran = result is Map<String, dynamic> && result['ran'] == true;
    final received = ran ? _packetCount(result['received']) : 0;
    final sent = ran ? _packetCount(result['sent']) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Loss',
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          if (ran)
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label:
                          '$received of $sent packets received; ${_percent(result['lossPct'])}% loss',
                      child: ExcludeSemantics(
                        child: _PacketDistributionBar(
                          received: received,
                          sent: sent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '${_percent(result['lossPct'])}%',
                      textAlign: TextAlign.right,
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(
                            color: _lossColor(context, result['lossPct']),
                          ),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              'Not run',
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailSectionTitle extends StatelessWidget {
  const _DetailSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: CupertinoTheme.of(context).textTheme.textStyle
            .copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class _ExternalIpRow extends StatelessWidget {
  const _ExternalIpRow({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return const DashboardDataRow(label: 'External IP', value: 'Not run');
    }
    final addresses = <String>[
      if (result['ipv4Ok'] == true && dashboardText(result['ipv4']) != '—')
        'IPv4 ${result['ipv4']}',
      if (result['ipv6Ok'] == true && dashboardText(result['ipv6']) != '—')
        'IPv6 ${dashboardText(result['ipv6'])}',
    ];
    return DashboardDataRow(
      label: 'External IP',
      value: addresses.isEmpty ? 'Unavailable' : addresses.join(' · '),
    );
  }
}

class _PmtudRow extends StatelessWidget {
  const _PmtudRow({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return const DashboardDataRow(label: 'Path MTU', value: 'Not run');
    }
    return DashboardDataRow(
      label: 'Path MTU',
      value: result['ok'] == true
          ? '${result['pmtu']} bytes'
          : dashboardText(result['error']),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      child: Text(
        message,
        style: CupertinoTheme.of(context).textTheme.textStyle
            .copyWith(color: CupertinoColors.systemRed.resolveFrom(context)),
      ),
    );
  }
}

String _milliseconds(dynamic value) =>
    value is num ? '${value.toStringAsFixed(1)} ms' : '—';

String _percent(dynamic value) => value is num ? value.toStringAsFixed(1) : '—';

Color _lossColor(BuildContext context, dynamic value) {
  if (value is! num) return CupertinoColors.secondaryLabel.resolveFrom(context);
  if (value >= 100) return CupertinoColors.systemRed.resolveFrom(context);
  if (value >= 3) return CupertinoColors.systemYellow.resolveFrom(context);
  return CupertinoColors.systemGreen.resolveFrom(context);
}

String _rttRange(dynamic min, dynamic max) => min is num && max is num
    ? '${_milliseconds(min)}–${_milliseconds(max)}'
    : '—';

int _packetCount(dynamic value) =>
    value is num ? value.toInt().clamp(0, 0x7fffffff).toInt() : 0;

String _captivePortal(dynamic value) => switch (value) {
  'detected' => 'Detected',
  'notDetected' => 'Not detected',
  _ => 'Unknown',
};
