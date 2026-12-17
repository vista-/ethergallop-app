import '../../data/ble/generated/report.pb.dart' as pb;

import 'dart:async';

import 'package:flutter/cupertino.dart';

import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';

/// Shows network diagnostics and their report details.
class DiagnosticsPanel extends StatelessWidget {
  /// Creates a diagnostics panel for [client] and [report].
  const DiagnosticsPanel({
    super.key,
    required this.client,
    required this.report,
    required this.expanded,
    required this.onToggle,
  });

  /// Client that runs the diagnostics.
  final EtherGallopClient client;

  /// Latest tester report, if one is ready.
  final EtherGallopReport? report;

  /// True when the detail section is open.
  final bool expanded;

  /// Callback that changes the detail state.
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final connected = client.status == DeviceStatus.connected;
    final busy =
        connected &&
        (client.diagnosticsRequested ||
            report?.ipv4?.state == pb.Family_State.PENDING ||
            report?.ipv6?.state == pb.Family_State.PENDING);
    final families = [
      (name: 'IPv4', family: report?.ipv4),
      (name: 'IPv6', family: report?.ipv6),
    ];

    bool applicable(pb.Family? f) =>
        f != null && f.state != pb.Family_State.NOT_APPLICABLE;
    return DashboardPanel(
      title: 'IP diagnostics',
      symbol: 'gauge.open.with.lines.needle.67percent.and.arrowtriangle',
      expanded: expanded,
      onToggle: onToggle,
      summary: Column(
        children: [
          for (final entry in families) ...[
            if (entry.name == 'IPv6') dashboardFamilyDivider(context),
            DashboardDataRow(
              label: '${entry.name} tests',
              isHeading: true,
              value: familyStatus(entry.family),
            ),
            if (entry.family case final f? when applicable(f)) ...[
              _PingSummaryRow(label: 'Gateway ping', ping: f.pingGateway),
              _PingSummaryRow(label: 'Internet ping', ping: f.ping1111),
              _TcpSummary(result: f.tcpGoogle80),
              if (f.hasStun()) _StunSummary(result: f.stun),
            ],
          ],
          if (report?.ipv4 case final f?
              when applicable(f) && f.hasCaptivePortal())
            DashboardDataRow(
              label: 'Captive portal',
              value: portalStatus(f.captivePortal),
            ),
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
          if (report?.ipv4 == null && report?.ipv6 == null)
            const DashboardEmptyDetail(text: 'No diagnostics report yet.'),
          for (final entry in families)
            if (entry.family case final f? when applicable(f)) ...[
              if (entry.name == 'IPv6' && applicable(report?.ipv4))
                dashboardFamilyDivider(context),
              _DetailSectionTitle(title: entry.name),
              if (f.hasStartedMs())
                DashboardDataRow(label: 'Uptime at test', value: testUptime(f)),
              DashboardDataRow(
                label: 'External ${entry.name}',
                ipv6Address: entry.name == 'IPv6',
                value: f.externalIp.state == pb.TestState.DONE
                    ? dashboardText(observedText(f.externalIp.address))
                    : testStatus(f.externalIp.state, f.externalIp.reason),
              ),
              DashboardDataRow(
                label: 'Path MTU',
                value: f.pmtud.state == pb.TestState.DONE
                    ? '${f.pmtud.pmtu} bytes'
                    : '${testStatus(f.pmtud.state, f.pmtud.reason)}${f.pmtud.error == 0 ? '' : ' (${f.pmtud.error})'}',
              ),
              const _DetailSectionTitle(title: 'Gateway ping'),
              _PingRow(label: 'Results', ping: f.pingGateway),
              const _DetailSectionTitle(title: 'Internet ping'),
              DashboardDataRow(
                label: 'Target',
                value: internetPingTarget(f, ipv6: entry.name == 'IPv6'),
                keepValueTogether: true,
                ipv6Address: entry.name == 'IPv6',
              ),
              _PingRow(label: 'Results', ping: f.ping1111),
              const _DetailSectionTitle(title: 'DNS Ping'),
              DashboardDataRow(
                label: 'Domain',
                value: dnsTarget(f),
                keepValueTogether: true,
              ),
              _PingRow(label: 'Results', ping: f.pingGoogle),
              _TcpRow(result: f.tcpGoogle80),
              if (f.hasStun()) ...[
                const _DetailSectionTitle(title: 'STUN'),
                _StunRow(result: f.stun, showTitle: false),
              ],
            ],
        ],
      ),
    );
  }
}

class LldpPanel extends StatelessWidget {
  /// Creates an LLDP panel for [report].
  const LldpPanel({
    super.key,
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
    final neighbor = report?.lldp;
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
                  value: dashboardText(observedText(neighbor.systemName)),
                ),
                DashboardDataRow(
                  label: 'Port name',
                  value: dashboardText(observedText(neighbor.portDescription)),
                ),
                DashboardDataRow(
                  label: 'VLAN ID',
                  value: neighbor.hasPvid()
                      ? dashboardText(neighbor.pvid)
                      : 'Not advertised',
                ),
                DashboardDataRow(
                  label: 'VLAN name',
                  value: observedText(neighbor.vlanName),
                ),
              ],
            ),
      child: neighbor == null
          ? const DashboardEmptyDetail(text: 'No LLDP neighbor detected.')
          : Column(
              children: [
                DashboardDataRow(
                  label: 'System name',
                  value: dashboardText(observedText(neighbor.systemName)),
                ),
                DashboardDataRow(
                  label: 'Port name',
                  value: dashboardText(observedText(neighbor.portDescription)),
                ),
                DashboardDataRow(
                  label: 'VLAN ID',
                  value: neighbor.hasPvid()
                      ? dashboardText(neighbor.pvid)
                      : 'Not advertised',
                ),
                DashboardDataRow(
                  label: 'VLAN name',
                  value: observedText(neighbor.vlanName),
                ),
                DashboardDataRow(
                  label: 'Description',
                  value: dashboardText(
                    observedText(neighbor.systemDescription),
                  ),
                ),
                DashboardDataRow(
                  label: 'TTL',
                  value: dashboardDuration(neighbor.ttlS),
                ),
              ],
            ),
    );
  }
}

