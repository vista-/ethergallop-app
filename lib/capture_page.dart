import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'capture.dart';
import 'capture_filter.dart';
import 'ethergallop_ble_client.dart';

class CapturePage extends StatefulWidget {
  const CapturePage({super.key, required this.client});

  final EtherGallopClient client;

  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> with WidgetsBindingObserver {
  static const _limit = 2000;
  static final Expando<CaptureDecodedPacket> _decodedCache = Expando();
  final _filterController = TextEditingController();
  CaptureFilter? _filter;
  String? _filterError;
  bool _operation = false;
  bool _backgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.client.refreshCaptureStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _filterController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if (background && !_backgrounded) {
      _backgrounded = true;
      if (!_operation && widget.client.captureStatus?.active == true) {
        unawaited(_stopCapture());
      }
    } else if (state == AppLifecycleState.resumed) {
      _backgrounded = false;
    }
  }

  Future<void> _startCapture() async {
    if (_operation || _backgrounded) return;
    setState(() => _operation = true);
    try {
      try {
        await widget.client.startCapture();
      } finally {
        if (_backgrounded) await widget.client.stopCapture();
      }
      await widget.client.refreshCaptureStatus();
    } finally {
      if (mounted) setState(() => _operation = false);
    }
  }

  Future<void> _stopCapture() async {
    if (_operation) return;
    setState(() => _operation = true);
    try {
      await widget.client.stopCapture();
      await widget.client.refreshCaptureStatus();
    } finally {
      if (mounted) setState(() => _operation = false);
    }
  }

  void _setFilter(String value) {
    try {
      _filter = CaptureFilter.parse(value);
      setState(() => _filterError = null);
    } on FormatException catch (error) {
      setState(() => _filterError = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: true,
    bottom: false,
    child: AnimatedBuilder(
      animation: widget.client,
      builder: (context, _) {
        final connected = widget.client.status == DeviceStatus.connected;
        final status = widget.client.captureStatus;
        final active = connected && status?.active == true;
        final records = widget.client.captureRecords;
        final displayed = records
            .take(_limit)
            .where(
              (record) =>
                  _filter == null || _filter!.matches(record, _decoded(record)),
            )
            .toList(growable: false);

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Packet capture',
                            style: CupertinoTheme.of(context)
                                .textTheme
                                .navTitleTextStyle,
                          ),
                        ),
                        _StatusPill(active: active, connected: connected),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: CupertinoSearchTextField(
                            controller: _filterController,
                            placeholder: 'Display filter',
                            onChanged: _setFilter,
                          ),
                        ),
                        const SizedBox(width: 6),
                        CupertinoButton.filled(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          onPressed: () => _showPresets(context),
                          child: const Text('Presets'),
                        ),
                      ],
                    ),
                    if (_filterError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          _filterError!,
                          style: const TextStyle(
                            color: CupertinoColors.systemRed,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${records.length + widget.client.captureEvicted} received · ${records.length} retained · ${displayed.length} shown',
                            style: TextStyle(
                              fontFamily: 'SF Mono',
                              fontSize: 12,
                              color: CupertinoColors.secondaryLabel.resolveFrom(
                                context,
                              ),
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: CNButton(
                            label: active ? 'Stop capture' : 'Start capture',
                            config: const CNButtonConfig(
                              style: CNButtonStyle.filled,
                            ),
                            onPressed:
                                _operation ||
                                    widget.client.captureBusy ||
                                    !connected ||
                                    !widget.client.captureSupported
                                ? null
                                : active
                                ? () => unawaited(_stopCapture())
                                : () => unawaited(_startCapture()),
                          ),
                        ),
                      ],
                    ),
                    if (connected && !widget.client.captureSupported)
                      Text(
                        'Capture is unavailable on this tester.',
                        style: TextStyle(
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                          fontSize: 12,
                        ),
                      ),
                    if (widget.client.captureError != null)
                      Text(
                        widget.client.captureError!,
                        style: const TextStyle(
                          color: CupertinoColors.systemRed,
                          fontSize: 12,
                        ),
                      ),
                  ],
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
                      style: TextStyle(
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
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
                      packet: _decoded(displayed[index]),
                      onTap: () => _showDetails(context, displayed[index]),
                    ),
                  ),
                  childCount: displayed.length,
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
    };
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Display filter presets'),
        message: const Text(
          'Filters received packets only. Supports arp, icmp, icmpv6, tcp, udp, ip, ipv6; ip.addr/src/dst and ipv6.addr/src/dst address or CIDR; tcp.port, udp.port, icmpv6.type; &&, ||, !, parentheses.',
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
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) =>
          _CaptureDetails(record: record, decoded: _decoded(record)),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active, required this.connected});

  final bool active;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final color =
        (active ? CupertinoColors.systemGreen : CupertinoColors.systemGrey)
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
            color: active
                ? CupertinoColors.systemGreen.resolveFrom(context)
                : CupertinoColors.secondaryLabel.resolveFrom(context),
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
    required this.packet,
    required this.onTap,
  });

  final CaptureRecord record;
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
    final protocolLine = packet.ipVersion == null || packet.ipProtocol == null
        ? 'IP protocol  —'
        : '${packet.ipVersion == 4 ? 'IPv4' : 'IPv6'} · ${packet.protocol} (${packet.ipProtocol})';
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 82),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        color: protocolColor.withValues(alpha: 0.08),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_relative(record.timestampUs)} · ${record.originalLength} B',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'SF Mono',
                      fontSize: 12,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                _TagPill(label: packet.protocol, color: protocolColor),
                const SizedBox(width: 4),
                if (record.truncated) ...[
                  _TagPill(
                    label: 'TRUNC',
                    color: CupertinoColors.systemOrange.resolveFrom(context),
                  ),
                  const SizedBox(width: 4),
                ],
                _TagPill(
                  label: record.direction == 0 ? 'RX' : 'TX',
                  color: directionColor,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              protocolLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'SF Mono',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(context),
              ),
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
                  ),
                ),
                const SizedBox(width: 10),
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
      ),
    );
  }

  Widget _endpointColumn(
    BuildContext context,
    String label,
    String? mac,
    String? address,
    int? version,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      Text(
        'MAC ${mac ?? '—'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'SF Mono',
          fontSize: 12,
          color: CupertinoColors.label.resolveFrom(context),
        ),
      ),
      Text(
        'IP ${_packetIp(address, version)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'SF Mono',
          fontSize: 12,
          color: CupertinoColors.label.resolveFrom(context),
        ),
      ),
    ],
  );

  String _packetIp(String? address, int? version) =>
      address ?? (version == null ? '—' : 'Unavailable');

  String _relative(int us) => us < 1000000
      ? '${us ~/ 1000} ms uptime'
      : '${(us / 1000000).toStringAsFixed(3)} s uptime';

  static CupertinoDynamicColor _protocolColor(String protocol) =>
      switch (protocol.toUpperCase()) {
        'ARP' => CupertinoColors.systemOrange,
        'ICMP' || 'ICMPV6' => CupertinoColors.systemPurple,
        'TCP' => CupertinoColors.systemBlue,
        'UDP' => CupertinoColors.systemTeal,
        _ => CupertinoColors.systemGrey,
      };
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
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _CaptureDetails extends StatefulWidget {
  const _CaptureDetails({required this.record, required this.decoded});

  final CaptureRecord record;
  final CaptureDecodedPacket decoded;

  @override
  State<_CaptureDetails> createState() => _CaptureDetailsState();
}

