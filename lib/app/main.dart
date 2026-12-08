import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/features/route/route_probe_page.dart';
import 'package:ethergallop/features/route/route_probe_controller.dart';
import 'package:ethergallop/features/capture/capture_page.dart';
import 'package:ethergallop/features/capture/capture_session_controller.dart';
import 'package:ethergallop/features/sharing/share_controller.dart';
import 'package:ethergallop/features/dashboard/dashboard_page.dart';
import 'package:ethergallop/features/ptp/ptp_page.dart';

export 'package:ethergallop/features/dashboard/dashboard_page.dart'
    show DashboardPage;

/// Starts the EtherGallop app.
void main() {
  runApp(const MyApp());
}

/// Owns the tester client and the app's feature pages.
class MyApp extends StatefulWidget {
  /// Creates the app with a supplied client or the Bluetooth client.
  const MyApp({
    super.key,
    this.client,
    this.platform,
    this.ptpElapsedSinceReport,
  });

  /// Optional client used for tests or a supplied tester connection.
  final EtherGallopClient? client;

  /// Optional platform override for tests.
  final TargetPlatform? platform;

  /// Supplies fixed PTP elapsed time to previews and tests.
  final Duration Function()? ptpElapsedSinceReport;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const _tabTransitionDuration = Duration(milliseconds: 260);
  late final EtherGallopClient _client;
  late final RouteProbeController _routeController;
  late final CaptureSessionController _captureController;
  late final ShareController _shareController;
  late final PageController _pageController;
  int _tabIndex = 0;

  void _selectTab(int index) {
    if (index == _tabIndex || index < 0 || index > 3) return;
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
    _shareController = ShareController(
      client: _client,
      routeReport: () => _routeController.cliReport,
    );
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
    if ((widget.platform ?? defaultTargetPlatform) == TargetPlatform.android) {
      return _buildAndroidApp();
    }
    return _buildCupertinoApp();
  }

  Widget _buildCupertinoApp() {
    return CupertinoApp(
      title: 'EtherGallop',
      debugShowCheckedModeBanner: false,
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
      home: Theme(
        data: ThemeData(platform: TargetPlatform.iOS),
        child: Builder(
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
                      _KeepAlivePage(
                        child: PtpPage(
                          client: _client,
                          isActive: _tabIndex == 3,
                          elapsedSinceReport: widget.ptpElapsedSinceReport,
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
                      CNTabBarItem(label: 'PTP', icon: CNSymbol('clock')),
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
      ),
    );
  }

  Widget _buildAndroidApp() {
    return MaterialApp(
      title: 'EtherGallop',
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (appContext) => Scaffold(
          appBar: AppBar(
            title: const Text('EtherGallop'),
            actions: [
              IconButton(
                tooltip: 'Share report',
                onPressed: () => _showMaterialShareOptions(appContext),
                icon: const Icon(Icons.share),
              ),
            ],
          ),
          body: SafeArea(
            bottom: false,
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
                _KeepAlivePage(
                  child: PtpPage(
                    client: _client,
                    isActive: _tabIndex == 3,
                    elapsedSinceReport: widget.ptpElapsedSinceReport,
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _tabIndex,
            onTap: _selectTab,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.speed), label: 'Status'),
              BottomNavigationBarItem(icon: Icon(Icons.route), label: 'Route'),
              BottomNavigationBarItem(
                icon: Icon(Icons.list_alt),
                label: 'Capture',
              ),
              BottomNavigationBarItem(icon: Icon(Icons.schedule), label: 'PTP'),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showShareOptions(BuildContext context) async {
    final activeTab = _tabIndex;
    final tabLabel = ['Status', 'Route', 'Capture', 'PTP'][activeTab];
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
    final title = _shareController.reportTitle(tabLabel, requestedName);
    final selectedAction = switch (action) {
      'markdown' => ShareAction.markdown,
      'pdf' => ShareAction.pdf,
      'pcap' => ShareAction.pcap,
      _ => null,
    };
    if (selectedAction == null) return;
    try {
      final copied = await _shareController.performAction(
        action: selectedAction,
        tabIndex: activeTab,
        title: title,
        sharePositionOrigin: () => _shareOrigin(context),
      );
      if (copied && context.mounted) {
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

  Future<void> _showMaterialShareOptions(BuildContext context) async {
    final activeTab = _tabIndex;
    final tabLabel = ['Status', 'Route', 'Capture', 'PTP'][activeTab];
    var requestedName = '';
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Text(
                    'Share report',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TextField(
                    onChanged: (value) => requestedName = value.trim(),
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Optional report name',
                      hintText: 'Leave blank to use $tabLabel',
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.content_copy),
                  title: const Text('Copy as Markdown'),
                  onTap: () => Navigator.pop(context, 'markdown'),
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: const Text('Share as PDF'),
                  onTap: () => Navigator.pop(context, 'pdf'),
                ),
                if (activeTab == 2)
                  ListTile(
                    leading: const Icon(Icons.share),
                    title: const Text('Share as PCAP'),
                    onTap: () => Navigator.pop(context, 'pcap'),
                  ),
                ListTile(
                  title: const Text('Cancel'),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    final title = _shareController.reportTitle(tabLabel, requestedName);
    final selectedAction = switch (action) {
      'markdown' => ShareAction.markdown,
      'pdf' => ShareAction.pdf,
      'pcap' => ShareAction.pcap,
      _ => null,
    };
    if (selectedAction == null) return;
    try {
      final copied = await _shareController.performAction(
        action: selectedAction,
        tabIndex: activeTab,
        title: title,
        sharePositionOrigin: () => _shareOrigin(context),
      );
      if (copied && context.mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            content: const Text('Markdown copied to clipboard.'),
            actions: [
              TextButton(
                child: const Text('OK'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Could not share report'),
            content: Text('$error'),
            actions: [
              TextButton(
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
