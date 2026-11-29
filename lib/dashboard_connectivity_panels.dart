import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'capture.dart';
import 'ethergallop_ble_client.dart';
import 'ethergallop_report.dart';
import 'ipv6_format.dart';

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
                connected
                    ? CupertinoIcons.dot_radiowaves_left_right
                    : CupertinoIcons.bluetooth,
                color: color,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusText,
                  style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
                ),
              ),
              if (connecting || reconnecting || scanning)
                const CupertinoActivityIndicator(),
            ],
          ),
          if (scanning) ...[
            const SizedBox(height: 8),
            Text(
              'Keep the tester nearby and powered on.',
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ],
          if (reconnecting) ...[
            const SizedBox(height: 8),
            Text(
              'Will retry automatically.',
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ],
          if (client.devices.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final device in client.devices)
              // Intentionally still CupertinoButton: CNButton only takes a
              // label/icon, not an arbitrary child like this multi-part row.
              CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 10),
                onPressed: () => unawaited(client.connect(device)),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.dot_radiowaves_left_right),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        device.name,
                        textAlign: TextAlign.left,
                        style: CupertinoTheme.of(context).textTheme.textStyle,
                      ),
                    ),
                    Text(
                      '${device.rssi} dBm',
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(
                            color: CupertinoColors.secondaryLabel.resolveFrom(
                              context,
                            ),
                          ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(CupertinoIcons.chevron_right, size: 16),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: DashboardButtonClip(
              child: CupertinoButton.filled(
                borderRadius: BorderRadius.zero,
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
                  const CupertinoActivityIndicator(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Updating connectivity',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(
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
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                borderRadius: BorderRadius.zero,
                color: const Color(0xFFB45309),
                onPressed:
                    client.status == DeviceStatus.connected &&
                        linkUp &&
                        !client.connectivityActionBusy
                    ? () => unawaited(client.flushAddress())
                    : null,
                child: Text(
                  'Flush Address',
                  style: CupertinoTheme.of(context).textTheme.textStyle
                      .copyWith(color: CupertinoColors.white),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DashboardButtonClip(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                borderRadius: BorderRadius.zero,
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
        // Left as CupertinoButton: custom Row child (label + chevron).
        CupertinoButton(
          padding: const EdgeInsets.symmetric(vertical: 8),
          onPressed: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Raw DHCP options (${uniqueOptions.length})',
                  style: CupertinoTheme.of(context).textTheme.textStyle,
                ),
              ),
              Icon(
                _expanded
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
            style: CupertinoTheme.of(context).textTheme.textStyle,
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
class DashboardPanel extends StatelessWidget {
  /// Creates a panel with an optional title, summary, and footer.
  const DashboardPanel({
    this.title,
    this.symbol,
    this.summary,
    this.expanded,
    this.onToggle,
    this.footer,
    required this.child,
  });

  /// Title to show above the panel content.
  final String? title;

  /// SF Symbol name to show beside [title].
  final String? symbol;

  /// Content to show while the panel is closed.
  final Widget? summary;

  /// True when the panel detail is open. Null shows a fixed panel.
  final bool? expanded;

  /// Callback for the panel title and hit regions.
  final VoidCallback? onToggle;

  /// Actions to show below the details.
  final Widget? footer;

  /// Main panel content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = CupertinoTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
          context,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null && expanded != null) ...[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: onToggle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (symbol != null) ...[
                              CNIcon(
                                symbol: CNSymbol(symbol!),
                                size: 18,
                                color: CupertinoColors.secondaryLabel
                                    .resolveFrom(context),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                title!,
                                style: colors.textTheme.navTitleTextStyle,
                                textAlign: TextAlign.left,
                              ),
                            ),
                            Icon(
                              expanded!
                                  ? CupertinoIcons.chevron_up
                                  : CupertinoIcons.chevron_down,
                              size: 16,
                              color: CupertinoColors.secondaryLabel.resolveFrom(
                                context,
                              ),
                            ),
                          ],
                        ),
                        if (!expanded! && summary != null) ...[
                          const SizedBox(height: 6),
                          summary!,
                        ],
                      ],
                    ),
                  ),
                  if (expanded!) ...[const SizedBox(height: 6), child],
                  if (footer != null) ...[const SizedBox(height: 12), footer!],
                ] else if (title != null) ...[
                  Row(
                    children: [
                      if (symbol != null) ...[
                        CNIcon(
                          symbol: CNSymbol(symbol!),
                          size: 18,
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(title!, style: colors.textTheme.navTitleTextStyle),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (expanded == null) child,
              ],
            ),
          ),
          if (expanded != null && onToggle != null) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 18,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onToggle,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              top: 18,
              left: 0,
              width: 18,
              height: 30,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onToggle,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              top: 18,
              right: 0,
              width: 18,
              height: 30,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onToggle,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Aligns a dashboard label with its value.
class DashboardDataRow extends StatelessWidget {
  /// Creates a row that shows [label] and [value].
  const DashboardDataRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  /// Label to show at the start of the row.
  final String label;

  /// Value to align at the end of the row.
  final String value;

  /// Optional color for [value].
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = CupertinoTheme.of(context).textTheme.textStyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: style.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: style.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clips a dashboard button to the app panel shape.
class DashboardButtonClip extends StatelessWidget {
  /// Creates a clipped button with [child].
  const DashboardButtonClip({required this.child});

  /// Button content to clip.
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: ShapeBorderClipper(
      shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: child,
  );
}

/// Shows muted text when dashboard details are empty.
class DashboardEmptyDetail extends StatelessWidget {
  /// Creates an empty detail message with [text].
  const DashboardEmptyDetail({required this.text});

  /// Message to show.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    );
  }
}

/// Formats a report value for dashboard display.
String dashboardText(dynamic value) {
  if (value == null || value == '') return '—';
  return formatIpv6Literal(value.toString());
}

/// Formats seconds as a short dashboard duration.
String dashboardDuration(dynamic value) {
  if (value is! num || value < 0) return '—';
  final seconds = value.round();
  if (seconds >= 3600) {
    return '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';
  }
  if (seconds >= 60) return '${seconds ~/ 60}m ${seconds % 60}s';
  return '$seconds s';
}
