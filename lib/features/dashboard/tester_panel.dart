import 'dart:async';
import 'dart:io';

import 'package:ethergallop/domain/tester_identity.dart';

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart' as material;
import 'package:file_picker/file_picker.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';

Future<List<InternetAddress>> _lookupPingTarget(
  String host, {
  required InternetAddressType type,
}) async {
  if (defaultTargetPlatform != TargetPlatform.iOS ||
      type != InternetAddressType.IPv6) {
    return InternetAddress.lookup(host, type: type);
  }

  const dns = MethodChannel('horse.ip.ethergallop/dns');
  final answers = await dns.invokeListMethod<String>('lookupIPv6', host);
  return (answers ?? const []).map(InternetAddress.tryParse).nonNulls.toList();
}

/// Shows tester status and available connection actions.
class ConnectionPanel extends StatefulWidget {
  /// Creates a panel for [client].
  const ConnectionPanel({
    super.key,
    required this.client,
    this.lookup = _lookupPingTarget,
  });

  final Future<List<InternetAddress>> Function(
    String host, {
    required InternetAddressType type,
  })
  lookup;

  /// Client that supplies connection state and actions.
  final EtherGallopClient client;

  @override
  State<ConnectionPanel> createState() => _ConnectionPanelState();
}

class _ConnectionPanelState extends State<ConnectionPanel> {
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  final _targets = {
    for (final target in DiagnosticTarget.values)
      target: TextEditingController(),
  };

  final _pingFocus = {
    DiagnosticTarget.ipv4: FocusNode(),
    DiagnosticTarget.ipv6: FocusNode(),
  };
  final _pending = <DiagnosticTarget, Object>{};
  final _failed = <DiagnosticTarget>{};

  bool get _hasTargets => client.report?.identity?.pingIpv4.isNotEmpty == true;

