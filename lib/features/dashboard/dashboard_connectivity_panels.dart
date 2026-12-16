import 'dart:async';
import 'dart:convert';

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;
import 'package:file_picker/file_picker.dart';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';

const _amberActionColor = Color(0xFFB45309);

/// Shows tester status and available connection actions.
class ConnectionPanel extends StatefulWidget {
  /// Creates a panel for [client].
  const ConnectionPanel({super.key, required this.client});

  /// Client that supplies connection state and actions.
  final EtherGallopClient client;

  @override
  State<ConnectionPanel> createState() => _ConnectionPanelState();
}

class _ConnectionPanelState extends State<ConnectionPanel> {
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  bool _expanded = false;
  bool _saving = false;
  bool _disconnecting = false;
  bool _saveWarning = false;
  bool _draftInitialized = false;
  String? _editError;
  String? _saveWarningText;
  bool _sawDisconnectAfterSave = false;
  bool _wasConnected = false;
  String? _editingDeviceName;
  bool _choosingFirmware = false;
  String? _firmwarePickerError;

  EtherGallopClient get client => widget.client;

  @override
  void initState() {
    super.initState();
    _wasConnected = client.status == DeviceStatus.connected;
    client.addListener(_handleClientChange);
  }

  void _handleClientChange() {
    if (!mounted) return;
    final connected = client.status == DeviceStatus.connected;
    if (!connected && _wasConnected) {
      _draftInitialized = false;
      _editingDeviceName = null;
      _pinController.clear();
    }
    if (connected && !_wasConnected) {
      final identity = client.deviceName;
      if (_draftInitialized &&
          identity != null &&
          identity != _editingDeviceName) {
        _draftInitialized = false;
      }
    }
    if (connected && _expanded && !_draftInitialized) {
      _initializeDraftFromReport();
    }
    if (_saveWarning && !connected) _sawDisconnectAfterSave = true;
    if (_saveWarning &&
        connected &&
        _sawDisconnectAfterSave &&
        !_wasConnected) {
      _saveWarning = false;
    }
    _wasConnected = connected;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant ConnectionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      oldWidget.client.removeListener(_handleClientChange);
      widget.client.addListener(_handleClientChange);
      _draftInitialized = false;
      _editingDeviceName = null;
      _saveWarning = false;
      _pinController.clear();
      _wasConnected = client.status == DeviceStatus.connected;
    }
  }

  String? get _reportedTesterName {
    final reportName = client.report?.data['deviceName'];
    return reportName is String && reportName.isNotEmpty ? reportName : null;
  }

  void _initializeDraftFromReport() {
    final name = _reportedTesterName;
    if (name == null) return;
    _nameController.text = name;
    _pinController.clear();
    _draftInitialized = true;
    _editingDeviceName = client.deviceName;
  }

  @override
  void dispose() {
    client.removeListener(_handleClientChange);
    _nameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        _disconnecting ||
        client.otaBusy ||
        _saveWarning ||
        _reportedTesterName == null)
      return;
    final name = _nameController.text;
    final pin = _pinController.text;
    if (!_validName(name) ||
        (pin.isNotEmpty && !RegExp(r'^[0-9]{6}$').hasMatch(pin)))
      return;
    setState(() {
      _saving = true;
      _editError = null;
    });
    try {
      final nameChanged = name != _reportedTesterName;
      final ok = nameChanged && pin.isNotEmpty
          ? await client.setNameAndPin(name, pin)
          : nameChanged
          ? await client.setName(name)
          : await client.setPin(pin);
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (ok) {
          _saveWarning = true;
          _sawDisconnectAfterSave = client.status != DeviceStatus.connected;
          _saveWarningText = pin.isNotEmpty
              ? 'Tester disconnected. Reconnect and pair again using the new PIN. If pairing fails, remove its old Bluetooth pairing first.'
              : 'Tester disconnected. Reconnect and authenticate again with the existing pairing.';
          _nameController.text = name;
          _pinController.clear();
        } else {
          _editError =
              client.errorMessage ?? 'Could not update tester settings.';
        }
      });
    } catch (error) {
      if (mounted)
        setState(() {
          _saving = false;
          _editError = '$error';
        });
    }
  }

  Future<void> _disconnect() async {
    if (client.otaBusy) return;
    setState(() {
      _disconnecting = true;
      _editError = null;
    });
    try {
      await client.disconnect();
    } catch (error) {
      if (mounted) setState(() => _editError = '$error');
    } finally {
      if (mounted) setState(() => _disconnecting = false);
    }
  }

  Future<void> _chooseFirmware() async {
    if (_choosingFirmware || client.otaBusy || !client.otaSupported) return;
    setState(() {
      _choosingFirmware = true;
      _firmwarePickerError = null;
    });
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['bin'],
      );
      if (!mounted || selection == null) return;
      final path = selection.files.single.path;
      if (path == null || path.isEmpty) {
        setState(() => _firmwarePickerError = 'Could not access that file.');
        return;
      }
      await client.startFirmwareUpdate(path);
    } catch (error) {
      if (mounted) setState(() => _firmwarePickerError = '$error');
    } finally {
      if (mounted) setState(() => _choosingFirmware = false);
    }
  }

  Future<void> _cancelFirmwareUpdate() async {
    try {
      await client.cancelFirmwareUpdate();
    } catch (error) {
      if (mounted) setState(() => _firmwarePickerError = '$error');
    }
  }

  void _toggleExpanded() {
    setState(() {
      _expanded = !_expanded;
      if (_expanded && !_draftInitialized) _initializeDraftFromReport();
    });
  }

  @override
  Widget build(BuildContext context) {
    final connected = client.status == DeviceStatus.connected;
    final scanning = client.status == DeviceStatus.scanning;
    final connecting = client.status == DeviceStatus.connecting;
    final reconnecting = client.status == DeviceStatus.reconnecting;
    final materialDashboard = dashboardUsesMaterial(context);
    final firmwareTint = CupertinoColors.activeBlue.resolveFrom(context);
    final firmwareProgress = client.otaProgress.clamp(0, 1).toDouble();
    final canChooseFirmware =
        client.otaSupported && !client.otaBusy && !_choosingFirmware;
    final color = connected
        ? dashboardSuccessColor(context)
        : reconnecting
        ? dashboardWarningColor(context)
        : client.status == DeviceStatus.disconnected &&
              client.deviceName != null
        ? dashboardErrorColor(context)
        : dashboardMutedColor(context);
    final testerName = _reportedTesterName ?? 'Loading tester details…';
    final statusText = connected
        ? testerName
        : scanning
        ? 'Searching nearby testers'
        : connecting
        ? 'Connecting to ${client.deviceName ?? 'EtherGallop'}'
        : reconnecting
        ? 'Reconnecting to ${client.deviceName ?? 'EtherGallop'}'
        : client.deviceName != null
        ? 'Disconnected from ${client.deviceName}'
        : 'No tester connected';

    final name = _nameController.text;
    final pin = _pinController.text;
    final dirty =
        name.isNotEmpty &&
        ((_reportedTesterName != null && name != _reportedTesterName) ||
            pin.isNotEmpty);
    final valid =
        _validName(name) &&
        (pin.isEmpty || RegExp(r'^[0-9]{6}$').hasMatch(pin));
    final canSave =
        valid &&
        dirty &&
        _reportedTesterName != null &&
        !_saving &&
        !_disconnecting &&
        !_saveWarning;
    final header = Row(
      children: [
        Icon(
          dashboardUsesMaterial(context)
              ? connected
                    ? material.Icons.wifi
                    : material.Icons.bluetooth
              : connected
              ? CupertinoIcons.dot_radiowaves_left_right
              : CupertinoIcons.bluetooth,
          color: color,
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(statusText, style: dashboardTitleTextStyle(context)),
        ),
        if (connected)
          Icon(
            dashboardUsesMaterial(context)
                ? _expanded
                      ? material.Icons.expand_less
                      : material.Icons.expand_more
                : _expanded
                ? CupertinoIcons.chevron_up
                : CupertinoIcons.chevron_down,
            size: 16,
            color: dashboardMutedColor(context),
          ),
        if (connecting || reconnecting || scanning)
          dashboardProgressIndicator(context),
      ],
    );
    return DashboardPanel(
      onToggle: connected ? _toggleExpanded : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (connected)
            material.Tooltip(
              message: _expanded
                  ? 'Collapse tester details'
                  : 'Expand tester details',
              child: DashboardActionButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: _toggleExpanded,
                child: header,
              ),
            )
          else
            header,
          if (scanning) ...[
            const SizedBox(height: 8),
            Text(
              'Keep the tester nearby and powered on.',
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
            ),
          ],
          if (reconnecting) ...[
            const SizedBox(height: 8),
            Text(
              'Will retry automatically.',
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
            ),
          ],
          if (_saveWarning) ...[
            const SizedBox(height: 8),
            Text(
              _saveWarningText ?? 'Tester may disconnect. Reconnect and pair again to finish updating.',
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardWarningColor(context)),
            ),
          ],
          if (connected && _expanded) ...[
            const SizedBox(height: 6),
            DashboardDataRow(label: 'Board', value: _detail('boardVersion')),
            Row(
              children: [
                Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'Firmware',
                      maxLines: 1,
                      style: dashboardBodyTextStyle(context)
                          .copyWith(color: dashboardMutedColor(context)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      _detail('firmwareVersion'),
                      maxLines: 1,
                      style: dashboardBodyTextStyle(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                material.Tooltip(
                  message: client.otaSupported
                      ? 'Choose a firmware file to install'
                      : 'Install OTA-capable firmware over serial first.',
                  child: DashboardButtonClip(
                    child: DashboardActionButton(
                      key: const ValueKey('firmware-update-button'),
                      padding: EdgeInsets.zero,
                      color: canChooseFirmware
                          ? firmwareTint
                          : dashboardNeutralFillColor(context),
                      onPressed: canChooseFirmware ? _chooseFirmware : null,
                      child: SizedBox.square(
                        dimension: 48,
                        child: Center(
                          child: _choosingFirmware
                              ? dashboardProgressIndicator(context, radius: 8)
                              : Icon(
                                  materialDashboard
                                      ? material.Icons.system_update_alt
                                      : CupertinoIcons.arrow_up_circle,
                                  color: canChooseFirmware
                                      ? CupertinoColors.white
                                      : dashboardMutedColor(context),
                                  size: 20,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (!client.otaSupported) ...[
              const SizedBox(height: 4),
              Text(
                'Install OTA-capable firmware over serial first.',
                style: dashboardBodyTextStyle(context)
                    .copyWith(color: dashboardMutedColor(context)),
              ),
            ],
            if (client.otaSupported) ...[
              if (client.otaBusy) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: materialDashboard
                          ? material.LinearProgressIndicator(
                              value: firmwareProgress,
                              color: firmwareTint,
                              backgroundColor: dashboardNeutralFillColor(
                                context,
                              ),
                              semanticsLabel: 'Firmware update progress',
                            )
                          : CNProgressIndicator(
                              value: firmwareProgress,
                              tint: firmwareTint,
                              semanticLabel: 'Firmware update progress',
                            ),
                    ),
                    const SizedBox(width: 12),
                    DashboardButtonClip(
                      child: DashboardActionButton(
                        key: const ValueKey('firmware-update-cancel-button'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        color: _amberActionColor,
                        onPressed: _cancelFirmwareUpdate,
                        child: Text(
                          'Cancel',
                          style: dashboardBodyTextStyle(context).copyWith(
                            color: dashboardActionForegroundColor(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (client.otaMessage != null &&
                  client.otaMessage!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  client.otaMessage!,
                  key: const ValueKey('firmware-update-message'),
                  style: dashboardBodyTextStyle(context)
                      .copyWith(color: dashboardMutedColor(context)),
                ),
              ],
              if (_firmwarePickerError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _firmwarePickerError!,
                  style: dashboardBodyTextStyle(context)
                      .copyWith(color: dashboardErrorColor(context)),
                ),
              ],
            ],
            const SizedBox(height: 12),
            _settingsField(
              context,
              'Name',
              _nameController,
              key: const ValueKey('tester-name-field'),
            ),
            const SizedBox(height: 8),
            _settingsField(
              context,
              'PIN',
              _pinController,
              key: const ValueKey('tester-pin-field'),
              obscure: true,
            ),
            if (_editError != null) ...[
              const SizedBox(height: 8),
              Text(
                _editError!,
                style: dashboardBodyTextStyle(context)
                    .copyWith(color: dashboardErrorColor(context)),
              ),
            ],
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: DashboardButtonClip(
                      child: DashboardActionButton(
                        key: const ValueKey('tester-save-button'),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        color: canSave
                            ? _amberActionColor
                            : dashboardNeutralFillColor(context),
                        onPressed: canSave && !client.otaBusy ? _save : null,
                        child: _saving
                            ? dashboardProgressIndicator(context)
                            : Text(
                                'Save',
                                style: dashboardBodyTextStyle(context).copyWith(
                                  color: canSave
                                      ? dashboardActionForegroundColor(context)
                                      : dashboardMutedColor(context),
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DashboardButtonClip(
                      child: DashboardActionButton(
                        key: const ValueKey('tester-disconnect-button'),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        color: const Color(0xFFB42318),
                        onPressed: _saving || _disconnecting || client.otaBusy
                            ? null
                            : _disconnect,
                        child: _disconnecting
                            ? dashboardProgressIndicator(context)
                            : const Text(
                                'Disconnect',
                                style: TextStyle(color: CupertinoColors.white),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!connected && client.devices.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final device in client.devices)
              DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 10),
                onPressed: () => unawaited(client.connect(device)),
                child: Row(
                  children: [
                    Icon(
                      dashboardUsesMaterial(context)
                          ? material.Icons.wifi
                          : CupertinoIcons.dot_radiowaves_left_right,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        device.name,
                        textAlign: TextAlign.left,
                        style: dashboardBodyTextStyle(context),
                      ),
                    ),
                    Text(
                      '${device.rssi} dBm',
                      style: dashboardBodyTextStyle(context)
                          .copyWith(color: dashboardMutedColor(context)),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      dashboardUsesMaterial(context)
                          ? material.Icons.chevron_right
                          : CupertinoIcons.chevron_right,
                      size: 16,
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: DashboardButtonClip(
              child: DashboardActionButton(
                filled: true,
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

  String _detail(String key) {
    final value = client.report?.data[key];
    return value is String && value.isNotEmpty ? value : '—';
  }

  bool _validName(String value) =>
      value.isNotEmpty &&
      utf8.encode(value).length <= 31 &&
      !RegExp(r'\p{Cc}', unicode: true).hasMatch(value);

  Widget _settingsField(
    BuildContext context,
    String label,
    TextEditingController controller, {
    required Key key,
    bool obscure = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: dashboardBodyTextStyle(context)),
      const SizedBox(height: 4),
      dashboardUsesMaterial(context)
          ? material.TextField(
              key: key,
              controller: controller,
              obscureText: obscure,
              keyboardType: obscure ? TextInputType.number : TextInputType.text,
              maxLength: obscure ? 6 : 32,
              onChanged: (_) => setState(() {}),
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              decoration: material.InputDecoration(
                hintText: obscure ? '••••••' : null,
                counterText: '',
                isDense: true,
                border: const material.OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            )
          : CupertinoTextField(
              key: key,
              controller: controller,
              obscureText: obscure,
              placeholder: obscure ? '••••••' : null,
              keyboardType: obscure ? TextInputType.number : TextInputType.text,
              maxLength: obscure ? 6 : 32,
              onChanged: (_) => setState(() {}),
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
    ],
  );
}

/// Shows link and IP configuration with connectivity actions.
class EthernetPanel extends StatefulWidget {
  /// Creates a connectivity panel for [client] and [report].
  const EthernetPanel({
    super.key,
    required this.client,
    required this.report,
    required this.connectivityReportPending,
    required this.waitingForCarrier,
    required this.onSetLinkEnabled,
    this.initiallyExpanded = false,
  });

  /// Client that runs connectivity actions.
  final EtherGallopClient client;

  /// Latest tester report, if one is ready.
  final EtherGallopReport? report;

  /// True while the app waits for a connectivity report.
  final bool connectivityReportPending;

  /// Whether a link enable command is waiting for carrier.
  final bool waitingForCarrier;

  /// Starts a link toggle from this panel.
  final Future<void> Function(bool enabled) onSetLinkEnabled;

  /// Whether both address families start expanded.
  final bool initiallyExpanded;

  @override
  State<EthernetPanel> createState() => _EthernetPanelState();
}

class _EthernetPanelState extends State<EthernetPanel> {
  late bool _ipv4Expanded = widget.initiallyExpanded;
  late bool _ipv6Expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final client = widget.client;
    final dhcp = report?.ipv4Dhcp;
    final ipv6 = report?.ipv6Connection;
    final leaseValid = dhcp?['valid'] == true;
    final linkUp = report?.linkUp == true;
    final updating =
        widget.connectivityReportPending || client.connectivityActionBusy;
    final link = DashboardDataRow(
      label: 'Link',
      value: report == null
          ? 'Waiting for tester'
          : linkUp
          ? 'Up'
          : 'Down',
      valueColor: report == null
          ? null
          : linkUp
          ? dashboardSuccessColor(context)
          : dashboardErrorColor(context),
    );
    final dhcpIp = DashboardDataRow(
      label: 'DHCP IP',
      value: leaseValid ? dashboardText(dhcp?['ip']) : '—',
    );
    final slaacIp = DashboardDataRow(
      label: 'SLAAC IP',
      value: dashboardText(linkUp ? (ipv6?['address']) : null),
    );

    return DashboardPanel(
      title: 'Connectivity',
      symbol: 'network',
      expanded: _ipv4Expanded || _ipv6Expanded,
      showChildWhenCollapsed: true,
      onToggle: () => setState(() {
        final expand = !_ipv4Expanded && !_ipv6Expanded;
        _ipv4Expanded = expand;
        _ipv6Expanded = expand;
      }),
      footer: Row(
        children: [
          Expanded(
            child: DashboardButtonClip(
              child: DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: _amberActionColor,
                onPressed:
                    client.status == DeviceStatus.connected &&
                        linkUp &&
                        !client.connectivityActionBusy
                    ? () => unawaited(client.flushAddress())
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Flush Address',
                        style: dashboardBodyTextStyle(context).copyWith(
                          color: dashboardActionForegroundColor(context),
                        ),
                      ),
                    ),
                    if (updating) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        label: 'Updating connectivity',
                        liveRegion: true,
                        child: dashboardProgressIndicator(context, radius: 8),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DashboardButtonClip(
              child: DashboardActionButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: linkUp
                    ? const Color(0xFFB42318)
                    : dashboardActionColor(context),
                onPressed:
                    client.status == DeviceStatus.connected &&
                        !widget.waitingForCarrier &&
                        !client.connectivityActionBusy
                    ? () => unawaited(widget.onSetLinkEnabled(!linkUp))
                    : null,
                child: Text(
                  linkUp ? 'Turn Link Off' : 'Turn Link On',
                  style: TextStyle(
                    color: dashboardActionForegroundColor(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          link,
          _IpSectionHeading(
            title: 'IPv4',
            expanded: _ipv4Expanded,
            onToggle: () => setState(() => _ipv4Expanded = !_ipv4Expanded),
          ),
          dhcpIp,
          if (_ipv4Expanded && leaseValid) ...[
            DashboardDataRow(
              label: 'Gateway',
              value: dashboardText(report?.dhcpGateway),
            ),
            DashboardDataRow(
              label: 'Netmask',
              value: dashboardText(dhcp?['netmask']),
            ),
            DashboardDataRow(
              label: 'DNS',
              value: dashboardText(dhcp?['dnsMain']),
            ),
            if (dashboardText(dhcp?['dnsBackup']) != '—')
              DashboardDataRow(
                label: 'Backup DNS',
                value: dashboardText(dhcp?['dnsBackup']),
              ),
            DashboardDataRow(
              label: 'Lease time',
              value: dashboardDuration(dhcp?['leaseTimeS']),
            ),
            DashboardDataRow(
              label: 'Renew in',
              value: dashboardDuration(dhcp?['renewTimeS']),
            ),
            DashboardDataRow(
              label: 'Rebind in',
              value: dashboardDuration(dhcp?['rebindTimeS']),
            ),
            if (dhcp?['capportOptionPresent'] == true)
              DashboardDataRow(
                label: 'Captive portal option',
                value: dhcp?['capportOptionCaptive'] == true
                    ? 'Captive'
                    : 'Not captive',
              ),
            _RawDhcpOptions(options: dhcp?['rawOptions']),
          ] else if (_ipv4Expanded)
            DashboardEmptyDetail(
              text: report == null
                  ? 'Connect to a tester to see link and lease details.'
                  : 'No DHCPv4 lease available.',
            ),
          _IpSectionHeading(
            title: 'IPv6',
            expanded: _ipv6Expanded,
            onToggle: () => setState(() => _ipv6Expanded = !_ipv6Expanded),
          ),
          slaacIp,
          if (_ipv6Expanded)
            if (ipv6 == null)
              const DashboardEmptyDetail(
                text: 'No IPv6 connection details available.',
              )
            else ...[
              DashboardDataRow(
                label: 'Link-local IP',
                value: dashboardText(ipv6['linkLocalAddress']),
              ),
              DashboardDataRow(
                label: 'Router',
                value: dashboardText(ipv6['router']),
              ),
              DashboardDataRow(
                label: 'Router lifetime',
                value: dashboardDuration(ipv6['routerLifetimeS']),
              ),
              DashboardDataRow(
                label: 'Router advertisement',
                value: _yesNo(ipv6['raSeen']),
              ),
              DashboardDataRow(
                label: 'RA managed flag',
                value: _yesNo(ipv6['raManaged']),
              ),
              DashboardDataRow(
                label: 'RA other flag',
                value: _yesNo(ipv6['raOther']),
              ),
              DashboardDataRow(
                label: 'Stateless DHCPv6 enabled',
                value: _yesNo(ipv6['dhcp6Enabled']),
              ),
              DashboardDataRow(
                label: 'DNS',
                value: dashboardText(ipv6['dnsMain']),
              ),
              DashboardDataRow(
                label: 'Backup DNS',
                value: dashboardText(ipv6['dnsBackup']),
              ),
            ],
        ],
      ),
    );
  }

  String _yesNo(Object? value) => switch (value) {
    true => 'Yes',
    false => 'No',
    _ => '—',
  };
}

class _IpSectionHeading extends StatelessWidget {
  const _IpSectionHeading({
    required this.title,
    required this.expanded,
    required this.onToggle,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      title,
      style: dashboardBodyTextStyle(context)
          .copyWith(fontWeight: FontWeight.w600),
    );
    const padding = EdgeInsets.symmetric(vertical: 6);
    return Semantics(
      expanded: expanded,
      child: DashboardActionButton(
        padding: padding,
        minSize: 0,
        onPressed: onToggle,
        child: Row(
          children: [
            Expanded(child: label),
            Icon(
              dashboardUsesMaterial(context)
                  ? expanded
                        ? material.Icons.expand_less
                        : material.Icons.expand_more
                  : expanded
                  ? CupertinoIcons.chevron_up
                  : CupertinoIcons.chevron_down,
              size: 16,
              color: dashboardMutedColor(context),
            ),
          ],
        ),
      ),
    );
  }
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
        DashboardActionButton(
          padding: const EdgeInsets.symmetric(vertical: 8),
          onPressed: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Raw DHCP options (${uniqueOptions.length})',
                  style: dashboardBodyTextStyle(context),
                ),
              ),
              Icon(
                dashboardUsesMaterial(context)
                    ? _expanded
                          ? material.Icons.expand_less
                          : material.Icons.expand_more
                    : _expanded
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
  final raw = dashboardText(item['valueHex']);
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
            style: dashboardBodyTextStyle(context),
          ),
        ),
        if (details.isNotEmpty)
          DashboardDataRow(label: 'Length', value: details),
        DashboardDataRow(label: 'Value', value: _dhcpOptionValue(item)),
      ],
    );
  }
}

/// Shows a shared dashboard panel and its optional details.