class _PingRow extends StatelessWidget {
  const _PingRow({required this.label, required this.ping});

  final String label;
  final pb.Probes ping;

  @override
  Widget build(BuildContext context) {
    if (ping.state != pb.TestState.DONE) {
      return DashboardDataRow(
        label: label,
        value: testStatus(ping.state, ping.reason),
      );
    }
    final received = _packetCount(ping.received);
    final sent = _packetCount(ping.sent);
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
            label: 'Loss',
            value: '${ping.lossPct.toStringAsFixed(1)}%',
          ),
          DashboardDataRow(
            label: 'RTT average',
            value: received > 0 ? _milliseconds(ping.rttAvgMs) : '—',
          ),
          DashboardDataRow(
            label: 'RTT range',
            value: received > 0 ? _rttRange(ping.rttMinMs, ping.rttMaxMs) : '—',
          ),
          DashboardDataRow(
            label: 'Jitter',
            value: received > 0 ? _milliseconds(ping.jitterMs) : '—',
          ),
        ],
      ),
    );
  }
}

class _TcpRow extends StatelessWidget {
  const _TcpRow({required this.result});

  final pb.Tcp result;

  @override
  Widget build(BuildContext context) {
    final ran = result.state == pb.TestState.DONE;
    final ok = ran && result.ok == true;
    final label = 'DNS TCP :${ran ? result.port : 80}';
    final value = !ran
        ? testStatus(result.state, result.reason)
        : ok
        ? 'Success ${_milliseconds(result.connectMs)}'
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

  final pb.Tcp result;

  @override
  Widget build(BuildContext context) {
    final ran = result.state == pb.TestState.DONE;
    final ok = ran && result.ok == true;
    final style = dashboardBodyTextStyle(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'DNS TCP :80',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(color: dashboardMutedColor(context)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              !ran
                  ? testStatus(result.state, result.reason)
                  : ok
                  ? 'Success'
                  : 'Failed',
              textAlign: TextAlign.right,
              style: style.copyWith(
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

class _StunRow extends StatelessWidget {
  const _StunRow({required this.result, this.showTitle = true});

  final pb.Probes result;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    if (result.state != pb.TestState.DONE) {
      return DashboardDataRow(
        label: showTitle ? 'STUN' : 'Results',
        value: testStatus(result.state, result.reason),
      );
    }
    final received = _packetCount(result.received);
    final sent = _packetCount(result.sent);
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
              '$received of $sent packets received; ${_percent(result.lossPct)}% loss',
          child: ExcludeSemantics(
            child: _PacketDistributionBar(received: received, sent: sent),
          ),
        ),
        _StunPacketsRow(
          received: received,
          sent: sent,
          lossPct: result.lossPct,
        ),
        DashboardDataRow(
          label: 'RTT average',
          value: received > 0 ? _milliseconds(result.rttAvgMs) : '—',
        ),
        DashboardDataRow(
          label: 'RTT range',
          value: received > 0
              ? _rttRange(result.rttMinMs, result.rttMaxMs)
              : '—',
        ),
        DashboardDataRow(
          label: 'Jitter',
          value: received > 0 ? _milliseconds(result.jitterMs) : '—',
        ),
        DashboardDataRow(
          label: 'Out of order',
          value:
              '${_packetCount(result.outOfOrder)} (${_percent(result.outOfOrderPct)}%)',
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
  final pb.Probes ping;

  @override
  Widget build(BuildContext context) {
    if (ping.state != pb.TestState.DONE) {
      return DashboardDataRow(
        label: label,
        value: testStatus(ping.state, ping.reason),
      );
    }
    final received = _packetCount(ping.received);
    final sent = _packetCount(ping.sent);
    final status = '$received/$sent';
    final color = received == 0
        ? dashboardErrorColor(context)
        : received > 0 && received == sent
        ? dashboardSuccessColor(context)
        : received > 0
        ? dashboardWarningColor(context)
        : dashboardMutedColor(context);
    final latency = received > 0 ? _milliseconds(ping.rttAvgMs) : '—';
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
                color: received > 0 ? dashboardSuccessColor(context) : null,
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

  final pb.Probes result;

  @override
  Widget build(BuildContext context) {
    final ran = result.state == pb.TestState.DONE;
    final received = ran ? _packetCount(result.received) : 0;
    final sent = ran ? _packetCount(result.sent) : 0;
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
                          '$received of $sent packets received; ${_percent(result.lossPct)}% loss',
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
                      '${_percent(result.lossPct)}%',
                      textAlign: TextAlign.right,
                      style: dashboardBodyTextStyle(context)
                          .copyWith(color: _lossColor(context, result.lossPct)),
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: Text(
                testStatus(result.state, result.reason),
                style: dashboardBodyTextStyle(context)
                    .copyWith(color: dashboardMutedColor(context)),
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
        style: dashboardBodyTextStyle(context)
            .copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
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
