part of 'capture_page.dart';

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
