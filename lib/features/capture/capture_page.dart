import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/capture/capture_display_controller.dart';
import 'package:ethergallop/features/capture/capture_session_controller.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';

bool _captureUsesMaterial(BuildContext context) =>
    material.Theme.of(context).platform == TargetPlatform.android &&
    context.findAncestorWidgetOfExactType<CupertinoApp>() == null;

Color _capturePrimary(BuildContext context) => _captureUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.onSurface
    : CupertinoColors.label.resolveFrom(context);

Color _captureSecondary(BuildContext context) => _captureUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.onSurfaceVariant
    : CupertinoColors.secondaryLabel.resolveFrom(context);

Color _captureError(BuildContext context) => _captureUsesMaterial(context)
    ? material.Theme.of(context).colorScheme.error
    : CupertinoColors.systemRed.resolveFrom(context);

String _captureMono(BuildContext context) =>
    _captureUsesMaterial(context) ? 'monospace' : 'SF Mono';

/// Shows captured packets and display controls for one tester.
class CapturePage extends StatefulWidget {
  /// Creates a page with an app-owned session controller when available.
  const CapturePage({super.key, required this.client, this.sessionController});

  /// Client that supplies capture records and tester state.
  final EtherGallopClient client;

  /// Session owner supplied by the app, if one is available.
  final CaptureSessionController? sessionController;

  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> {
  static final Expando<CaptureDecodedPacket> _decodedCache = Expando();
  final _filterController = TextEditingController();
  final _scrollController = ScrollController();
  final _display = CaptureDisplayController();
  late final CaptureSessionController _session;
  late final Listenable _animation;
  late final bool _ownsSession;
  bool _scrollRebuildScheduled = false;

  bool get _useMaterial => _captureUsesMaterial(context);

  Widget _platformScrollbar(Widget child) => _useMaterial
      ? material.Scrollbar(controller: _scrollController, child: child)
      : CupertinoScrollbar(
          controller: _scrollController,
          thickness: 3,
          thicknessWhileDragging: 6,
          child: child,
        );

  @override
  void initState() {
    super.initState();
    _ownsSession = widget.sessionController == null;
    _session =
        widget.sessionController ?? CaptureSessionController(widget.client);
    _animation = Listenable.merge([widget.client, _session]);
    _scrollController.addListener(_onScroll);
    unawaited(_session.refreshCaptureStatus());
  }

  @override
  void dispose() {
    if (_ownsSession) _session.dispose();
    _filterController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final atTop =
        _scrollController.offset <=
        _scrollController.position.minScrollExtent + 1;
    if (atTop && _display.isPaused) {
      _display.resume();
      _rebuildAfterScroll();
    } else if (!atTop && !_display.isPaused) {
      _display.pause(widget.client.captureRecords);
      _rebuildAfterScroll();
    }
  }

  void _rebuildAfterScroll() {
    if (_scrollRebuildScheduled) return;
    _scrollRebuildScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollRebuildScheduled = false;
      if (mounted) setState(() {});
    });
  }

  void _jumpToLive() {
    _scrollController.animateTo(
      _scrollController.position.minScrollExtent,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _setFilter(String value) {
    _display.setFilter(value);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: true,
    bottom: false,
    child: AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final connected = widget.client.status == DeviceStatus.connected;
        final status = widget.client.captureStatus;
        final active = connected && status?.active == true;
        final records = widget.client.captureRecords;
        final displayed = _display.displayedRecords(records, _decoded);

        return Stack(
          children: [
            _platformScrollbar(
              CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 7),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _useMaterial
                              ? material.Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerLow
                              : CupertinoColors.secondarySystemGroupedBackground
                                    .resolveFrom(context),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                runSpacing: 4,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_useMaterial)
                                        Icon(
                                          material.Icons.list_alt,
                                          size: 18,
                                          color: material.Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        )
                                      else
                                        CNIcon(
                                          symbol: const CNSymbol(
                                            'list.bullet.rectangle',
                                          ),
                                          size: 18,
                                          color: CupertinoColors.secondaryLabel
                                              .resolveFrom(context),
                                        ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          'Packet capture',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: _useMaterial
                                              ? material.Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                              : CupertinoTheme.of(context)
                                                    .textTheme
                                                    .navTitleTextStyle,
                                        ),
                                      ),
                                    ],
                                  ),
                                  _StatusPill(
                                    active: active,
                                    connected: connected,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final compact = constraints.maxWidth < 290;
                                  return Row(
                                    children: [
                                      Expanded(
                                        child: _useMaterial
                                            ? material.TextField(
                                                controller: _filterController,
                                                onChanged: _setFilter,
                                                onTapOutside: (_) =>
                                                    FocusManager
                                                        .instance
                                                        .primaryFocus
                                                        ?.unfocus(),
                                                decoration:
                                                    const material.InputDecoration(
                                                      hintText:
                                                          'Display filter',
                                                      prefixIcon: material.Icon(
                                                        material.Icons.search,
                                                      ),
                                                      isDense: true,
                                                      border:
                                                          material.OutlineInputBorder(),
                                                    ),
                                              )
                                            : TapRegion(
                                                onTapOutside: (_) =>
                                                    FocusManager
                                                        .instance
                                                        .primaryFocus
                                                        ?.unfocus(),
                                                child: CupertinoSearchTextField(
                                                  controller: _filterController,
                                                  placeholder: 'Display filter',
                                                  onChanged: _setFilter,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 4),
                                      _useMaterial
                                          ? material.TextButton.icon(
                                              key: const ValueKey(
                                                'capture-filter-presets',
                                              ),
                                              onPressed: () =>
                                                  _showPresets(context),
                                              icon: const material.Icon(
                                                material.Icons.tune,
                                                size: 18,
                                              ),
                                              label: const Text('Presets'),
                                            )
                                          : CupertinoButton(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: compact ? 4 : 8,
                                                vertical: 5,
                                              ),
                                              onPressed: () =>
                                                  _showPresets(context),
                                              child: compact
                                                  ? Semantics(
                                                      label: 'Display filter presets',
                                                      button: true,
                                                      child: const Icon(
                                                        CupertinoIcons
                                                            .slider_horizontal_3,
                                                      ),
                                                    )
                                                  : const Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text('Presets'),
                                                        SizedBox(width: 3),
                                                        Icon(
                                                          CupertinoIcons
                                                              .chevron_down,
                                                          size: 12,
                                                        ),
                                                      ],
                                                    ),
                                            ),
                                    ],
                                  );
                                },
                              ),
                              if (_display.filterError != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    _display.filterError!,
                                    style: TextStyle(
                                      color: _captureError(context),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 3),
                              Text(
                                '${records.length + widget.client.captureEvicted} received · ${displayed.length} shown',
                                style: TextStyle(
                                  fontFamily: _captureMono(context),
                                  fontSize: 12,
                                  color: _captureSecondary(context),
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (_useMaterial)
                                material.FilledButton(
                                  key: const ValueKey('capture-control'),
                                  onPressed:
                                      _session.busy ||
                                          widget.client.captureBusy ||
                                          !connected ||
                                          !widget.client.captureSupported
                                      ? null
                                      : active
                                      ? () => unawaited(_session.stopCapture())
                                      : () =>
                                            unawaited(_session.startCapture()),
                                  child: Text(
                                    active ? 'Stop capture' : 'Start capture',
                                  ),
                                )
                              else
                                CupertinoButton.filled(
                                  key: const ValueKey('capture-control'),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  onPressed:
                                      _session.busy ||
                                          widget.client.captureBusy ||
                                          !connected ||
                                          !widget.client.captureSupported
                                      ? null
                                      : active
                                      ? () => unawaited(_session.stopCapture())
                                      : () =>
                                            unawaited(_session.startCapture()),
                                  child: Text(
                                    active ? 'Stop capture' : 'Start capture',
                                  ),
                                ),
                              if (connected &&
                                  !widget.client.captureSupported) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Capture is unavailable on this tester.',
                                  style: TextStyle(
                                    color: _captureSecondary(context),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (widget.client.captureError != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  widget.client.captureError!,
                                  style: TextStyle(
                                    color: _captureError(context),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (displayed.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 100),
                        child: Center(
                          child: Text(
                            records.isEmpty
                                ? 'No packets received'
                                : 'No packets match this filter',
                            style: TextStyle(color: _captureSecondary(context)),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => Padding(
                          padding: EdgeInsets.only(
                            bottom: index == displayed.length - 1 ? 100 : 0,
                          ),
                          child: _CaptureRow(
                            key: ValueKey(
                              'capture-packet-${displayed[index].sequence}',
                            ),
                            record: displayed[index],
                            relativeTimestampUs:
                                displayed[index].timestampUs -
                                (widget.client.captureFirstTimestampUs ??
                                    displayed[index].timestampUs),
                            packet: _decoded(displayed[index]),
                            onTap: () =>
                                _showDetails(context, displayed[index]),
                          ),
                        ),
                        childCount: displayed.length,
                      ),
                    ),
                ],
              ),
            ),
            if (_display.isPaused)
              Positioned(
                right: 16,
                bottom: 105,
                child: SizedBox(
                  width: 80,
                  child: _useMaterial
                      ? material.FilledButton.tonalIcon(
                          key: const ValueKey('capture-jump-to-live'),
                          onPressed: _jumpToLive,
                          icon: const material.Icon(
                            material.Icons.arrow_upward,
                            size: 16,
                          ),
                          label: const Text('Live'),
                        )
                      : CNButton(
                          key: const ValueKey('capture-jump-to-live'),
                          label: 'Live',
                          customIcon: CupertinoIcons.chevron_up,
                          onPressed: _jumpToLive,
                          config: const CNButtonConfig(
                            style: CNButtonStyle.glass,
                            minHeight: 44,
                            customIconSize: 10,
                            padding: EdgeInsets.zero,
                            imagePadding: 6,
                            contentPadding: EdgeInsetsDirectional.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            labelFontSize: 14,
                          ),
                        ),
                ),
              ),
          ],
        );
      },
    ),
  );

  CaptureDecodedPacket _decoded(CaptureRecord record) =>
      _decodedCache[record] ??= decodeCapturePacket(record);

  void _showPresets(BuildContext context) {
    const presets = {
      'All': '',
      'ARP / ND': 'arp || icmpv6.type == 133 || icmpv6.type == 134 || icmpv6.type == 135 || icmpv6.type == 136 || icmpv6.type == 137',
      'DHCP ports': 'udp.port == 67 || udp.port == 68 || udp.port == 546 || udp.port == 547',
      'ICMP': 'icmp || icmpv6',
      'TCP': 'tcp',
      'UDP': 'udp',
      'L2 Discovery Protocols': 'lldp || cdp',
      'mDNS / DNS-SD': 'mdns',
    };
    if (_useMaterial) {
      material.showDialog<void>(
        context: context,
        builder: (context) => material.SimpleDialog(
          title: const Text('Display filter presets'),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Filters received packets only. Supports arp, icmp, icmpv6, tcp, udp, lldp, cdp, mdns, ip and ipv6.',
              ),
            ),
            for (final entry in presets.entries)
              material.SimpleDialogOption(
                onPressed: () {
                  _filterController.text = entry.value;
                  _setFilter(entry.value);
                  Navigator.pop(context);
                },
                child: Text(entry.key),
              ),
            material.SimpleDialogOption(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      return;
    }
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Display filter presets'),
        message: const Text(
          'Filters received packets only. Supports arp, icmp, icmpv6, tcp, udp, lldp, cdp, mdns, ip, ipv6; ip.addr/src/dst and ipv6.addr/src/dst address or CIDR; tcp.port, udp.port, icmpv6.type; &&, ||, !, parentheses.',
        ),
        actions: presets.entries
            .map(
              (entry) => CupertinoActionSheetAction(
                onPressed: () {
                  _filterController.text = entry.value;
                  _setFilter(entry.value);
                  Navigator.pop(context);
                },
                child: Text(entry.key),
              ),
            )
            .toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, CaptureRecord record) {
    if (_useMaterial) {
      material.showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => _CaptureDetails(
          record: record,
          relativeTimestampUs:
              record.timestampUs -
              (widget.client.captureFirstTimestampUs ?? record.timestampUs),
          decoded: _decoded(record),
        ),
      );
      return;
    }
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => _CaptureDetails(
        record: record,
        relativeTimestampUs:
            record.timestampUs -
            (widget.client.captureFirstTimestampUs ?? record.timestampUs),
        decoded: _decoded(record),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active, required this.connected});

  final bool active;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final color = _captureUsesMaterial(context)
        ? active
              ? material.Theme.of(context).colorScheme.primary
              : material.Theme.of(context).colorScheme.onSurfaceVariant
        : (active ? CupertinoColors.systemGreen : CupertinoColors.systemGrey)
              .resolveFrom(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          active
              ? 'ACTIVE'
              : connected
              ? 'STOPPED'
              : 'DISCONNECTED',
          style: TextStyle(
            color: active ? color : _captureSecondary(context),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _CaptureRow extends StatelessWidget {
  const _CaptureRow({
    super.key,
    required this.record,
    required this.relativeTimestampUs,
    required this.packet,
    required this.onTap,
  });

  final CaptureRecord record;
  final int relativeTimestampUs;
  final CaptureDecodedPacket packet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final protocolColor = _protocolColor(packet.protocol).resolveFrom(context);
    final directionColor =
        (record.direction == 0
                ? CupertinoColors.systemBlue
                : CupertinoColors.systemPurple)
            .resolveFrom(context);
    final content = Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 82),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: protocolColor.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${record.sequence} · ${packet.networkLayer}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: _captureMono(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _capturePrimary(context),
                      ),
                    ),
                    Text(
                      '${_relative(relativeTimestampUs)} · ${record.originalLength} B',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: _captureMono(context),
                        fontSize: 12,
                        color: _captureSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 4,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _TagPill(label: packet.protocol, color: protocolColor),
                      for (final vlanId in packet.vlanIds)
                        _TagPill(
                          label: 'VLAN $vlanId',
                          color: _captureSecondary(context),
                        ),
                      if (record.truncated)
                        _TagPill(
                          label: 'TRUNC',
                          color: CupertinoColors.systemOrange.resolveFrom(
                            context,
                          ),
                        ),
                      _TagPill(
                        label: record.direction == 0 ? 'RX' : 'TX',
                        color: directionColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _endpointColumn(
                  context,
                  'Src',
                  packet.sourceMac,
                  packet.sourceAddress,
                  packet.ipVersion,
                  rightAligned: true,
                ),
              ),
              const SizedBox(width: 5),
              Icon(
                _captureUsesMaterial(context)
                    ? material.Icons.arrow_forward
                    : CupertinoIcons.arrow_right,
                size: 14,
                color: _captureSecondary(context),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: _endpointColumn(
                  context,
                  'Dst',
                  packet.destinationMac,
                  packet.destinationAddress,
                  packet.ipVersion,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return _captureUsesMaterial(context)
        ? material.Material(
            color: material.Colors.transparent,
            child: material.InkWell(onTap: onTap, child: content),
          )
        : CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onTap,
            child: content,
          );
  }

  Widget _endpointColumn(
    BuildContext context,
    String label,
    String? mac,
    String? address,
    int? version, {
    bool rightAligned = false,
  }) => Column(
    crossAxisAlignment: rightAligned
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      Text(
        label,
        textAlign: rightAligned ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          color: _captureSecondary(context),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      Text(
        mac ?? '—',
        textAlign: rightAligned ? TextAlign.right : TextAlign.left,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: _captureMono(context),
          fontSize: 12,
          color: _capturePrimary(context),
        ),
      ),
      Text(
        version == null ? ' ' : _packetIp(address),
        textAlign: rightAligned ? TextAlign.right : TextAlign.left,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: _captureMono(context),
          fontSize: 12,
          color: _capturePrimary(context),
        ),
      ),
    ],
  );

  String _packetIp(String? address) => address ?? 'Unavailable';

  String _relative(int us) => '${(us / 1000000).toStringAsFixed(3)} s';

  static CupertinoDynamicColor _protocolColor(String protocol) =>
      // Color families: transport, discovery, routing, topology, and diagnostics.
      switch (protocol.toUpperCase()) {
        'ARP' => CupertinoColors.systemOrange,
        'ICMP' => _icmpColor,
        'ICMPV6' => _icmpV6Color,
        'TCP' => _tcpColor,
        'UDP' => _udpColor,
        'DHCPV4' || 'DHCPV6' => _dhcpColor,
        'IGMP' => _igmpColor,
        'LLDP' || 'CDP' => _discoveryColor,
        'MDNS' || 'SSDP' => CupertinoColors.systemPurple,
        final value when value.startsWith('OSPF') =>
          CupertinoColors.systemIndigo,
        'IS-IS' => CupertinoColors.systemIndigo,
        'STP' || 'RSTP' || 'MSTP' => CupertinoColors.systemRed,
        _ => CupertinoColors.systemGrey,
      };

  static const _discoveryColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xff176b3a),
    darkColor: Color(0xff6fd28a),
  );
  static const _tcpColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xff145db5),
    darkColor: Color(0xff78b5ff),
  );
  static const _udpColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xff087e78),
    darkColor: Color(0xff65d9d0),
  );
  static const _icmpColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xff7436a8),
    darkColor: Color(0xffc89bff),
  );
  static const _icmpV6Color = CupertinoDynamicColor.withBrightness(
    color: Color(0xffad3a72),
    darkColor: Color(0xffff9ac5),
  );
  static const _dhcpColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xff936000),
    darkColor: Color(0xffffca70),
  );
  static const _igmpColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xff3d5d16),
    darkColor: Color(0xffb7dc72),
  );
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _CaptureDetails extends StatefulWidget {
  const _CaptureDetails({
    required this.record,
    required this.relativeTimestampUs,
    required this.decoded,
  });

  final CaptureRecord record;
  final int relativeTimestampUs;
  final CaptureDecodedPacket decoded;

  @override
  State<_CaptureDetails> createState() => _CaptureDetailsState();
}

