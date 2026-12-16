import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'package:ethergallop/features/route/route_probe_controller.dart';
import 'package:ethergallop/features/route/route_probe_logic.dart';

enum _Destination { gateway, cloudflare, google, custom }

/// Displays route probe controls and results from a shared controller.
class RouteProbePage extends StatefulWidget {
  /// Creates a route probe page backed by [controller].
  const RouteProbePage({super.key, required this.controller});

  /// Controller that owns probe commands and report state.
  final RouteProbeController controller;

  @override
  State<RouteProbePage> createState() => _RouteProbePageState();
}

class _RouteProbePageState extends State<RouteProbePage> {
  final _customHostController = TextEditingController();

  _Destination _destination = _Destination.gateway;

  RouteProbeController get _controller => widget.controller;

  bool get _useMaterial => Theme.of(context).platform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant RouteProbePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _customHostController.dispose();
    super.dispose();
  }

  String? get _selectedHost {
    switch (_destination) {
      case _Destination.gateway:
        final report = _controller.client.report;
        final dhcp = report?.ipv4Dhcp;
        final gateway = dhcp?.gateway;
        return gateway != null && gateway.isNotEmpty ? gateway : null;
      case _Destination.cloudflare:
        return '1.1.1.1';
      case _Destination.google:
        return 'google.com';
      case _Destination.custom:
        final host = _customHostController.text.trim();
        return host.isEmpty ? null : host;
    }
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final selectedHost = _selectedHost;
    final canStart =
        _controller.connected &&
        !_controller.pingRunning &&
        !_controller.mtrRunning &&
        !_controller.otherProbeActive;

    return SafeArea(
      top: true,
      // The native tab bar sits below this page, so don't add the
      // home-indicator inset a second time.
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          _ProbePanel(
            title: 'MTR',
            symbol: 'point.3.connected.trianglepath.dotted',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _destinationPicker(),
                if (_controller.error != null)
                  _HintText(text: _controller.error!, isError: true),
                if (_controller.client.errorMessage != null) ...[
                  const SizedBox(height: 8),
                  _HintText(
                    text: _controller.client.errorMessage!,
                    isError: true,
                  ),
                ],
                if (_destination == _Destination.custom) ...[
                  const SizedBox(height: 12),
                  _useMaterial
                      ? TextField(
                          controller: _customHostController,
                          enabled:
                              !_controller.pingRunning &&
                              !_controller.mtrRunning,
                          decoration: const InputDecoration(
                            labelText: 'IP address or DNS hostname',
                            border: OutlineInputBorder(),
                            counterText: '',
                          ),
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          maxLength: 253,
                          onChanged: (_) => setState(() {}),
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                        )
                      : CupertinoTextField(
                          controller: _customHostController,
                          enabled:
                              !_controller.pingRunning &&
                              !_controller.mtrRunning,
                          placeholder: 'IP address or DNS hostname',
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          maxLength: 253,
                          onChanged: (_) => setState(() {}),
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                        ),
                ],
                if (_destination == _Destination.gateway &&
                    selectedHost == null) ...[
                  const SizedBox(height: 8),
                  const _HintText(
                    text: 'Gateway unavailable; connect to a tester with an IPv4 lease.',
                  ),
                ],
                const SizedBox(height: 12),
                _RouteActionButton(
                  label: _controller.mtrRunning
                      ? (_controller.stopping ? 'Stopping…' : 'Stop MTR')
                      : 'Start MTR',
                  onPressed: _controller.mtrRunning
                      ? (_controller.canStopMtr
                            ? () => unawaited(_controller.stopMtr())
                            : null)
                      : canStart && selectedHost != null
                      ? () => unawaited(_controller.startMtr(selectedHost))
                      : null,
                ),
                if (_controller.mtrRunning ||
                    _controller.mtrStats.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (_controller.mtrStats.isEmpty)
                    const _HintText(text: 'Waiting for the first MTR round…')
                  else
                    _mtrTable(),
                ],
                if (!_controller.connected) ...[
                  const SizedBox(height: 8),
                  const _HintText(
                    text: 'Connect to a tester to run route probes.',
                  ),
                ] else if (_controller.otherProbeActive) ...[
                  const SizedBox(height: 8),
                  const _HintText(
                    text: 'A route probe is already active on the tester.',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProbePanel(
            title: 'Ping',
            symbol: 'arrow.down.left.arrow.up.right.circle',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  selectedHost == null
                      ? 'Select an available destination above.'
                      : 'Continuous ping to $selectedHost',
                  style: _useMaterial
                      ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        )
                      : CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                _RouteActionButton(
                  label: _controller.pingRunning
                      ? _controller.stopPingAfterResult
                            ? 'Stopping after current ping'
                            : 'Stop ping'
                      : 'Start continuous ping',
                  onPressed: _controller.pingRunning
                      ? _controller.stopPing
                      : canStart && selectedHost != null
                      ? () => unawaited(_controller.startPing(selectedHost))
                      : null,
                ),
                if (_controller.pingStats.sent > 0) ...[
                  const SizedBox(height: 14),
                  _pingSummary(),
                  const SizedBox(height: 8),
                  for (final result in _controller.pingHistory)
                    _pingRow(result),
                ] else if (_controller.pingRunning) ...[
                  const SizedBox(height: 12),
                  const _HintText(text: 'Waiting for the first ping result…'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _destinationPicker() {
    final enabled = !_controller.pingRunning && !_controller.mtrRunning;
    if (_useMaterial) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final largeText = MediaQuery.textScalerOf(context).scale(14) >= 17;
          if (constraints.maxWidth < 540 || largeText) {
            return DropdownButtonFormField<_Destination>(
              initialValue: _destination,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Destination',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: _Destination.gateway,
                  child: Text('Gateway'),
                ),
                DropdownMenuItem(
                  value: _Destination.cloudflare,
                  child: Text('1.1.1.1'),
                ),
                DropdownMenuItem(
                  value: _Destination.google,
                  child: Text('google.com'),
                ),
                DropdownMenuItem(
                  value: _Destination.custom,
                  child: Text('Custom'),
                ),
              ],
              onChanged: enabled
                  ? (selected) {
                      if (selected != null) {
                        setState(() => _destination = selected);
                      }
                    }
                  : null,
            );
          }
          return SegmentedButton<_Destination>(
            segments: const [
              ButtonSegment(
                value: _Destination.gateway,
                label: Text('Gateway'),
              ),
              ButtonSegment(
                value: _Destination.cloudflare,
                label: Text('1.1.1.1'),
              ),
              ButtonSegment(
                value: _Destination.google,
                label: Text('google.com'),
              ),
              ButtonSegment(value: _Destination.custom, label: Text('Custom')),
            ],
            selected: {_destination},
            showSelectedIcon: false,
            onSelectionChanged: enabled
                ? (selected) => setState(() => _destination = selected.first)
                : null,
          );
        },
      );
    }
    return CNSegmentedControl(
      labels: const ['Gateway', '1.1.1.1', 'google.com', 'Custom'],
      selectedIndex: _destination.index,
      height: 52,
      color: CupertinoColors.systemBlue,
      enabled: enabled,
      onValueChanged: (index) =>
          setState(() => _destination = _Destination.values[index]),
    );
  }

  Widget _pingSummary() {
    return Text(
      '${_controller.pingStats.received}/${_controller.pingStats.sent} received · '
      '${_controller.pingStats.lossPercent.toStringAsFixed(1)}% loss · '
      'min/avg/max = '
      '${_formatMs(_controller.pingStats.minimum)}/${_formatMs(_controller.pingStats.average)}/${_formatMs(_controller.pingStats.maximum)} ms',
      key: const ValueKey('continuous-ping-summary'),
      style: _resultTextStyle(
        context,
        fontSize: 9,
        color: _useMaterial
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
    );
  }

  Widget _pingRow(RoutePingResult result) {
    final resultText = result.rttMs == null
        ? result.status
        : '${_formatMs(result.rttMs)} ms';
    final responder = result.responder.isEmpty
        ? _controller.pingHost ?? ''
        : result.responder;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(
            '[${result.time.toIso8601String().substring(11, 19)}] ',
            style: _resultTextStyle(context, fontSize: 13),
          ),
          Expanded(
            child: Text(
              '$responder: $resultText',
              softWrap: true,
              style: _resultTextStyle(
                context,
                fontSize: 13,
                color: _useMaterial
                    ? Theme.of(context).colorScheme.onSurface
                    : CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mtrTable() {
    final style = _resultTextStyle(context, fontSize: 12);
    final headers = [
      '',
      'Host',
      'Loss%',
      'Snt',
      'Last',
      'Avg',
      'Best',
      'Wrst',
      'StDev',
    ];
    final columnWidths = <int, TableColumnWidth>{
      0: const FixedColumnWidth(38),
      1: const FixedColumnWidth(130),
      2: const FixedColumnWidth(38),
      3: const FixedColumnWidth(38),
      4: const FixedColumnWidth(58),
      5: const FixedColumnWidth(58),
      6: const FixedColumnWidth(58),
      7: const FixedColumnWidth(58),
      8: const FixedColumnWidth(58),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: columnWidths,
        children: [
          TableRow(
            children: [
              for (final header in headers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    header,
                    style: style.copyWith(fontWeight: FontWeight.w600),
                    textAlign: header == 'Host'
                        ? TextAlign.left
                        : TextAlign.right,
                  ),
                ),
            ],
          ),
          for (final entry
              in _controller.mtrStats.entries.toList()
                ..sort((a, b) => a.key.compareTo(b.key)))
            TableRow(
              children: [
                _tableCell('${entry.key}.', style),
                _tableCell(
                  entry.value.responder.isEmpty ? '*' : entry.value.responder,
                  style,
                  alignLeft: true,
                ),
                _tableCell(
                  '${entry.value.lossPercent.toStringAsFixed(0)}%',
                  style,
                ),
                _tableCell('${entry.value.sent}', style),
                _tableCell(_formatMs(entry.value.last), style),
                _tableCell(_formatMs(entry.value.average), style),
                _tableCell(_formatMs(entry.value.minimum), style),
                _tableCell(_formatMs(entry.value.maximum), style),
                _tableCell(_formatMs(entry.value.standardDeviation), style),
              ],
            ),
        ],
      ),
    );
  }

  TextStyle _resultTextStyle(
    BuildContext context, {
    required double fontSize,
    Color? color,
  }) {
    if (_useMaterial) {
      return (Theme.of(context).textTheme.bodySmall ?? const TextStyle())
          .copyWith(
            fontFamily: 'monospace',
            fontSize: fontSize < 12 ? 12 : fontSize,
            color: color ?? Theme.of(context).colorScheme.onSurface,
          );
    }
    return CupertinoTheme.of(context).textTheme.textStyle
        .copyWith(fontSize: fontSize, fontFamily: 'SF Mono', color: color);
  }

  Widget _tableCell(String value, TextStyle style, {bool alignLeft = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Text(
          value,
          overflow: TextOverflow.ellipsis,
          textAlign: alignLeft ? TextAlign.left : TextAlign.right,
          style: style,
        ),
      );
}

class _RouteActionButton extends StatelessWidget {
  const _RouteActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.android) {
      return SizedBox(
        height: 48,
        child: FilledButton(onPressed: onPressed, child: Text(label)),
      );
    }
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: ExcludeSemantics(
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(48),
          onPressed: onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: ShapeDecoration(
              color: enabled
                  ? CupertinoColors.systemBlue.resolveFrom(context)
                  : CupertinoColors.tertiarySystemFill.resolveFrom(context),
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: CupertinoColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProbePanel extends StatelessWidget {
  const _ProbePanel({
    required this.title,
    required this.symbol,
    required this.child,
  });

  final String title;
  final String symbol;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.android) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(_symbolIcon(symbol), size: 18),
                  const SizedBox(width: 8),
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
          context,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CNIcon(
                  symbol: CNSymbol(symbol),
                  size: 18,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _HintText extends StatelessWidget {
  const _HintText({required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.android) {
      return Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
    }
    return Text(
      text,
      style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
        fontSize: 13,
        color: isError
            ? CupertinoColors.systemRed.resolveFrom(context)
            : CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
    );
  }
}

// Map page symbols to familiar Android Material icons.
IconData _symbolIcon(String symbol) =>
    symbol.startsWith('point.') ? Icons.alt_route : Icons.swap_calls;

String _formatMs(double? value) =>
    value == null ? '*' : value.toStringAsFixed(1);