class _CaptureDetailsState extends State<_CaptureDetails> {
  bool _ascii = false;

  @override
  Widget build(BuildContext context) => CupertinoPopupSurface(
    child: ColoredBox(
      color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
        context,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.84,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Packet details',
                        style: CupertinoTheme.of(context)
                            .textTheme
                            .navTitleTextStyle,
                      ),
                    ),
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
                      '${widget.record.timestampUs} µs since device boot',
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
                    _detail(
                      context,
                      'Source IP',
                      widget.decoded.sourceAddress ??
                          (widget.decoded.ipVersion == null
                              ? '—'
                              : 'Unavailable'),
                      mono: true,
                    ),
                    _detail(
                      context,
                      'Destination IP',
                      widget.decoded.destinationAddress ??
                          (widget.decoded.ipVersion == null
                              ? '—'
                              : 'Unavailable'),
                      mono: true,
                    ),
                    _detail(
                      context,
                      'IP version',
                      widget.decoded.ipVersion == null
                          ? '—'
                          : 'IPv${widget.decoded.ipVersion}',
                    ),
                    _detail(
                      context,
                      'IP protocol',
                      widget.decoded.ipProtocol == null
                          ? '—'
                          : '${widget.decoded.protocol} (${widget.decoded.ipProtocol})',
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
                    ...widget.decoded.details.entries.map(
                      (entry) =>
                          _detail(context, entry.key, entry.value, mono: true),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compact =
                            constraints.maxWidth < 380 ||
                            MediaQuery.textScalerOf(context).scale(14) > 16.8;
                        final title = Text(
                          'Captured bytes',
                          style: CupertinoTheme.of(context).textTheme.textStyle
                              .copyWith(fontWeight: FontWeight.w600),
                        );
                        final control = CupertinoSlidingSegmentedControl<bool>(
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
                            if (value != null) setState(() => _ascii = value);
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
    ),
  );

  Widget _detail(
    BuildContext context,
    String key,
    String value, {
    bool mono = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoColors.systemBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 124,
              child: Text(
                key,
                style: TextStyle(
                  color: CupertinoColors.label.resolveFrom(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: CupertinoColors.label.resolveFrom(context),
                  fontSize: 12,
                  fontFamily: mono ? 'SF Mono' : null,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BytesView extends StatelessWidget {
  const _BytesView({required this.bytes, required this.ascii});

  final List<int> bytes;
  final bool ascii;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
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
          color: CupertinoColors.systemBackground.resolveFrom(context),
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
                fontFamily: 'SF Mono',
                fontSize: 12,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            );
          }),
        ),
      );
    },
  );
}
