import 'dart:async';

import '../../data/ble/generated/report.pb.dart' as pb;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';

class EthernetPanel extends StatefulWidget {
  /// Creates a connectivity panel for [client] and [report].
  const EthernetPanel({
    super.key,
    required this.client,
    required this.report,
    required this.connectivityReportPending,
    required this.waitingForCarrier,
    required this.onSetLinkEnabled,
    this.initiallyExpanded = false,
  });

  /// Client that runs connectivity actions.
  final EtherGallopClient client;

  /// Latest tester report, if one is ready.
  final EtherGallopReport? report;

  /// True while the app waits for a connectivity report.
  final bool connectivityReportPending;

  /// Whether a link enable command is waiting for carrier.
  final bool waitingForCarrier;

  /// Starts a link toggle from this panel.
  final Future<void> Function(bool enabled) onSetLinkEnabled;

  /// Whether both address families start expanded.
  final bool initiallyExpanded;

  @override
  State<EthernetPanel> createState() => _EthernetPanelState();
}

class _EthernetPanelState extends State<EthernetPanel> {
  late bool _ipv4Expanded = widget.initiallyExpanded;
  late bool _ipv6Expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final client = widget.client;
    final dhcp = report?.ipv4Dhcp;
    final ipv6 = report?.connection?.ipv6;
    final leaseValid = dhcp != null;
    final enabled = report?.connection?.enabled == true;
    final linkUp = report?.linkUp == true;
    final updating =
        widget.connectivityReportPending || client.connectivityActionBusy;
    final link = DashboardDataRow(
      label: 'Link',
      value: report?.connection == null
          ? 'Waiting for tester'
          : !enabled
          ? 'Disabled'
          : linkUp
          ? 'Up'
          : 'Enabled, no carrier',
      valueColor: report?.connection == null
          ? null
          : linkUp
          ? dashboardSuccessColor(context)
          : dashboardErrorColor(context),
    );
    final dhcpIp = DashboardDataRow(
      label: 'DHCP IP',
      keepValueTogether: true,
      value: _address(dhcp?.ip, report?.ipv4PrefixLength),
    );
    final slaacIp = DashboardDataRow(
      label: 'SLAAC IP',
      ipv6Address: true,
      value: _address(
        linkUp ? ipv6?.address : null,
        ipv6?.hasPrefixLength() == true ? ipv6?.prefixLength : null,
      ),
    );

