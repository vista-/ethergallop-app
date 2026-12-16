import 'package:flutter/widgets.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/connectivity_progress_controller.dart';
import 'package:ethergallop/features/dashboard/dashboard_connectivity_panels.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';
import 'package:ethergallop/features/dashboard/dashboard_diagnostics_panels.dart';

/// Displays tester connectivity, diagnostics, LLDP, and connection controls.
class DashboardPage extends StatefulWidget {
  /// Creates a dashboard that reads and controls [client].
  const DashboardPage({super.key, required this.client});

  /// Client that supplies tester status and report data.
  final EtherGallopClient client;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late ConnectivityProgressController _connectivityProgress;
  final _ethernetPanelKey = GlobalKey();
  EtherGallopReport? _lastDiagnosticsReport;
  bool _linkWasUp = false;
  bool _diagnosticsExpanded = false;
  bool _lldpExpanded = false;

  @override
  void initState() {
    super.initState();
    _listenToClient();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      oldWidget.client.removeListener(_rememberDiagnostics);
      _connectivityProgress.dispose();
      _linkWasUp = false;
      _listenToClient();
    }
  }

  void _listenToClient() {
    widget.client.addListener(_rememberDiagnostics);
    _connectivityProgress = ConnectivityProgressController(widget.client);
    _rememberDiagnostics();
  }

  void _rememberDiagnostics() {
    final report = widget.client.report;
    if (report == null || !report.linkUp) {
      _linkWasUp = false;
      return;
    }
    // Keep the last pass on unplug, then start fresh on the next port.
    if (!_linkWasUp) _lastDiagnosticsReport = null;
    _linkWasUp = true;
    final diagnostics = report.ipv4Diagnostics;
    if (diagnostics != null &&
        (report.version == 1 || diagnostics['state'] == 'complete')) {
      _lastDiagnosticsReport = report;
    }
  }

  @override
  void dispose() {
    widget.client.removeListener(_rememberDiagnostics);
    _connectivityProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: true,
      bottom: false,

      child: AnimatedBuilder(
        animation: _connectivityProgress,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final report = widget.client.report;
            final connection = ConnectionPanel(client: widget.client);
            final ethernet = EthernetPanel(
              key: _ethernetPanelKey,
              client: widget.client,
              report: report,
              connectivityReportPending: _connectivityProgress.pending,
              waitingForCarrier: _connectivityProgress.waitingForCarrier,
              onSetLinkEnabled: _connectivityProgress.setLinkEnabled,
            );
            final diagnostics = DiagnosticsPanel(
              client: widget.client,
              report: report,
              lastDiagnosticsReport: _lastDiagnosticsReport,
              expanded: _diagnosticsExpanded,
              onToggle: () =>
                  setState(() => _diagnosticsExpanded = !_diagnosticsExpanded),
            );
            final lldp = LldpPanel(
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
                        // Use two columns only when the viewport can fit them.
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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      child: Text(
        message,
        style: dashboardBodyTextStyle(context)
            .copyWith(color: dashboardErrorColor(context)),
      ),
    );
  }
}
