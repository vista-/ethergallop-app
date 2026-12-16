import 'package:flutter/widgets.dart';

import 'tester_panel.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';

import 'package:ethergallop/features/dashboard/dashboard_controller.dart';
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
  late DashboardController _controller;
  final _ethernetPanelKey = GlobalKey();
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
      _controller.dispose();

      _listenToClient();
    }
  }

  void _listenToClient() {
    _controller = DashboardController(widget.client);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: true,
      bottom: false,

      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final report = widget.client.report;
            final connection = ConnectionPanel(client: widget.client);
            final ethernet = EthernetPanel(
              key: _ethernetPanelKey,
              client: widget.client,
              report: report,
              connectivityReportPending: _controller.pending,
              waitingForCarrier: _controller.waitingForCarrier,
              onSetLinkEnabled: _controller.setLinkEnabled,
            );
            final diagnostics = DiagnosticsPanel(
              client: widget.client,
              report: report,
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