    return DashboardPanel(
      title: 'Connectivity',
      symbol: 'network',
      expanded: _ipv4Expanded || _ipv6Expanded,
      showChildWhenCollapsed: true,
      onToggle: () => setState(() {
        final expand = !_ipv4Expanded && !_ipv6Expanded;
        _ipv4Expanded = expand;
        _ipv6Expanded = expand;
      }),
      footer: Row(
        children: [
          Expanded(
            child: DashboardButtonClip(
              child: DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: dashboardAmberActionColor(context),
                onPressed:
                    client.status == DeviceStatus.connected &&
                        linkUp &&
                        !client.connectivityActionBusy
                    ? () => unawaited(client.flushAddress())
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Flush Address',
                        style: dashboardBodyTextStyle(context).copyWith(
                          color: dashboardActionForegroundColor(context),
                        ),
                      ),
                    ),
                    if (updating) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        label: 'Updating connectivity',
                        liveRegion: true,
                        child: dashboardProgressIndicator(context, radius: 8),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DashboardButtonClip(
              child: DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: enabled
                    ? const Color(0xFFB42318)
                    : dashboardActionColor(context),
                onPressed:
                    client.status == DeviceStatus.connected &&
                        report?.connection != null &&
                        !widget.waitingForCarrier &&
                        !client.connectivityActionBusy
                    ? () => unawaited(widget.onSetLinkEnabled(!enabled))
                    : null,
                child: Text(
                  enabled ? 'Turn Link Off' : 'Turn Link On',
                  style: TextStyle(
                    color: enabled
                        ? CupertinoColors.white
                        : dashboardActionForegroundColor(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          link,
          _IpSectionHeading(
            title: 'IPv4',
            expanded: _ipv4Expanded,
            onToggle: () => setState(() => _ipv4Expanded = !_ipv4Expanded),
          ),
          dhcpIp,
          if (_ipv4Expanded && leaseValid) ...[
            DashboardDataRow(
              label: 'Gateway',
              value: dashboardText(dhcp.gateway),
            ),
            DashboardDataRow(
              label: 'Netmask',
              value: dashboardText(dhcp.netmask),
            ),
            DashboardDataRow(label: 'DNS', value: dashboardText(dhcp.dnsMain)),
            if (dashboardText(dhcp.dnsBackup) != '—')
              DashboardDataRow(
                label: 'Backup DNS',
                value: dashboardText(dhcp.dnsBackup),
              ),
            DashboardDataRow(
              label: 'Lease time',
              value: dashboardDuration(dhcp.leaseTimeS),
            ),
            DashboardDataRow(
              label: 'Renew in',
              value: dashboardDuration(dhcp.renewTimeS),
            ),
            DashboardDataRow(
              label: 'Rebind in',
              value: dashboardDuration(dhcp.rebindTimeS),
            ),
            if (dhcp.capportOptionPresent == true)
              DashboardDataRow(
                label: 'Captive portal option',
                value: dhcp.capportOptionCaptive == true
                    ? 'Captive'
                    : 'Not captive',
              ),
            _RawDhcpOptions(options: report?.options?.rawOptions),
          ] else if (_ipv4Expanded)
            DashboardEmptyDetail(
              text: report?.connection == null
                  ? 'Connect to a tester to see link and lease details.'
                  : 'No DHCPv4 lease available.',
            ),
          dashboardFamilyDivider(context),
          _IpSectionHeading(
            title: 'IPv6',
            expanded: _ipv6Expanded,
            onToggle: () => setState(() => _ipv6Expanded = !_ipv6Expanded),
          ),
          slaacIp,
          if (_ipv6Expanded)
            if (ipv6 == null)
              const DashboardEmptyDetail(
                text: 'No IPv6 connection details available.',
              )
            else ...[
              DashboardDataRow(
                label: 'Link-local IP',
                ipv6Address: true,
                value: _address(
                  ipv6.linkLocalAddress,
                  ipv6.hasLinkLocalPrefixLength()
                      ? ipv6.linkLocalPrefixLength
                      : null,
                ),
              ),
              DashboardDataRow(
                label: 'Router',
                ipv6Address: true,
                value: dashboardText(ipv6.router),
              ),
              DashboardDataRow(
                label: 'Router lifetime',
                value: dashboardDuration(ipv6.routerLifetimeS),
              ),
              DashboardDataRow(
                label: 'Router advertisement',
                value: _yesNo(ipv6.raSeen),
              ),
              DashboardDataRow(
                label: 'RA managed flag',
                value: _yesNo(ipv6.raManaged),
              ),
              DashboardDataRow(
                label: 'RA other flag',
                value: _yesNo(ipv6.raOther),
              ),
              DashboardDataRow(
                label: 'Stateless DHCPv6 enabled',
                value: _yesNo(ipv6.dhcp6Enabled),
              ),
              DashboardDataRow(
                label: 'DNS',
                ipv6Address: true,
                value: dashboardText(ipv6.dnsMain),
              ),
              DashboardDataRow(
                label: 'Backup DNS',
                ipv6Address: true,
                value: dashboardText(ipv6.dnsBackup),
              ),
            ],
        ],
      ),
    );
  }

  String _address(String? address, int? prefix) =>
      address == null || address.isEmpty
      ? '—'
      : dashboardText(address) + (prefix == null ? '' : '/$prefix');

  String _yesNo(Object? value) => switch (value) {
    true => 'Yes',
    false => 'No',
    _ => '—',
  };
}

class _IpSectionHeading extends StatelessWidget {
  const _IpSectionHeading({
    required this.title,
    required this.expanded,
    required this.onToggle,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      title,
      style: dashboardBodyTextStyle(context)
          .copyWith(fontWeight: FontWeight.w600),
    );
    const padding = EdgeInsets.symmetric(vertical: 6);
    return Semantics(
      expanded: expanded,
      child: DashboardActionButton(
        padding: padding,
        minSize: 0,
        onPressed: onToggle,
        child: Row(
          children: [
            Expanded(child: label),
            Icon(
              dashboardUsesMaterial(context)
                  ? expanded
                        ? material.Icons.expand_less
                        : material.Icons.expand_more
                  : expanded
                  ? CupertinoIcons.chevron_up
                  : CupertinoIcons.chevron_down,
              size: 16,
              color: dashboardMutedColor(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _RawDhcpOptions extends StatefulWidget {
  const _RawDhcpOptions({required this.options});

  final List<pb.DhcpOption>? options;

  @override
  State<_RawDhcpOptions> createState() => _RawDhcpOptionsState();
}

class _RawDhcpOptionsState extends State<_RawDhcpOptions> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    if (options == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardActionButton(
          padding: const EdgeInsets.symmetric(vertical: 8),
          onPressed: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Raw DHCP options (${options.length})',
                  style: dashboardBodyTextStyle(context),
                ),
              ),
              Icon(
                dashboardUsesMaterial(context)
                    ? _expanded
                          ? material.Icons.expand_less
                          : material.Icons.expand_more
                    : _expanded
                    ? CupertinoIcons.chevron_up
                    : CupertinoIcons.chevron_down,
                size: 16,
              ),
            ],
          ),
        ),
        if (_expanded)
          for (final item in options) _DhcpOptionRow(item: item),
      ],
    );
  }
}

class _DhcpOptionRow extends StatelessWidget {
  const _DhcpOptionRow({required this.item});

  final pb.DhcpOption item;

  @override
  Widget build(BuildContext context) {
    final length = item.originalLength;
    final details = [
      '$length bytes',
      if (length > item.value.length) 'truncated',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            dhcp4OptionName(item.code),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: dashboardBodyTextStyle(context),
          ),
        ),
        if (details.isNotEmpty)
          DashboardDataRow(label: 'Length', value: details),
        DashboardDataRow(
          label: 'Value',
          value: length > item.value.length
              ? item.value
                    .map((x) => x.toRadixString(16).padLeft(2, '0'))
                    .join(' ')
              : decodeDhcp4OptionValue(item.code, item.value),
        ),
      ],
    );
  }
}
