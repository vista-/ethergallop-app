import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'ethergallop_ble_client.dart';
import 'ethergallop_report.dart';
import 'capture.dart';
import 'route_probe_page.dart';
import 'route_probe_controller.dart';
import 'capture_page.dart';
import 'capture_session_controller.dart';
import 'share_report.dart';
import 'share_export.dart';
import 'ipv6_format.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.client});

  final EtherGallopClient? client;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const _tabTransitionDuration = Duration(milliseconds: 260);
  late final EtherGallopClient _client;
  late final RouteProbeController _routeController;
  late final CaptureSessionController _captureController;
  late final PageController _pageController;
  int _tabIndex = 0;

  void _selectTab(int index) {
    if (index == _tabIndex || index < 0 || index > 2) return;
    _pageController.animateToPage(
      index,
      duration: _tabTransitionDuration,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void initState() {
    super.initState();
    _client = widget.client ?? EtherGallopBleClient();
    _routeController = RouteProbeController(_client);
    _captureController = CaptureSessionController(_client);
    _pageController = PageController();
    unawaited(_client.initialize());
  }

  @override
  void dispose() {
    _pageController.dispose();
    _routeController.dispose();
    _captureController.dispose();
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'EtherGallop',
      navigatorObservers: [CNTabBarRouteObserver()],
      theme: const CupertinoThemeData(primaryColor: CupertinoColors.activeBlue),
      // cupertino_native_better reads CupertinoTheme.of(context).brightness
      // directly and treats null as light, unlike Flutter's own widgets, which
      // fall back to the system brightness. Set it explicitly so the native
      // tab bar, segmented control and buttons follow dark mode.
      builder: (context, child) => CupertinoTheme(
        data: CupertinoTheme.of(context)
            .copyWith(brightness: MediaQuery.platformBrightnessOf(context)),
        child: child!,
      ),
      // CupertinoTabScaffold requires a CupertinoTabBar, so CNTabBar is
      // hosted manually while PageView provides native interactive swipes.
      home: Builder(
        builder: (appContext) => CupertinoPageScaffold(
          backgroundColor: CupertinoColors.systemBackground.resolveFrom(
            appContext,
          ),

          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) {
                    if (index != _tabIndex) setState(() => _tabIndex = index);
                  },
                  children: [
                    _KeepAlivePage(child: DashboardPage(client: _client)),
                    _KeepAlivePage(
                      child: RouteProbePage(controller: _routeController),
                    ),
                    _KeepAlivePage(
                      child: CapturePage(
                        client: _client,
                        sessionController: _captureController,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 21,
                right: 21,
                bottom: 0,
                child: CNTabBar(
                  // Keep 14pt of top headroom for the native tab bar.
                  // height: 82,
                  iconSize: 18,
                  labelFontSize: 10,
                  split: true,
                  rightCount: 1,
                  items: [
                    CNTabBarItem(
                      label: 'Status',
                      icon: CNSymbol('gauge.with.dots.needle.67percent'),
                    ),
                    CNTabBarItem(
                      label: 'Route',
                      icon: CNSymbol('point.3.connected.trianglepath.dotted'),
                    ),
                    CNTabBarItem(
                      label: 'Capture',
                      icon: CNSymbol('list.bullet.rectangle'),
                    ),
                    CNTabBarItem(
                      icon: CNSymbol('square.and.arrow.up'),
                      semanticLabel: 'Share report',
                      onPressed: () => _showShareOptions(appContext),
                    ),
                  ],
                  currentIndex: _tabIndex,
                  onTap: _selectTab,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showShareOptions(BuildContext context) async {
    final activeTab = _tabIndex;
    final tabLabel = ['Status', 'Route', 'Capture'][activeTab];
    final nameController = TextEditingController();
    final action = await CNBottomSheet.showModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Share report'),
        message: Column(
          children: [
            const Text('Optional report name'),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: nameController,
              placeholder: 'Leave blank to use $tabLabel',
              textCapitalization: TextCapitalization.words,
              clearButtonMode: OverlayVisibilityMode.editing,
            ),
          ],
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'markdown'),
            child: const Text('Copy as Markdown'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'pdf'),
            child: const Text('Share as PDF'),
          ),
          if (activeTab == 2)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, 'pcap'),
              child: const Text('Share as PCAP'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    final requestedName = nameController.text.trim();
    nameController.dispose();
    if (!context.mounted || action == null) return;
    final title = _reportTitle(tabLabel, requestedName);
    try {
      if (action == 'pcap') {
        await sharePcap(
          title: title,
          records: _client.captureRecords,
          sharePositionOrigin: _shareOrigin(context),
        );
      } else {
        final routeText = _routeController.cliReport;
        final markdown = switch (activeTab) {
          0 => statusMarkdown(
            title: title,
            report: _client.report,
            status: _client.status,
            deviceName: _client.deviceName,
          ),
          1 =>
            '# $title\n\n${routeText.isEmpty ? 'No route probe results.' : '```text\n$routeText\n```'}',
          _ => captureMarkdown(title: title, records: _client.captureRecords),
        };
        if (action == 'markdown') {
          await Clipboard.setData(ClipboardData(text: markdown));
          if (context.mounted) {
            showCupertinoDialog<void>(
              context: context,
              builder: (context) => CupertinoAlertDialog(
                content: const Text('Markdown copied to clipboard.'),
                actions: [
                  CupertinoDialogAction(
                    child: const Text('OK'),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            );
          }
        } else {
          await sharePdf(
            title: title,
            body: markdown,
            sharePositionOrigin: _shareOrigin(context),
          );
        }
      }
    } catch (error) {
      if (context.mounted) {
        showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Could not share report'),
            content: Text('$error'),
            actions: [
              CupertinoDialogAction(
                child: const Text('OK'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      }
    }
  }

  Rect _shareOrigin(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Rect.fromLTWH(size.width - 82, size.height - 98, 56, 56);
  }

  String _reportTitle(String tab, String requestedName) {
    final report = _client.report;
    final lldp = report?.section('lldp');
    final remote = lldp?['systemName'];
    final port = lldp?['portDescription'] ?? lldp?['portId'];
    final base = requestedName.isEmpty ? tab : requestedName;
    final suffix =
        remote is String &&
            remote.isNotEmpty &&
            port is String &&
            port.isNotEmpty
        ? '-$remote:$port'
        : '';
    final date = DateTime.now();
    final daytime =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}-${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}';
    return '$base$suffix-$daytime';
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin<_KeepAlivePage> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.client});

  final EtherGallopClient client;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _connectivityExpanded = false;
  bool _diagnosticsExpanded = false;
  bool _lldpExpanded = false;
  bool _hasSeenReport = false;
  bool _connectivityReportPending = false;
  bool _initialReportProgressStarted = false;
  bool? _previousLinkUp;
  Timer? _connectivityReportTimer;

  void _updateConnectivityProgress(EtherGallopReport? report) {
    final connected = widget.client.status == DeviceStatus.connected;
    if (!connected || report?.linkUp == false) {
      _connectivityReportPending = false;
      _initialReportProgressStarted = false;
      _connectivityReportTimer?.cancel();
      _previousLinkUp = report?.linkUp;
      if (report != null) _hasSeenReport = true;
      return;
    }
    if (report == null) {
      if (!_initialReportProgressStarted) {
        _initialReportProgressStarted = true;
        _connectivityReportPending = true;
        _connectivityReportTimer?.cancel();
        _connectivityReportTimer = Timer(const Duration(seconds: 8), () {
          if (!mounted) return;
          setState(() => _connectivityReportPending = false);
        });
      }
      return;
    }
    if (_initialReportProgressStarted) {
      _initialReportProgressStarted = false;
      _connectivityReportPending = false;
      _connectivityReportTimer?.cancel();
    }
    final dhcp = report.section('dhcp');
    if (dhcp?['valid'] == true) {
      _connectivityReportPending = false;
      _connectivityReportTimer?.cancel();
    } else if (_hasSeenReport &&
        _previousLinkUp == false &&
        report.linkUp == true) {
      _connectivityReportPending = true;
      _connectivityReportTimer?.cancel();
      _connectivityReportTimer = Timer(const Duration(seconds: 8), () {
        if (!mounted) return;
        setState(() => _connectivityReportPending = false);
      });
    }
    _hasSeenReport = true;
    _previousLinkUp = report.linkUp;
  }

  @override
  void dispose() {
    _connectivityReportTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: true,
      bottom: false,

      child: AnimatedBuilder(
        animation: widget.client,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final report = widget.client.report;
            _updateConnectivityProgress(report);
            final connection = _ConnectionPanel(client: widget.client);
            final ethernet = _EthernetPanel(
              client: widget.client,
              report: report,
              connectivityReportPending: _connectivityReportPending,
              expanded: _connectivityExpanded,
              onToggle: () => setState(
                () => _connectivityExpanded = !_connectivityExpanded,
              ),
            );
            final diagnostics = _DiagnosticsPanel(
              client: widget.client,
              report: report,
              expanded: _diagnosticsExpanded,
              onToggle: () =>
                  setState(() => _diagnosticsExpanded = !_diagnosticsExpanded),
            );
            final lldp = _LldpPanel(
              report: report,
              expanded: _lldpExpanded,
              onToggle: () => setState(() => _lldpExpanded = !_lldpExpanded),
            );

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 100),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.client.errorMessage != null) ...[
                          const SizedBox(height: 16),
                          _ErrorBanner(message: widget.client.errorMessage!),
                          const SizedBox(height: 16),
                        ],
                        if (constraints.maxWidth >= 760)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    ethernet,
                                    const SizedBox(height: 16),
                                    lldp,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(child: diagnostics),
                            ],
                          )
                        else ...[
                          ethernet,
                          const SizedBox(height: 16),
                          diagnostics,
                          const SizedBox(height: 16),
                          lldp,
                        ],
                        const SizedBox(height: 16),
                        connection,
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConnectionPanel extends StatelessWidget {
  const _ConnectionPanel({required this.client});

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

    return _Panel(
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
            child: _DashboardButtonClip(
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

class _EthernetPanel extends StatelessWidget {
  const _EthernetPanel({
    required this.client,
    required this.report,
    required this.connectivityReportPending,
    required this.expanded,
    required this.onToggle,
  });

  final EtherGallopClient client;
  final EtherGallopReport? report;
  final bool connectivityReportPending;
  final bool expanded;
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

    return _Panel(
      title: 'Connectivity',
      symbol: 'network',
      expanded: expanded,
      onToggle: onToggle,
      summary: Column(
        children: [
          _DataRow(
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
          _DataRow(
            label: 'DHCP status',
            value: leaseValid
                ? 'Configured'
                : report == null
                ? 'Waiting for tester'
                : 'Not configured',
          ),
          _DataRow(
            label: 'DHCP IP',
            value: leaseValid ? _text(dhcp?['ip']) : '—',
          ),
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: _DashboardButtonClip(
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
            child: _DashboardButtonClip(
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
          _DataRow(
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
          _DataRow(
            label: 'IPv4',
            value: report == null
                ? '—'
                : report!.ipv4Configured
                ? 'Configured'
                : 'Not configured',
          ),
          if (leaseValid) ...[
            _DataRow(label: 'Address', value: _text(dhcp?['ip'])),
            _DataRow(label: 'Gateway', value: _text(dhcp?['gateway'])),
            _DataRow(label: 'Netmask', value: _text(dhcp?['netmask'])),
            _DataRow(label: 'DNS', value: _text(dhcp?['dnsMain'])),
            if (_text(dhcp?['dnsBackup']) != '—')
              _DataRow(label: 'Backup DNS', value: _text(dhcp?['dnsBackup'])),
            _DataRow(
              label: 'Lease time',
              value: _duration(dhcp?['leaseTimeS']),
            ),
            _DataRow(label: 'Renew in', value: _duration(dhcp?['renewTimeS'])),
            _DataRow(
              label: 'Rebind in',
              value: _duration(dhcp?['rebindTimeS']),
            ),
            if (dhcp?['capportOptionPresent'] == true)
              _DataRow(
                label: 'Captive portal option',
                value: dhcp?['capportOptionCaptive'] == true
                    ? 'Captive'
                    : 'Not captive',
              ),
            _RawDhcpOptions(options: dhcp?['rawOptions']),
          ] else
            _EmptyDetail(
              text: report == null
                  ? 'Connect to a tester to see link and lease details.'
                  : 'No DHCPv4 lease available.',
            ),
        ],
      ),
    );
  }
}

class _DiagnosticsPanel extends StatelessWidget {
  const _DiagnosticsPanel({
    required this.client,
    required this.report,
    required this.expanded,
    required this.onToggle,
  });

  final EtherGallopClient client;
  final EtherGallopReport? report;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final diagnostics = report?.section('netdiag');
    return _Panel(
      title: 'IP diagnostics',
      symbol: 'gauge.open.with.lines.needle.67percent.and.arrowtriangle',
      expanded: expanded,
      onToggle: onToggle,
      summary: Column(
        children: [
          if (diagnostics == null)
            const _EmptyDetail(text: 'No diagnostics report yet.')
          else ...[
            _PingSummaryRow(
              label: 'Gateway ping',
              ping: diagnostics['pingGateway'],
            ),
            _PingSummaryRow(
              label: '1.1.1.1 ping',
              ping: diagnostics['ping1111'],
            ),
            _TcpSummary(result: diagnostics['tcpGoogle80']),
            _StunSummary(result: diagnostics['stun']),
          ],
        ],
      ),
      footer: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: _DashboardButtonClip(
              child: CupertinoButton.filled(
                borderRadius: BorderRadius.zero,
                onPressed:
                    client.status == DeviceStatus.connected &&
                        report?.linkUp == true &&
                        !client.diagnosticsRequested
                    ? () => unawaited(client.runDiagnostics())
                    : null,
                child: client.diagnosticsRequested
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CupertinoActivityIndicator(radius: 8),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Run diagnostics',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    : const Text('Run diagnostics'),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (diagnostics == null) ...[
            const _EmptyDetail(text: 'No diagnostics report yet.'),
          ] else ...[
            _DataRow(
              label: 'Captive portal',
              value: _captivePortal(diagnostics['captivePortal']),
            ),
            _ExternalIpRow(result: diagnostics['externalIp']),
            _PmtudRow(result: diagnostics['pmtud']),
            const _DetailSectionTitle(title: 'Gateway ping'),
            _PingRow(label: 'Results', ping: diagnostics['pingGateway']),
            const _DetailSectionTitle(title: '1.1.1.1 ping'),
            _PingRow(label: 'Results', ping: diagnostics['ping1111']),
            const _DetailSectionTitle(title: 'Google ping with DNS + TCP'),
            _PingRow(label: 'Results', ping: diagnostics['pingGoogle']),
            _TcpRow(result: diagnostics['tcpGoogle80']),
            const _DetailSectionTitle(title: 'STUN'),
            _StunRow(result: diagnostics['stun'], showTitle: false),
            const _DetailSectionTitle(title: 'Pass'),
            _DataRow(
              label: 'Uptime at pass',
              value: _duration(diagnostics['uptimeS']),
            ),
          ],
        ],
      ),
    );
  }
}

class _LldpPanel extends StatelessWidget {
  const _LldpPanel({
    required this.report,
    required this.expanded,
    required this.onToggle,
  });

  final EtherGallopReport? report;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final neighbor = report?.section('lldp');
    return _Panel(
      title: 'LLDP neighbor',
      symbol: 'rectangle.connected.to.line.below',
      expanded: expanded,
      onToggle: onToggle,
      summary: neighbor == null
          ? const _EmptyDetail(text: 'No LLDP neighbor detected.')
          : Column(
              children: [
                _DataRow(
                  label: 'System name',
                  value: _text(neighbor['systemName']),
                ),
                _DataRow(
                  label: 'Port name',
                  value: _text(neighbor['portDescription']),
                ),
                _DataRow(
                  label: 'VLAN ID',
                  value: neighbor['pvidPresent'] == true
                      ? _text(neighbor['pvid'])
                      : 'Not advertised',
                ),
              ],
            ),
      child: neighbor == null
          ? const _EmptyDetail(text: 'No LLDP neighbor detected.')
          : Column(
              children: [
                _DataRow(
                  label: 'System name',
                  value: _text(neighbor['systemName']),
                ),
                _DataRow(
                  label: 'Port name',
                  value: _text(neighbor['portDescription']),
                ),
                _DataRow(
                  label: 'Description',
                  value: _text(neighbor['systemDescription']),
                ),
                _DataRow(
                  label: 'VLAN ID',
                  value: neighbor['pvidPresent'] == true
                      ? _text(neighbor['pvid'])
                      : 'Not advertised',
                ),
                _DataRow(
                  label: 'Expires in',
                  value: _duration(neighbor['ttlS']),
                ),
              ],
            ),
    );
  }
}

class _PingRow extends StatelessWidget {
  const _PingRow({required this.label, required this.ping});

  final String label;
  final dynamic ping;

  @override
  Widget build(BuildContext context) {
    if (ping is! Map<String, dynamic>) {
      return _DataRow(label: label, value: 'Not run');
    }
    if (ping['ran'] != true) {
      return _DataRow(label: label, value: 'Not run');
    }
    final received = _packetCount(ping['received']);
    final sent = _packetCount(ping['sent']);
    final color = received == 0
        ? CupertinoColors.systemRed.resolveFrom(context)
        : received == sent && sent > 0
        ? CupertinoColors.systemGreen.resolveFrom(context)
        : CupertinoColors.systemYellow.resolveFrom(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: CupertinoTheme.of(context).textTheme.textStyle,
                ),
              ),
              Text(
                '$received/$sent',
                style: CupertinoTheme.of(context).textTheme.textStyle
                    .copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          _DataRow(
            label: 'RTT average',
            value: _milliseconds(ping['rttAvgMs']),
          ),
          _DataRow(
            label: 'RTT range',
            value: _rttRange(ping['rttMinMs'], ping['rttMaxMs']),
          ),
          _DataRow(label: 'Jitter', value: _milliseconds(ping['jitterMs'])),
        ],
      ),
    );
  }
}

class _TcpRow extends StatelessWidget {
  const _TcpRow({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    final ran = result is Map<String, dynamic> && result['ran'] == true;
    final ok = ran && result['ok'] == true;
    final label = 'Google TCP :${ran ? result['port'] ?? 80 : 80}';
    final value = !ran
        ? 'Not run'
        : ok
        ? 'Success ${_milliseconds(result['connectMs'])}'
        : 'Failed';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: ran
                    ? (ok
                          ? CupertinoColors.systemGreen.resolveFrom(context)
                          : CupertinoColors.systemRed.resolveFrom(context))
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TcpSummary extends StatelessWidget {
  const _TcpSummary({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    final ran = result is Map<String, dynamic> && result['ran'] == true;
    final ok = ran && result['ok'] == true;
    final style = CupertinoTheme.of(context).textTheme.textStyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Google DNS + TCP',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            !ran
                ? 'Not run'
                : ok
                ? 'Success'
                : 'Failed',
            maxLines: 1,
            softWrap: false,
            style: style.copyWith(
              color: ran
                  ? (ok
                        ? CupertinoColors.systemGreen.resolveFrom(context)
                        : CupertinoColors.systemRed.resolveFrom(context))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _StunRow extends StatelessWidget {
  const _StunRow({required this.result, this.showTitle = true});

  final dynamic result;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return _DataRow(label: showTitle ? 'STUN' : 'Results', value: 'Not run');
    }
    final received = _packetCount(result['received']);
    final sent = _packetCount(result['sent']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'STUN',
              style: CupertinoTheme.of(context).textTheme.textStyle,
            ),
          ),
        Semantics(
          label:
              '$received of $sent packets received; ${_percent(result['lossPct'])}% loss',
          child: ExcludeSemantics(
            child: _PacketDistributionBar(received: received, sent: sent),
          ),
        ),
        _StunPacketsRow(
          received: received,
          sent: sent,
          lossPct: result['lossPct'],
        ),
        _DataRow(
          label: 'RTT average',
          value: _milliseconds(result['rttAvgMs']),
        ),
        _DataRow(
          label: 'RTT range',
          value: _rttRange(result['rttMinMs'], result['rttMaxMs']),
        ),
        _DataRow(label: 'Jitter', value: _milliseconds(result['jitterMs'])),
        _DataRow(
          label: 'Out of order',
          value:
              '${_packetCount(result['outOfOrder'])} (${_percent(result['outOfOrderPct'])}%)',
        ),
      ],
    );
  }
}

class _StunPacketsRow extends StatelessWidget {
  const _StunPacketsRow({
    required this.received,
    required this.sent,
    required this.lossPct,
  });

  final int received;
  final int sent;
  final dynamic lossPct;

  @override
  Widget build(BuildContext context) {
    final style = CupertinoTheme.of(context).textTheme.textStyle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              'Packets',
              style: style.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$received/$sent received · '),
                    TextSpan(
                      text: '${_percent(lossPct)}%',
                      style: style.copyWith(
                        color: _lossColor(context, lossPct),
                      ),
                    ),
                    const TextSpan(text: ' loss'),
                  ],
                ),
                softWrap: false,
                textAlign: TextAlign.right,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PacketDistributionBar extends StatelessWidget {
  const _PacketDistributionBar({required this.received, required this.sent});

  final int received;
  final int sent;

  @override
  Widget build(BuildContext context) {
    final ratio = sent == 0 ? 0.0 : (received / sent).clamp(0.0, 1.0);
    return ClipRRect(
      key: const ValueKey('stun-packet-distribution-bar'),
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: sent == 0
                  ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
                  : CupertinoColors.systemRed.resolveFrom(context),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                heightFactor: 1,
                child: ColoredBox(
                  color: CupertinoColors.systemGreen.resolveFrom(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PingSummaryRow extends StatelessWidget {
  const _PingSummaryRow({required this.label, required this.ping});

  final String label;
  final dynamic ping;

  @override
  Widget build(BuildContext context) {
    final ran = ping is Map<String, dynamic> && ping['ran'] == true;
    final received = ran ? _packetCount(ping['received']) : 0;
    final sent = ran ? _packetCount(ping['sent']) : 0;
    final status = !ran
        ? 'Not run'
        : ran && received == 0
        ? 'Failed'
        : '$received/$sent';
    final color = ran && received == 0
        ? CupertinoColors.systemRed.resolveFrom(context)
        : ran && received > 0 && received == sent
        ? CupertinoColors.systemGreen.resolveFrom(context)
        : ran && received > 0
        ? CupertinoColors.systemYellow.resolveFrom(context)
        : CupertinoColors.secondaryLabel.resolveFrom(context);
    final latency = ran && received > 0 ? _milliseconds(ping['rttAvgMs']) : '—';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              status,
              textAlign: TextAlign.right,
              style: CupertinoTheme.of(context).textTheme.textStyle
                  .copyWith(color: color),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Text(
              latency,
              textAlign: TextAlign.right,
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: ran && received > 0
                    ? CupertinoColors.systemGreen.resolveFrom(context)
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StunSummary extends StatelessWidget {
  const _StunSummary({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    final ran = result is Map<String, dynamic> && result['ran'] == true;
    final received = ran ? _packetCount(result['received']) : 0;
    final sent = ran ? _packetCount(result['sent']) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Loss',
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          if (ran)
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label:
                          '$received of $sent packets received; ${_percent(result['lossPct'])}% loss',
                      child: ExcludeSemantics(
                        child: _PacketDistributionBar(
                          received: received,
                          sent: sent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '${_percent(result['lossPct'])}%',
                      textAlign: TextAlign.right,
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(
                            color: _lossColor(context, result['lossPct']),
                          ),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              'Not run',
              style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailSectionTitle extends StatelessWidget {
  const _DetailSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: CupertinoTheme.of(context).textTheme.textStyle
            .copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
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
  final raw = _text(item['valueHex']);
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
        if (details.isNotEmpty) _DataRow(label: 'Length', value: details),
        _DataRow(label: 'Value', value: _dhcpOptionValue(item)),
      ],
    );
  }
}

class _ExternalIpRow extends StatelessWidget {
  const _ExternalIpRow({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return const _DataRow(label: 'External IP', value: 'Not run');
    }
    final addresses = <String>[
      if (result['ipv4Ok'] == true && _text(result['ipv4']) != '—')
        'IPv4 ${result['ipv4']}',
      if (result['ipv6Ok'] == true && _text(result['ipv6']) != '—')
        'IPv6 ${_text(result['ipv6'])}',
    ];
    return _DataRow(
      label: 'External IP',
      value: addresses.isEmpty ? 'Unavailable' : addresses.join(' · '),
    );
  }
}

class _PmtudRow extends StatelessWidget {
  const _PmtudRow({required this.result});

  final dynamic result;

  @override
  Widget build(BuildContext context) {
    if (result is! Map<String, dynamic> || result['ran'] != true) {
      return const _DataRow(label: 'Path MTU', value: 'Not run');
    }
    return _DataRow(
      label: 'Path MTU',
      value: result['ok'] == true
          ? '${result['pmtu']} bytes'
          : _text(result['error']),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    this.title,
    this.symbol,
    this.summary,
    this.expanded,
    this.onToggle,
    this.footer,
    required this.child,
  });

  final String? title;
  final String? symbol;
  final Widget? summary;
  final bool? expanded;
  final VoidCallback? onToggle;
  final Widget? footer;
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

class _DataRow extends StatelessWidget {
  const _DataRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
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

class _DashboardButtonClip extends StatelessWidget {
  const _DashboardButtonClip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: ShapeBorderClipper(
      shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: child,
  );
}

class _EmptyDetail extends StatelessWidget {
  const _EmptyDetail({required this.text});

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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Text(
        message,
        style: CupertinoTheme.of(context).textTheme.textStyle
            .copyWith(color: CupertinoColors.systemRed.resolveFrom(context)),
      ),
    );
  }
}

String _text(dynamic value) {
  if (value == null || value == '') return '—';
  return formatIpv6Literal(value.toString());
}

String _duration(dynamic value) {
  if (value is! num || value < 0) return '—';
  final seconds = value.round();
  if (seconds >= 3600) {
    return '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';
  }
  if (seconds >= 60) return '${seconds ~/ 60}m ${seconds % 60}s';
  return '$seconds s';
}

String _milliseconds(dynamic value) =>
    value is num ? '${value.toStringAsFixed(1)} ms' : '—';

String _percent(dynamic value) => value is num ? value.toStringAsFixed(1) : '—';

Color _lossColor(BuildContext context, dynamic value) {
  if (value is! num) return CupertinoColors.secondaryLabel.resolveFrom(context);
  if (value >= 100) return CupertinoColors.systemRed.resolveFrom(context);
  if (value >= 3) return CupertinoColors.systemYellow.resolveFrom(context);
  return CupertinoColors.systemGreen.resolveFrom(context);
}

String _rttRange(dynamic min, dynamic max) => min is num && max is num
    ? '${_milliseconds(min)}–${_milliseconds(max)}'
    : '—';

int _packetCount(dynamic value) =>
    value is num ? value.toInt().clamp(0, 0x7fffffff).toInt() : 0;

String _captivePortal(dynamic value) => switch (value) {
  'detected' => 'Detected',
  'notDetected' => 'Not detected',
  _ => 'Unknown',
};