String _relative(int us) => '${(us / 1000000).toStringAsFixed(3)} s';

class _CaptureDetailsState extends State<_CaptureDetails> {
  bool _ascii = false;

  @override
  Widget build(BuildContext context) => _isAndroid(context)
      ? material.Material(child: _detailsContent(context))
      : CupertinoPopupSurface(child: _detailsContent(context));

  bool _isAndroid(BuildContext context) =>
      material.Theme.of(context).platform == TargetPlatform.android &&
      context.findAncestorWidgetOfExactType<CupertinoApp>() == null;

  Widget _detailsContent(BuildContext context) => ColoredBox(
    color: _isAndroid(context)
        ? material.Theme.of(context).colorScheme.surfaceContainerLow
        : CupertinoColors.secondarySystemGroupedBackground.resolveFrom(context),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.84,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Packet details',
                      style: _isAndroid(context)
                          ? material.Theme.of(context).textTheme.titleLarge
                          : CupertinoTheme.of(context)
                                .textTheme
                                .navTitleTextStyle,
                    ),
                  ),
                  if (_isAndroid(context))
                    material.TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'),
                    )
                  else
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const ValueKey('capture-detail-scroll'),
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                children: [
                  _detail(
                    context,
                    'Sequence',
                    '${widget.record.sequence}',
                    mono: true,
                  ),
                  _detail(
                    context,
                    'Timestamp',
                    _relative(widget.relativeTimestampUs),
                    mono: true,
                  ),
                  _detail(
                    context,
                    'Direction',
                    widget.record.direction == 0 ? 'RX' : 'TX',
                  ),
                  _detail(
                    context,
                    'Source MAC',
                    widget.decoded.sourceMac ?? 'Unavailable',
                    mono: true,
                  ),
                  _detail(
                    context,
                    'Destination MAC',
                    widget.decoded.destinationMac ?? 'Unavailable',
                    mono: true,
                  ),
                  if (widget.decoded.ipVersion != null) ...[
                    _detail(
                      context,
                      'Source IP',
                      widget.decoded.sourceAddress ?? 'Unavailable',
                      mono: true,
                    ),
                    _detail(
                      context,
                      'Destination IP',
                      widget.decoded.destinationAddress ?? 'Unavailable',
                      mono: true,
                    ),
                    _detail(
                      context,
                      'IP version',
                      'IPv${widget.decoded.ipVersion}',
                    ),
                    _detail(
                      context,
                      'IP protocol',
                      widget.decoded.ipProtocol == null
                          ? 'Unavailable'
                          : captureIpProtocolLabel(widget.decoded.ipProtocol!),
                    ),
                  ] else if (widget.decoded.protocol == 'ARP') ...[
                    _detail(
                      context,
                      'Sender protocol address',
                      widget.decoded.sourceAddress ?? 'Unavailable',
                      mono: true,
                    ),
                    _detail(
                      context,
                      'Target protocol address',
                      widget.decoded.destinationAddress ?? 'Unavailable',
                      mono: true,
                    ),
                  ],
                  if (widget.decoded.vlanIds.isNotEmpty)
                    _detail(
                      context,
                      'VLANs',
                      widget.decoded.vlanIds.join(' → '),
                      mono: true,
                    ),
                  _detail(
                    context,
                    'Captured / original',
                    '${widget.record.capturedLength} / ${widget.record.originalLength} bytes',
                  ),
                  _detail(
                    context,
                    'Truncated',
                    widget.record.truncated ? 'Yes' : 'No',
                  ),
                  _detail(context, 'Summary', widget.decoded.summary),
                  ...widget.decoded.details.entries.map((entry) {
                    final tlv = RegExp(r'^tlv\.\d+\.(.+)$')
                        .firstMatch(entry.key);
                    return _detail(
                      context,
                      tlv?.group(1) ?? _detailFieldName(entry.key),
                      entry.value,
                      mono: true,
                      indent: tlv != null,
                    );
                  }),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // Stack the byte controls when width or scaled text needs more space.
                      final compact =
                          constraints.maxWidth < 380 ||
                          MediaQuery.textScalerOf(context).scale(14) > 16.8;
                      final title = Text(
                        'Captured bytes',
                        style: CupertinoTheme.of(context).textTheme.textStyle
                            .copyWith(fontWeight: FontWeight.w600),
                      );
                      final control = _isAndroid(context)
                          ? material.SegmentedButton<bool>(
                              segments: const [
                                material.ButtonSegment(
                                  value: false,
                                  label: Text('Hex'),
                                ),
                                material.ButtonSegment(
                                  value: true,
                                  label: Text('ASCII'),
                                ),
                              ],
                              selected: {_ascii},
                              onSelectionChanged: (value) =>
                                  setState(() => _ascii = value.first),
                            )
                          : CupertinoSlidingSegmentedControl<bool>(
                              groupValue: _ascii,
                              children: const {
                                false: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Text('Hex'),
                                ),
                                true: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Text('ASCII'),
                                ),
                              },
                              onValueChanged: (value) {
                                if (value != null)
                                  setState(() => _ascii = value);
                              },
                            );
                      return compact
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                title,
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: control,
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: title),
                                control,
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 6),
                  _BytesView(bytes: widget.record.bytes, ascii: _ascii),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _detail(
    BuildContext context,
    String key,
    String value, {
    bool mono = false,
    bool indent = false,
  }) => Padding(
    padding: EdgeInsets.only(top: 3, bottom: 3, left: indent ? 14 : 0),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: _captureUsesMaterial(context)
            ? material.Theme.of(context).colorScheme.surface
            : CupertinoColors.systemBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: indent ? 110 : 124,
              child: Text(
                key,
                style: TextStyle(
                  color: _capturePrimary(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: _capturePrimary(context),
                  fontSize: 12,
                  fontFamily: mono ? _captureMono(context) : null,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

const _detailFieldNames = <String, String>{
  'id': 'ID',
  'flags': 'Flags',
  'opcode': 'Opcode',
  'rcode': 'Response Code',
  'questions': 'Questions',
  'answers': 'Answers',
  'authorityRecords': 'Authority Records',
  'additionalRecords': 'Additional Records',
  'decode': 'Decode Status',
  'routerId': 'Router ID',
  'areaId': 'Area ID',
  'instanceId': 'Instance ID',
  'chassisId': 'Chassis ID',
  'portId': 'Port ID',
  'ttl': 'TTL',
  'hopLimit': 'Hop Limit',
  'systemName': 'System Name',
  'deviceId': 'Device ID',
  'platform': 'Platform',
  'systemId': 'System ID',
  'rootId': 'Root ID',
  'rootPathCost': 'Root Path Cost',
  'bridgeId': 'Bridge ID',
  'version1Length': 'Version 1 Length',
  'version3Length': 'Version 3 Length',
  'pduType': 'PDU Type',
  'bpduType': 'BPDU Type',
  'icmpType': 'ICMP Type',
  'bootpOperation': 'BOOTP Operation',
  'bootpFlags': 'BOOTP Flags',
  'transactionId': 'Transaction ID',
  'clientHardwareAddress': 'Client Hardware Address',
  'clientAddress': 'Client Address',
  'yourAddress': 'Your Address',
  'serverAddress': 'Server Address',
  'relayAddress': 'Relay Address',
  'serverIdentifier': 'Server Identifier',
  'messageType': 'Message Type',
  'senderMac': 'Sender MAC',
  'targetMac': 'Target MAC',
  'ipv4MoreFragments': 'IPv4 More Fragments',
  'capture': 'Capture Status',
  'dhcp': 'DHCP Status',
  'options': 'Options',
  'seconds': 'Seconds',
  'hopCount': 'Hop Count',
  'linkAddress': 'Link Address',
  'peerAddress': 'Peer Address',
  'statusCode': 'Status Code',
  'statusMessage': 'Status Message',
  'st': 'Search Target (ST)',
  'nt': 'Notification Type (NT)',
  'nts': 'Notification Subtype (NTS)',
  'usn': 'Unique Service Name (USN)',
  'location': 'Location',
  'cachecontrol': 'Cache Control',
  'man': 'MAN',
  'startLine': 'Start Line',
  'maxResponseCode': 'Maximum Response Code',
  'groupAddress': 'Group Address',
  'queryIntervalCode': 'Query Interval Code',
  'sourceCount': 'Source Count',
  'groupCount': 'Group Count',
  'robustness': 'Robustness Variable',
};

String _detailFieldName(String key) =>
    _detailFieldNames[key] ?? _humanizeFieldName(key);

String _humanizeFieldName(String key) {
  final indexed = RegExp(r'^(question|answer|authority|additional)(\d+)$')
      .firstMatch(key);
  if (indexed != null) {
    final section = switch (indexed[1]) {
      'question' => 'Question',
      'answer' => 'Answer',
      'authority' => 'Authority',
      _ => 'Additional',
    };
    return '$section ${indexed[2]}';
  }
  final group = RegExp(r'^group(\d+)$').firstMatch(key);
  if (group != null) return 'Group ${group[1]}';
  final spaced = key
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(
        RegExp(r'([A-Z])([A-Z][a-z])'),
        (m) => '${m[1]} ${m[2]}',
      );
  return spaced
      .split(' ')
      .map((word) {
        const acronyms = {
          'ttl': 'TTL',
          'ip': 'IP',
          'mac': 'MAC',
          'dns': 'DNS',
          'mdns': 'mDNS',
          'icmp': 'ICMP',
          'igmp': 'IGMP',
          'ssdp': 'SSDP',
          'pdu': 'PDU',
          'bpdu': 'BPDU',
          'bootp': 'BOOTP',
          'vlan': 'VLAN',
          'id': 'ID',
          'url': 'URL',
        };
        return acronyms[word.toLowerCase()] ??
            '${word[0].toUpperCase()}${word.substring(1)}';
      })
      .join(' ');
}

class _BytesView extends StatelessWidget {
  const _BytesView({required this.bytes, required this.ascii});

  final List<int> bytes;
  final bool ascii;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Reserve six columns for the offset and spacing. Limit each row to 16 bytes.
      final fontSize = MediaQuery.textScalerOf(context).scale(12);
      final charWidth = fontSize * 0.62;
      final columns = ((constraints.maxWidth - 20) / charWidth).floor();
      final bytesPerLine = ((columns - 6) / (ascii ? 1 : 3)).floor().clamp(
        1,
        16,
      );
      final rowCount = (bytes.length + bytesPerLine - 1) ~/ bytesPerLine;
      return Container(
        key: const ValueKey('capture-byte-view'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: _captureUsesMaterial(context)
              ? material.Theme.of(context).colorScheme.surface
              : CupertinoColors.systemBackground.resolveFrom(context),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(rowCount, (index) {
            final offset = index * bytesPerLine;
            final chunk = bytes.skip(offset).take(bytesPerLine).toList();
            final content = ascii
                ? String.fromCharCodes(
                    chunk.map(
                      (byte) => byte >= 0x20 && byte <= 0x7e ? byte : 0x2e,
                    ),
                  )
                : chunk
                      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
                      .join(' ');
            return Text(
              '${offset.toRadixString(16).padLeft(4, '0')}  $content',
              softWrap: true,
              style: TextStyle(
                fontFamily: _captureMono(context),
                fontSize: 12,
                color: _capturePrimary(context),
              ),
            );
          }),
        ),
      );
    },
  );
}
