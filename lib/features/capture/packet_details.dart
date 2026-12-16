part of 'capture_page.dart';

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
  Widget build(BuildContext context) => _captureUsesMaterial(context)
      ? material.Material(child: _detailsContent(context))
      : CupertinoPopupSurface(child: _detailsContent(context));

  Widget _detailsContent(BuildContext context) => ColoredBox(
    color: _captureUsesMaterial(context)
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
                      style: _captureUsesMaterial(context)
                          ? material.Theme.of(context).textTheme.titleLarge
                          : CupertinoTheme.of(context)
                                .textTheme
                                .navTitleTextStyle,
                    ),
                  ),
                  if (_captureUsesMaterial(context))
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
                      final control = _captureUsesMaterial(context)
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
                                if (value != null) {
                                  setState(() => _ascii = value);
                                }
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
