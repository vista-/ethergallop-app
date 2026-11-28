import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show SelectableText;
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
    setState(() {
      _operation = true;
    });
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
  Widget build(BuildContext context) {
    return SafeArea(
      top: true,
      bottom: false,
      child: AnimatedBuilder(
        animation: widget.client,
        builder: (context, _) {
          final status = widget.client.captureStatus;
          final active =
              widget.client.status == DeviceStatus.connected &&
              status?.active == true;
          final records = widget.client.captureRecords;
          final displayed = records
              .take(_limit)
              .where((record) {
                if (_filter == null) return true;
                return _filter!.matches(record, _decoded(record));
              })
              .toList(growable: false);
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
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
                          _StatusPill(
                            active: active,
                            connected:
                                widget.client.status == DeviceStatus.connected,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        status == null
                            ? 'Waiting for tester status'
                            : 'Session ${status.sessionId} · ${status.observed} observed · ${status.transmitted} submitted',
                        style: CupertinoTheme.of(context).textTheme.textStyle
                            .copyWith(
                              color: CupertinoColors.secondaryLabel.resolveFrom(
                                context,
                              ),
                              fontSize: 13,
                            ),
                      ),
                      Text(
                        'Device submissions do not confirm phone receipt. Quiet display does not mean idle.',
                        style: CupertinoTheme.of(context).textTheme.textStyle
                            .copyWith(
                              color: CupertinoColors.secondaryLabel.resolveFrom(
                                context,
                              ),
                              fontSize: 12,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          _counter(
                            context,
                            'Queue overflow',
                            status?.overflowDropped ?? 0,
                          ),
                          _counter(
                            context,
                            'Device queued',
                            status?.queued ?? 0,
                          ),
                          _counter(
                            context,
                            'Phone evictions',
                            widget.client.captureEvicted,
                          ),
                          _counter(
                            context,
                            'Reassembly discards',
                            widget.client.captureDiscardedBatches,
                          ),
                          _counter(
                            context,
                            'Malformed batches',
                            widget.client.captureMalformedBatches,
                          ),
                          _counter(
                            context,
                            'Transport discarded',
                            status?.transportDiscarded ?? 0,
                          ),
                          _counter(
                            context,
                            'Queue depth',
                            status == null ? 0 : status.queueDepth,
                          ),
                          _counter(
                            context,
                            'Queue capacity',
                            status == null ? 0 : status.queueCapacity,
                          ),
                          _counter(
                            context,
                            'Batch gaps',
                            widget.client.captureBatchGaps,
                          ),
                          _counter(
                            context,
                            'Record gaps',
                            widget.client.captureRecordGaps,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: CupertinoSearchTextField(
                              controller: _filterController,
                              placeholder: 'Display filter',
                              onChanged: _setFilter,
                            ),
                          ),
                          const SizedBox(width: 8),
                          CupertinoButton.filled(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            onPressed: () => _showPresets(context),
                            child: const Text('Presets'),
                          ),
                        ],
                      ),
                      if (_filterError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _filterError!,
                            style: const TextStyle(
                              color: CupertinoColors.systemRed,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      CNButton(
                        label: active ? 'Stop capture' : 'Start capture',
                        config: const CNButtonConfig(
                          style: CNButtonStyle.filled,
                        ),
                        onPressed:
                            _operation ||
                                widget.client.captureBusy ||
                                widget.client.status !=
                                    DeviceStatus.connected ||
                                !widget.client.captureSupported
                            ? null
                            : active
                            ? () => unawaited(_stopCapture())
                            : () => unawaited(_startCapture()),
                      ),
                      if (!widget.client.captureSupported)
                        const Text(
                          'Capture is unavailable on this tester.',
                          style: TextStyle(
                            color: CupertinoColors.secondaryLabel,
                          ),
                        ),
                      if (widget.client.captureError != null)
                        Text(
                          widget.client.captureError!,
                          style: const TextStyle(
                            color: CupertinoColors.systemRed,
                          ),
                        ),
                      Text(
                        '${records.length + widget.client.captureEvicted} received · ${records.length} retained · ${displayed.length} displayed',
                        style: CupertinoTheme.of(context).textTheme.textStyle
                            .copyWith(
                              color: CupertinoColors.secondaryLabel.resolveFrom(
                                context,
                              ),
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
  }

  Widget _counter(BuildContext context, String label, int value) => Text(
    '$label: $value',
    style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
      color: CupertinoColors.secondaryLabel.resolveFrom(context),
      fontSize: 11,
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
              (e) => CupertinoActionSheetAction(
                onPressed: () {
                  _filterController.text = e.value;
                  _setFilter(e.value);
                  Navigator.pop(context);
                },
                child: Text(e.key),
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
    final decoded = _decoded(record);
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => _CaptureDetails(record: record, decoded: decoded),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active, required this.connected});
  final bool active;
  final bool connected;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: (active ? CupertinoColors.systemGreen : CupertinoColors.systemGrey)
          .resolveFrom(context)
          .withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        active
            ? 'ACTIVE'
            : connected
            ? 'STOPPED'
            : 'DISCONNECTED',
        style: TextStyle(
          color:
              (active
                      ? CupertinoColors.systemGreen
                      : CupertinoColors.secondaryLabel)
                  .resolveFrom(context),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _CaptureRow extends StatelessWidget {
  const _CaptureRow({
    required this.record,
    required this.packet,
    required this.onTap,
  });
  final CaptureRecord record;
  final CaptureDecodedPacket packet;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final rx = record.direction == 0;
    final color = _protocolColor(packet.protocol).resolveFrom(context);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        color: color.withValues(alpha: 0.08),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 38,
              child: Text(
                rx ? 'RX' : 'TX',
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_relative(record.timestampUs)} · ${packet.protocol} · ${record.originalLength} bytes${record.truncated ? ' · truncated' : ''}',
                    style: CupertinoTheme.of(context).textTheme.textStyle
                        .copyWith(
                          fontSize: 13,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                  ),
                  Text(
                    '${packet.source}  →  ${packet.destination}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CupertinoTheme.of(context).textTheme.textStyle
                        .copyWith(
                          fontSize: 12,
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                  ),
                  Text(
                    packet.summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CupertinoTheme.of(context).textTheme.textStyle
                        .copyWith(
                          fontSize: 12,
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static CupertinoDynamicColor _protocolColor(String protocol) =>
      switch (protocol.toUpperCase()) {
        'ARP' => CupertinoColors.systemOrange,
        'ICMP' || 'ICMPV6' => CupertinoColors.systemPurple,
        'TCP' => CupertinoColors.systemBlue,
        'UDP' => CupertinoColors.systemTeal,
        _ => CupertinoColors.systemGrey,
      };
  static String _relative(int us) => us < 1000000
      ? '${us ~/ 1000} ms uptime'
      : '${(us / 1000000).toStringAsFixed(3)} s uptime';
}

class _CaptureDetails extends StatelessWidget {
  const _CaptureDetails({required this.record, required this.decoded});
  final CaptureRecord record;
  final CaptureDecodedPacket decoded;
  @override
  Widget build(BuildContext context) => CupertinoPopupSurface(
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Packet details',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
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
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _detail('Sequence', '${record.sequence}'),
                  _detail(
                    'Timestamp',
                    '${record.timestampUs} µs since device boot',
                  ),
                  _detail('Direction', record.direction == 0 ? 'RX' : 'TX'),
                  _detail('Source', decoded.source),
                  _detail('Destination', decoded.destination),
                  _detail(
                    'Captured / original',
                    '${record.capturedLength} / ${record.originalLength} bytes',
                  ),
                  _detail('Truncated', record.truncated ? 'Yes' : 'No'),
                  _detail('Protocol', decoded.protocol),
                  _detail('Summary', decoded.summary),
                  ...decoded.details.entries.map(
                    (e) => _detail(e.key, e.value),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Captured bytes (hex)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  SelectableText(
                    _hex(record.bytes),
                    style: const TextStyle(fontFamily: 'SF Mono', fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _detail(String key, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            key,
            style: const TextStyle(color: CupertinoColors.secondaryLabel),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
  String _hex(Uint8List bytes) => [
    for (var i = 0; i < bytes.length; i += 16)
      '${i.toRadixString(16).padLeft(4, '0')}  ${bytes.skip(i).take(16).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}',
  ].join('\n');
}
