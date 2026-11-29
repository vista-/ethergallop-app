import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;

import 'capture.dart';
import 'ethergallop_ble_client.dart';
import 'ethergallop_report.dart';
import 'dashboard_common.dart';

/// Shows tester status and available connection actions.
class ConnectionPanel extends StatelessWidget {
  /// Creates a panel for [client].
  const ConnectionPanel({required this.client});

  /// Client that supplies connection state and actions.
  final EtherGallopClient client;

  @override
  Widget build(BuildContext context) {
    final connected = client.status == DeviceStatus.connected;
    final scanning = client.status == DeviceStatus.scanning;
    final connecting = client.status == DeviceStatus.connecting;
    final reconnecting = client.status == DeviceStatus.reconnecting;
    final color = connected
        ? CupertinoColors.systemGreen.resolveFrom(context)
        : reconnecting
        ? CupertinoColors.systemYellow.resolveFrom(context)
        : client.status == DeviceStatus.disconnected &&
              client.deviceName != null
        ? CupertinoColors.systemRed.resolveFrom(context)
        : CupertinoColors.secondaryLabel.resolveFrom(context);
    final statusText = connected
        ? 'Connected to ${client.deviceName ?? 'EtherGallop'}'
        : scanning
        ? 'Searching nearby testers'
        : connecting
        ? 'Connecting to ${client.deviceName ?? 'EtherGallop'}'
        : reconnecting
        ? 'Reconnecting to ${client.deviceName ?? 'EtherGallop'}'
        : client.deviceName != null
        ? 'Disconnected from ${client.deviceName}'
        : 'No tester connected';

    return DashboardPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                dashboardUsesMaterial(context)
                    ? connected
                          ? material.Icons.wifi
                          : material.Icons.bluetooth
                    : connected
                    ? CupertinoIcons.dot_radiowaves_left_right
                    : CupertinoIcons.bluetooth,
                color: color,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusText,
                  style: dashboardTitleTextStyle(context),
                ),
              ),
              if (connecting || reconnecting || scanning)
                dashboardProgressIndicator(context),
            ],
          ),
          if (scanning) ...[
            const SizedBox(height: 8),
            Text(
              'Keep the tester nearby and powered on.',
              style: dashboardBodyTextStyle(context).copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ],
          if (reconnecting) ...[
            const SizedBox(height: 8),
            Text(
              'Will retry automatically.',
              style: dashboardBodyTextStyle(context).copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ],
          if (client.devices.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final device in client.devices)
              DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 10),
                onPressed: () => unawaited(client.connect(device)),
                child: Row(
                  children: [
                    Icon(
                      dashboardUsesMaterial(context)
                          ? material.Icons.wifi
                          : CupertinoIcons.dot_radiowaves_left_right,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        device.name,
                        textAlign: TextAlign.left,
                        style: dashboardBodyTextStyle(context),
                      ),
                    ),
                    Text(
                      '${device.rssi} dBm',
                      style: dashboardBodyTextStyle(context).copyWith(
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      dashboardUsesMaterial(context)
                          ? material.Icons.chevron_right
                          : CupertinoIcons.chevron_right,
                      size: 16,
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: DashboardButtonClip(
              child: DashboardActionButton(
                filled: true,
                onPressed: connecting
                    ? null
                    : scanning
                    ? () => unawaited(client.stopScan())
                    : () => unawaited(client.scan()),
                child: Text(
                  scanning
                      ? 'Stop scanning'
                      : connected
                      ? 'Find another tester'
                      : 'Find tester',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows link and DHCP details with connectivity actions.
class EthernetPanel extends StatelessWidget {
  /// Creates a connectivity panel for [client] and [report].
  const EthernetPanel({
    required this.client,
    required this.report,
    required this.connectivityReportPending,
    required this.expanded,
    required this.onToggle,
  });

  /// Client that runs connectivity actions.
  final EtherGallopClient client;

  /// Latest tester report, if one is ready.
  final EtherGallopReport? report;

  /// True while the app waits for a connectivity report.
  final bool connectivityReportPending;

  /// True when the detail section is open.
  final bool expanded;

  /// Callback that changes the detail state.
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final dhcp = report?.section('dhcp');
    final leaseValid = dhcp?['valid'] == true;
    final linkUp = report?.linkUp == true;
    final linkStatus = report == null
        ? 'Waiting for tester'
        : linkUp
        ? 'Up'
        : 'Down';

    return DashboardPanel(
      title: 'Connectivity',
      symbol: 'network',
      expanded: expanded,
      onToggle: onToggle,
      summary: Column(
        children: [
          DashboardDataRow(
            label: 'Link',
            value: linkStatus,
            valueColor: report == null
                ? null
                : linkUp
                ? CupertinoColors.systemGreen.resolveFrom(context)
                : CupertinoColors.systemRed.resolveFrom(context),
          ),
          if (connectivityReportPending || client.connectivityActionBusy)
            Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 4),
              child: Row(
                children: [
                  dashboardProgressIndicator(context),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Updating connectivity',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dashboardBodyTextStyle(context).copyWith(
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          DashboardDataRow(
            label: 'DHCP status',
            value: leaseValid
                ? 'Configured'
                : report == null
                ? 'Waiting for tester'
                : 'Not configured',
          ),
          DashboardDataRow(
            label: 'DHCP IP',
            value: leaseValid ? dashboardText(dhcp?['ip']) : '—',
          ),
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: DashboardButtonClip(
              child: DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: const Color(0xFFB45309),
                onPressed:
                    client.status == DeviceStatus.connected &&
                        linkUp &&
                        !client.connectivityActionBusy
                    ? () => unawaited(client.flushAddress())
                    : null,
                child: Text(
                  'Flush Address',
                  style: dashboardBodyTextStyle(context)
                      .copyWith(color: CupertinoColors.white),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DashboardButtonClip(
              child: DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: linkUp
                    ? const Color(0xFFB42318)
                    : CupertinoColors.activeBlue.resolveFrom(context),
                onPressed:
                    client.status == DeviceStatus.connected &&
                        !client.connectivityActionBusy
                    ? () => unawaited(client.setLinkEnabled(!linkUp))
                    : null,
                child: Text(
                  linkUp ? 'Turn Link Off' : 'Turn Link On',
                  style: const TextStyle(color: CupertinoColors.white),
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          DashboardDataRow(
            label: 'Link',
            value: report == null
                ? 'Waiting for tester'
                : linkUp
                ? 'Up'
                : 'Down',
            valueColor: report == null
                ? null
                : linkUp
                ? CupertinoColors.systemGreen.resolveFrom(context)
                : CupertinoColors.systemRed.resolveFrom(context),
          ),
          DashboardDataRow(
            label: 'IPv4',
            value: report == null
                ? '—'
                : report!.ipv4Configured
                ? 'Configured'
                : 'Not configured',
          ),
          if (leaseValid) ...[
            DashboardDataRow(
              label: 'Address',
              value: dashboardText(dhcp?['ip']),
            ),
            DashboardDataRow(
              label: 'Gateway',
              value: dashboardText(report?.dhcpGateway),
            ),
            DashboardDataRow(
              label: 'Netmask',
              value: dashboardText(dhcp?['netmask']),
            ),
            DashboardDataRow(
              label: 'DNS',
              value: dashboardText(dhcp?['dnsMain']),
            ),
            if (dashboardText(dhcp?['dnsBackup']) != '—')
              DashboardDataRow(
                label: 'Backup DNS',
                value: dashboardText(dhcp?['dnsBackup']),
              ),
            DashboardDataRow(
              label: 'Lease time',
              value: dashboardDuration(dhcp?['leaseTimeS']),
            ),
            DashboardDataRow(
              label: 'Renew in',
              value: dashboardDuration(dhcp?['renewTimeS']),
            ),
            DashboardDataRow(
              label: 'Rebind in',
              value: dashboardDuration(dhcp?['rebindTimeS']),
            ),
            if (dhcp?['capportOptionPresent'] == true)
              DashboardDataRow(
                label: 'Captive portal option',
                value: dhcp?['capportOptionCaptive'] == true
                    ? 'Captive'
                    : 'Not captive',
              ),
            _RawDhcpOptions(options: dhcp?['rawOptions']),
          ] else
            DashboardEmptyDetail(
              text: report == null
                  ? 'Connect to a tester to see link and lease details.'
                  : 'No DHCPv4 lease available.',
            ),
        ],
      ),
    );
  }
}

class _RawDhcpOptions extends StatefulWidget {
  const _RawDhcpOptions({required this.options});

  final dynamic options;

  @override
  State<_RawDhcpOptions> createState() => _RawDhcpOptionsState();
}

class _RawDhcpOptionsState extends State<_RawDhcpOptions> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    if (options is! List || options.isEmpty) return const SizedBox.shrink();
    final uniqueOptions = _uniqueDhcpOptions(options);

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
                  'Raw DHCP options (${uniqueOptions.length})',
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
          for (final item in uniqueOptions) _DhcpOptionRow(item: item),
      ],
    );
  }
}

List<Map<String, dynamic>> _uniqueDhcpOptions(List<dynamic> options) {
  final seen = <String>{};
  final unique = <Map<String, dynamic>>[];
  for (final item in options) {
    if (item is! Map<String, dynamic>) continue;
    final key = [
      item['code'],
      item['originalLength'],
      item['truncated'],
      item['valueHex'],
    ].join('|');
    if (seen.add(key)) unique.add(item);
  }
  return unique;
}

String _dhcpOptionTitle(Map<String, dynamic> item) {
  final code = item['code'];
  return code is int ? dhcp4OptionName(code) : 'DHCP option';
}

String _dhcpOptionValue(Map<String, dynamic> item) {
  final raw = dashboardText(item['valueHex']);
  final code = item['code'];
  if (item['truncated'] == true || code is! int || raw == '—') return raw;
  final compactHex = raw.replaceAll(RegExp(r'\s+'), '');
  if (compactHex.length.isOdd ||
      !RegExp(r'^[0-9a-fA-F]*$').hasMatch(compactHex)) {
    return raw;
  }
  final bytes = [
    for (var index = 0; index < compactHex.length; index += 2)
      int.parse(compactHex.substring(index, index + 2), radix: 16),
  ];
  final originalLength = item['originalLength'];
  if (originalLength is int && bytes.length != originalLength) return raw;
  final decoded = decodeDhcp4OptionValue(code, bytes);
  return decoded.contains('(malformed length') ? raw : decoded;
}

class _DhcpOptionRow extends StatelessWidget {
  const _DhcpOptionRow({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final length = item['originalLength'];
    final details = [
      if (length is int) '$length bytes',
      if (item['truncated'] == true) 'truncated',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            _dhcpOptionTitle(item),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: dashboardBodyTextStyle(context),
          ),
        ),
        if (details.isNotEmpty)
          DashboardDataRow(label: 'Length', value: details),
        DashboardDataRow(label: 'Value', value: _dhcpOptionValue(item)),
      ],
    );
  }
}

/// Shows a shared dashboard panel and its optional details.