  Map<DiagnosticTarget, String> get _targetChanges => {
    if (_hasTargets)
      for (final entry in _targets.entries)
        if (entry.value.text != entry.key.value(client.report!.identity!))
          entry.key: entry.value.text,
  };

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
    for (final entry in _pingFocus.entries) {
      entry.value.addListener(() {
        if (!entry.value.hasFocus) _resolvePing(entry.key);
      });
    }
    _last = _visibleState;
    _wasConnected = client.status == DeviceStatus.connected;
    client.addListener(_handleClientChange);
  }

  late Record _last;
  Record get _visibleState => (
    client.status,
    client.deviceName,
    client.report?.identity,
    client.otaSupported,
    client.otaBusy,
    client.otaProgress,
    client.otaMessage,
  );

  void _handleClientChange() {
    if (!mounted) return;
    final next = _visibleState;
    if (client.status != DeviceStatus.scanning && next == _last) return;
    _last = next;
    final connected = client.status == DeviceStatus.connected;
    if (!connected && _wasConnected) {
      _resetDraft();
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
      _last = _visibleState;
      oldWidget.client.removeListener(_handleClientChange);
      widget.client.addListener(_handleClientChange);
      _resetDraft();
      _saveWarning = false;
      _wasConnected = client.status == DeviceStatus.connected;
      if (_wasConnected && _expanded) _initializeDraftFromReport();
    }
  }

  String? get _reportedTesterName {
    final reportName = client.report?.identity?.deviceName;
    return reportName is String && reportName.isNotEmpty ? reportName : null;
  }

  void _resetDraft() {
    _pending.clear();
    _failed.clear();
    _draftInitialized = false;
    _editingDeviceName = null;
    _pinController.clear();
  }

  void _initializeDraftFromReport() {
    final name = _reportedTesterName;
    if (name == null) return;
    _nameController.text = name;
    for (final entry in _targets.entries) {
      entry.value.text = entry.key.value(client.report!.identity!);
    }
    _pinController.clear();
    _draftInitialized = true;
    _editingDeviceName = client.deviceName;
  }

  @override
  void dispose() {
    client.removeListener(_handleClientChange);
    for (final node in _pingFocus.values) {
      node.dispose();
    }
    for (final controller in _targets.values) {
      controller.dispose();
    }
    _nameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _resolvePing(DiagnosticTarget target) async {
    final field = _targets[target]!;
    final host = field.text;
    if (!_draftInitialized ||
        !_hasTargets ||
        _pending.containsKey(target) ||
        !DiagnosticTarget.host.valid(host)) {
      return;
    }
    // A second edit can start another lookup for the same hostname.
    final request = Object();
    setState(() => _pending[target] = request);
    final type = target == DiagnosticTarget.ipv4
        ? InternetAddressType.IPv4
        : InternetAddressType.IPv6;
    String? address;
    try {
      final answers = await widget
          .lookup(host, type: type)
          .timeout(const Duration(seconds: 5));
      address = answers.map((ip) => ip.address).where(target.valid).firstOrNull;
    } on SocketException {
      // Treat resolver errors like an empty answer.
    } on PlatformException {
      // The iOS resolver could not complete the request.
    } on TimeoutException {
      // The system resolver may still finish after this deadline.
    }
    if (!mounted || _pending[target] != request) return;
    setState(() {
      _pending.remove(target);
      field.text = address ?? '';
      if (address == null) _failed.add(target);
    });
  }

  Future<void> _save() async {
    if (_saving ||
        _disconnecting ||
        client.otaBusy ||
        _saveWarning ||
        _reportedTesterName == null) {
      return;
    }
    final name = _nameController.text;
    final pin = _pinController.text;
    if (!validTesterName(name) || (pin.isNotEmpty && !validTesterPin(pin))) {
      return;
    }
    setState(() {
      _saving = true;
      _editError = null;
    });
    try {
      final nameChanged = name != _reportedTesterName;
      final savingClient = client;
      for (final entry in _targetChanges.entries) {
        final saved = await savingClient.setDiagnosticTarget(
          entry.key,
          entry.value,
        );
        if (!mounted || savingClient != client) return;
        if (!saved) {
          setState(() {
            _saving = false;
            _editError =
                client.errorMessage ?? 'Could not save ${entry.key.label}.';
          });
          return;
        }
      }
      if (!nameChanged && pin.isEmpty) {
        setState(() => _saving = false);
        return;
      }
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
      if (mounted) {
        setState(() {
          _saving = false;
          _editError = '$error';
        });
      }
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
    final identity = client.report?.identity;
    setState(() {
      _choosingFirmware = true;
      _firmwarePickerError = null;
    });
    try {
      final selection = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['bin'],
      );
      if (!mounted || selection == null) return;
      if (identity == null || !identical(identity, client.report?.identity)) {
        setState(
          () => _firmwarePickerError = 'Tester changed. Choose the file again.',
        );
        return;
      }
      if (selection.extension?.toLowerCase() != 'bin') {
        setState(() => _firmwarePickerError = 'Choose a .bin firmware file.');
        return;
      }
      final path = selection.path;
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
    final mac = client.report?.identity?.ethernetMac;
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
    final changes = _targetChanges;
    final dirty =
        name.isNotEmpty &&
        ((_reportedTesterName != null && name != _reportedTesterName) ||
            pin.isNotEmpty ||
            changes.isNotEmpty);
    final valid = validTesterName(name) && (pin.isEmpty || validTesterPin(pin));
    final validTargets = changes.entries.every((e) => e.key.valid(e.value));
    final canSave =
        valid &&
        !client.otaBusy &&
        validTargets &&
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
              'Retrying for up to 30 minutes.',
              style: dashboardBodyTextStyle(context)
                  .copyWith(color: dashboardMutedColor(context)),
            ),
            DashboardActionButton(
              onPressed: _disconnecting || client.otaBusy ? null : _disconnect,
              child: const Text('Disconnect'),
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
            DashboardDataRow(
              label: 'Board',
              value: dashboardText(client.report?.identity?.boardVersion),
            ),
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
                      dashboardText(client.report?.identity?.firmwareVersion),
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
            if (mac != null && mac.isNotEmpty)
              DashboardDataRow(
                label: 'Ethernet MAC',
                value: mac
                    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
                    .join(':'),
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
                        color: dashboardAmberActionColor(context),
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
            if (_hasTargets) ...[
              const SizedBox(height: 16),
              Text(
                'Diagnostic targets',
                style: dashboardBodyTextStyle(context)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                'Enter IP or domain name (autoresolved) for ping targets',
                style: dashboardBodyTextStyle(context)
                    .copyWith(color: dashboardMutedColor(context)),
              ),
              for (final entry in _targets.entries) ...[
                const SizedBox(height: 8),
                _settingsField(
                  context,
                  entry.key.label,
                  entry.value,
                  key: ValueKey('tester-${entry.key.command}-field'),
                  target: entry.key,
                ),
                if (_targetMessage(entry.key, entry.value.text)
                    case final message?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: dashboardBodyTextStyle(context).copyWith(
                        color: _pending.containsKey(entry.key)
                            ? dashboardMutedColor(context)
                            : dashboardErrorColor(context),
                      ),
                    ),
                  ),
              ],
            ],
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
                            ? dashboardAmberActionColor(context)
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

  String? _targetMessage(DiagnosticTarget target, String text) {
    if (_pending.containsKey(target)) return 'Resolving domain…';
    if (_failed.contains(target)) {
      return 'Could not resolve an ${target == DiagnosticTarget.ipv4 ? "IPv4" : "IPv6"} address. Enter another domain or IP.';
    }
    if (target.valid(text)) return null;
    if (target == DiagnosticTarget.host) {
      return 'Enter a hostname without a URL or port.';
    }
    if (DiagnosticTarget.host.valid(text)) return null;
    return 'Enter a unicast ${target == DiagnosticTarget.ipv4 ? "IPv4" : "IPv6"} address or a domain.';
  }

  Widget _settingsField(
    BuildContext context,
    String label,
    TextEditingController controller, {
    required Key key,
    bool obscure = false,
    DiagnosticTarget? target,
  }) {
    void changed(String _) {
      setState(() {
        _pending.remove(target);
        _failed.remove(target);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: dashboardBodyTextStyle(context)),
        const SizedBox(height: 4),
        dashboardUsesMaterial(context)
            ? material.TextField(
                key: key,
                controller: controller,
                focusNode: _pingFocus[target],
                obscureText: obscure,
                keyboardType: obscure
                    ? TextInputType.number
                    : TextInputType.text,
                enabled: !_saving && !client.otaBusy,
                autocorrect: target == null && !obscure,
                maxLength: target != null
                    ? null
                    : obscure
                    ? 6
                    : 32,
                onChanged: changed,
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
                focusNode: _pingFocus[target],
                obscureText: obscure,
                placeholder: obscure ? '••••••' : null,
                keyboardType: obscure
                    ? TextInputType.number
                    : TextInputType.text,
                enabled: !_saving && !client.otaBusy,
                autocorrect: target == null && !obscure,
                maxLength: target != null
                    ? null
                    : obscure
                    ? 6
                    : 32,
                onChanged: changed,
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
      ],
    );
  }
}
