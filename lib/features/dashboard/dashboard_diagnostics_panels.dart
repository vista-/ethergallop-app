import 'dart:async';

import 'package:flutter/cupertino.dart';

import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';

/// Shows network diagnostics and their report details.
class DiagnosticsPanel extends StatelessWidget {
  /// Creates a diagnostics panel for [client] and [report].
  const DiagnosticsPanel({
    required this.client,
    required this.report,
    required this.lastDiagnosticsReport,
    required this.expanded,
    required this.onToggle,
  });

  /// Client that runs the diagnostics.
  final EtherGallopClient client;

  /// Latest tester report, if one is ready.
  final EtherGallopReport? report;

  /// Completed IPv4 results shown until a new pass or Ethernet link replaces them.
  final EtherGallopReport? lastDiagnosticsReport;

  /// True when the detail section is open.
  final bool expanded;

  /// Callback that changes the detail state.
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final family = report?.version == 2 ? report?.ipv4Diagnostics : null;
    final state = family?['state'];
    final connected = client.status == DeviceStatus.connected;
    final busy =
        connected &&
        report?.linkUp == true &&
        (state == 'pending' || client.diagnosticsRequested);
    final diagnostics = lastDiagnosticsReport?.ipv4Diagnostics;
    final emptyDetail = DashboardEmptyDetail(
      text: state == 'notApplicable'
          ? 'IPv4 diagnostics unavailable.'
          : 'No diagnostics report yet.',
    );
    return DashboardPanel(
      title: 'IP diagnostics',
      symbol: 'gauge.open.with.lines.needle.67percent.and.arrowtriangle',
      expanded: expanded,
      onToggle: onToggle,
      summary: Column(
        children: [
          _PingSummaryRow(
            label: 'Gateway ping',
            ping: diagnostics?['pingGateway'],
          ),
          _PingSummaryRow(
            label: '1.1.1.1 ping',
            ping: diagnostics?['ping1111'],
          ),
          _TcpSummary(result: diagnostics?['tcpGoogle80']),
          _StunSummary(result: diagnostics?['stun']),
        ],
      ),
      footer: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: DashboardButtonClip(
              child: DashboardActionButton(
                filled: true,
                onPressed:
                    connected && report?.canRunDiagnostics == true && !busy
                    ? () => unawaited(client.runDiagnostics())
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (busy) ...[
                      Semantics(
                        label: 'Diagnostics in progress',
                        liveRegion: true,
                        child: dashboardProgressIndicator(context, radius: 8),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const Flexible(
                      child: Text(
                        'Run diagnostics',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (diagnostics == null) ...[
            emptyDetail,
          ] else ...[
            DashboardDataRow(
              label: 'Captive portal',
              value: _captivePortal(diagnostics['captivePortal']),
            ),
            _ExternalIpRow(
              result: diagnostics['externalIp'],
              version2: lastDiagnosticsReport?.version == 2,
            ),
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
              value: dashboardDuration(
                lastDiagnosticsReport?.diagnosticsUptimeS,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shows the latest LLDP neighbor details.
class LldpPanel extends StatelessWidget {
  /// Creates an LLDP panel for [report].
  const LldpPanel({
    required this.report,
    required this.expanded,
    required this.onToggle,
  });

  /// Latest tester report, if one is ready.
  final EtherGallopReport? report;

  /// True when the detail section is open.
  final bool expanded;

  /// Callback that changes the detail state.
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
        ? dashboardErrorColor(context)
        : received == sent && sent > 0
        ? dashboardSuccessColor(context)
        : dashboardWarningColor(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: dashboardBodyTextStyle(context)),
              ),
              Text(
                '$received/$sent',
                style: dashboardBodyTextStyle(context)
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
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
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
              style: dashboardBodyTextStyle(context).copyWith(
                color: ran
                    ? (ok
                          ? dashboardSuccessColor(context)
                          : dashboardErrorColor(context))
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
    final style = dashboardBodyTextStyle(context);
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
              style: style.copyWith(color: dashboardMutedColor(context)),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            !ran
                ? '—'
                : ok
                ? 'Success'
                : 'Failed',
            maxLines: 1,
            softWrap: false,
            style: style.copyWith(
              color: ran
                  ? (ok
                        ? dashboardSuccessColor(context)
                        : dashboardErrorColor(context))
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
            child: Text('STUN', style: dashboardBodyTextStyle(context)),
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
    final style = dashboardBodyTextStyle(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              'Packets',
              style: style.copyWith(color: dashboardMutedColor(context)),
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
                  ? dashboardNeutralFillColor(context)
                  : dashboardErrorColor(context),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                heightFactor: 1,
                child: ColoredBox(color: dashboardSuccessColor(context)),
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
        ? '—'
        : received == 0
        ? 'Failed'
        : '$received/$sent';
    final color = ran && received == 0
        ? dashboardErrorColor(context)
        : ran && received > 0 && received == sent
        ? dashboardSuccessColor(context)
        : ran && received > 0
        ? dashboardWarningColor(context)
        : dashboardMutedColor(context);
    final latency = ran && received > 0 ? _milliseconds(ping['rttAvgMs']) : '—';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              status,
              textAlign: TextAlign.right,
              style: dashboardBodyTextStyle(context).copyWith(color: color),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Text(
              latency,
              textAlign: TextAlign.right,
              style: dashboardBodyTextStyle(context).copyWith(
                color: ran && received > 0
                    ? dashboardSuccessColor(context)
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
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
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
                      style: dashboardBodyTextStyle(
                        context,
                      ).copyWith(color: _lossColor(context, result['lossPct'])),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              '—',
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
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
        style: dashboardBodyTextStyle(context)
            .copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class _ExternalIpRow extends StatelessWidget {
  const _ExternalIpRow({required this.result, required this.version2});

  final dynamic result;
  final bool version2;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return const DashboardDataRow(label: 'External IP', value: 'Not run');
    }
    if (version2) {
      final address = dashboardText(result['address']);
      return DashboardDataRow(
        label: 'External IP',
        value: result['ok'] == true && address != '—'
            ? 'IPv4 $address'
            : 'Unavailable',
      );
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
    final pmtu = result['pmtu'];
    return DashboardDataRow(
      label: 'Path MTU',
      value: result['ok'] == true && pmtu is num && pmtu > 0
          ? '$pmtu bytes'
          : dashboardText(result['error']),
    );
  }
}

String _milliseconds(dynamic value) =>
    value is num ? '${value.toStringAsFixed(1)} ms' : '—';

String _percent(dynamic value) => value is num ? value.toStringAsFixed(1) : '—';

Color _lossColor(BuildContext context, dynamic value) {
  if (value is! num) return dashboardMutedColor(context);
  if (value >= 100) return dashboardErrorColor(context);
  if (value >= 3) return dashboardWarningColor(context);
  return dashboardSuccessColor(context);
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
