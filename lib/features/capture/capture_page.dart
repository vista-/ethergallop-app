import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'package:ethergallop/app/status_colors.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/capture/capture_display_controller.dart';
import 'package:ethergallop/features/capture/capture_session_controller.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';

part 'packet_details.dart';
part 'packet_row.dart';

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
      _display.pause(
        widget.client.captureRecords,
        epoch: widget.client.captureEpoch,
      );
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
        final displayed = _display.displayedRecords(
          records,
          _decoded,
          epoch: widget.client.captureEpoch,
        );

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
              ? androidSuccessColor(context)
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
