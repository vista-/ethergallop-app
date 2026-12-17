import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:reactive_ble_platform_interface/reactive_ble_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ethergallop/data/ble/ble_permission_gate.dart';
import 'package:ethergallop/data/ble/ota_protocol.dart';
import 'package:ethergallop/domain/tester_identity.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/capture_store.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';

import 'generated/report.pb.dart' as pb;
import 'report_session.dart';
import 'report_transfer.dart';

part 'capture_transport.dart';
part 'ota_transfer.dart';

const _serviceId = '7B9E4D4E-1A6B-4E81-9A6D-454748000001';
const _reportId = '7B9E4D4E-1A6B-4E81-9A6D-45474800000C';
const _commandId = '7B9E4D4E-1A6B-4E81-9A6D-454748000003';
const _refreshId = '7B9E4D4E-1A6B-4E81-9A6D-45474800000D';
const _captureStatusId = '7B9E4D4E-1A6B-4E81-9A6D-454748000005';
const _captureStreamId = '7B9E4D4E-1A6B-4E81-9A6D-454748000006';
const _lastDeviceKey = 'last_ethergallop_device_id';
const _otaMaxSize = 2 * 1024 * 1024;

/// Shows the current connection step for the selected tester.
final _serviceUuid = Uuid.parse(_serviceId);
final _reportUuid = Uuid.parse(_reportId);
final _commandUuid = Uuid.parse(_commandId);
final _refreshUuid = Uuid.parse(_refreshId);
final _captureStatusUuid = Uuid.parse(_captureStatusId);
final _captureStreamUuid = Uuid.parse(_captureStreamId);
final _otaServiceUuid = Uuid.parse(OtaProtocol.serviceId);
final _otaControlUuid = Uuid.parse(OtaProtocol.controlId);
final _otaDataUuid = Uuid.parse(OtaProtocol.dataId);
final _otaCompressedDataUuid = Uuid.parse(OtaProtocol.compressedDataId);
final _otaStatusUuid = Uuid.parse(OtaProtocol.statusId);

enum DeviceStatus {
  disconnected,
  scanning,
  connecting,
  reconnecting,
  connected,
}

/// Identifies one tester found during a Bluetooth scan.
class DeviceCandidate {
  /// Creates a candidate with the ID that the Bluetooth plugin supplies.
  const DeviceCandidate({
    required this.id,
    required this.name,
    required this.rssi,
  });

  /// Bluetooth ID used to connect to this tester.
  final String id;

  /// Name that the tester advertises.
  final String name;

  /// Received signal strength in dBm.
  final int rssi;
}

/// Gives features one interface for tester commands and live state.
///
/// Implementations notify listeners when visible state changes.
abstract class EtherGallopClient extends ChangeNotifier {
  /// Current tester connection step.
  DeviceStatus get status;

  /// Current Bluetooth adapter state.
  BleStatus get bluetoothStatus;

  /// Last known tester name, if one is available.
  String? get deviceName;

  /// Testers found by the current scan.
  List<DeviceCandidate> get devices;

  /// Latest report from the current connection.
  EtherGallopReport? get report;

  Future<void> refreshReports() async {}

  /// Current client error or connection warning.
  String? get errorMessage;

  /// True while a diagnostics request waits for a result.
  bool get diagnosticsRequested;

  /// Starts Bluetooth status monitoring and restores the saved tester.
  Future<void> initialize();

  /// Starts a scan for testers.
  Future<void> scan();

  /// Stops the current scan.
  Future<void> stopScan();

  /// Connects to [device] and saves its ID after a valid connection.
  Future<void> connect(DeviceCandidate device);

  /// Disconnects from the current tester and clears the saved connection.
  Future<void> disconnect();

  /// Saves a tester name and disconnects after the tester accepts it.
  Future<bool> setName(String name);

  /// Saves a six digit PIN and disconnects after the tester accepts it.
  Future<bool> setPin(String pin);

  /// Saves name and PIN in one command and disconnects after acceptance.
  Future<bool> setNameAndPin(String name, String pin);

  Future<bool> setDiagnosticTarget(DiagnosticTarget target, String value);

  /// Starts network diagnostics on the tester.
  Future<void> runDiagnostics();

  /// Starts one ping request. Returns false when the command cannot start.
  Future<bool> ping(String host);

  /// Starts repeated route probes to [host].
  Future<bool> startMtr(String host);

  /// Stops the current route probe on the tester.
  Future<bool> stopRouteProbe();

  /// Clears the tester's network address.
  Future<bool> flushAddress();

  /// Enables or disables the tester's network link.
  Future<bool> setLinkEnabled(bool enabled);

  /// True while a link or address command is in progress.
  bool get connectivityActionBusy;

  /// True when the tester exposes capture characteristics.
  bool get captureSupported;

  /// True while a capture start or stop command is in progress.
  bool get captureBusy;

  /// Latest capture status, if one has been read.
  CaptureStatus? get captureStatus;

  /// Local capture records in arrival order.
  List<CaptureRecord> get captureRecords;

  /// Changes only when the retained capture is replaced or cleared.
  int get captureEpoch => 0;

  /// Timestamp of the first record added since the last row clear.
  int? get captureFirstTimestampUs;

  /// Current capture error, if one is available.
  String? get captureError;

  /// Count of records removed by the local record limit.
  int get captureEvicted;

  /// Count of incomplete batches that the client discarded.
  int get captureDiscardedBatches;

  /// Count of batches with invalid structure.
  int get captureMalformedBatches;

  /// Count of missing capture batch sequence numbers.
  int get captureBatchGaps;

  /// Count of missing capture record sequence numbers.
  int get captureRecordGaps;

  /// Starts a capture session when the tester supports capture.
  Future<bool> startCapture();

  /// Stops the active capture session.
  Future<bool> stopCapture();

  /// Reads the current capture status from the tester.
  Future<void> refreshCaptureStatus();

  /// Removes local records. Loss counters remain until a new capture starts.
  void clearCaptureRecords();

  /// Whether this connected tester exposes the OTA service.
  bool get otaSupported => false;

  /// Whether an OTA transfer or post-reboot check is active.
  bool get otaBusy => false;

  /// Fraction of file bytes committed to flash.
  double get otaProgress => 0;

  /// Current OTA progress or outcome message.
  String? get otaMessage => null;

  /// Transfers the selected binary, verifies it, and activates it.
  Future<void> startFirmwareUpdate(String path) async {}

  /// Aborts an active transfer and waits until the tester returns to Idle.
  Future<void> cancelFirmwareUpdate() async {}
}

/// Implements tester operations through Bluetooth GATT characteristics.
class EtherGallopBleClient extends EtherGallopClient {
  /// Creates the client with supplied Bluetooth and permission adapters.
  EtherGallopBleClient({
    FlutterReactiveBle? ble,
    BlePermissionGate? permissionGate,
  }) : _ble = ble ?? FlutterReactiveBle(),
       _permissionGate = permissionGate ?? blePermissionGate;

  final FlutterReactiveBle _ble;
  final BlePermissionGate _permissionGate;
  bool _autoReconnectPermissionPending = false;
  DeviceStatus _status = DeviceStatus.disconnected;
  BleStatus _bluetoothStatus = BleStatus.unknown;
  String? _deviceName;
  String? _mtuWarning;
  final Map<String, DeviceCandidate> _devices = {};
  EtherGallopReport? _report;
  String? _errorMessage;
  bool _diagnosticsRequested = false;
  ReportSession? _session;
  final _waiting = <int, ({int address, int run})>{};
  int _intent = 0;
  bool get _ready =>
      _securedGeneration == _connectionGeneration &&
      _status == DeviceStatus.connected;

  bool _connectivityActionBusy = false;

  int _negotiatedAttMtu = 23;
  int _otaCompressedPayloadLimit = 16;
  int _connectionGeneration = 0;

  int? _configuredGeneration;
  int? _securedGeneration;
  String? _activeDeviceId;
  Timer? _diagnosticsTimeoutTimer;

  StreamSubscription<BleStatus>? _statusSubscription;
  StreamSubscription<ConnectionStateUpdate>? _connectionEventsSubscription;
  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  Timer? _scanTimer;
  StreamSubscription<ConnectionStateUpdate>? _connectionSubscription;
  StreamSubscription<CharacteristicValue>? _reportSubscription;
  Timer? _reconnectTimer;
  Timer? _offlineTimer;
  DateTime? _offlineUntil;
  bool _expired = false;

  DateTime? get offlineUntil => _offlineUntil;

  bool get monitoring =>
      _ready ||
      (_status == DeviceStatus.reconnecting &&
          _activeDeviceId != null &&
          _activeDeviceId == _lastDeviceId);

  void _startOfflineWindow() {
    if (_offlineUntil != null) return;
    const limit = Duration(minutes: 30);
    _offlineUntil = DateTime.now().add(limit);
    _offlineTimer = Timer(limit, _expireReconnect);
  }

  void _clearOfflineWindow() {
    _offlineTimer?.cancel();
    _offlineUntil = null;
    _expired = false;
  }

  bool _pastDeadline() {
    if (_offlineUntil == null || DateTime.now().isBefore(_offlineUntil!)) {
      return false;
    }
    _expireReconnect();
    return true;
  }

  void _expireReconnect() {
    _intent++;
    _connectionGeneration++;
    _resetAttempt();
    _expired = true;
    _activeDeviceId = null;
    _status = DeviceStatus.disconnected;
    unawaited(_connectionSubscription?.cancel());
    _connectionSubscription = null;
    _setError('Tester offline for 30 minutes. Automatic reconnect paused.');
  }

  void resumeMonitoring() {
    _pastDeadline();
    if (!_expired) return;
    _expired = false;
    if (_bluetoothStatus == BleStatus.ready) unawaited(_tryAutoReconnect());
  }

  @override
  DeviceStatus get status => _status;

  @override
  BleStatus get bluetoothStatus => _bluetoothStatus;

  @override
  String? get deviceName => _deviceName;

  @override
  List<DeviceCandidate> get devices => List.unmodifiable(_devices.values);

  @override
  EtherGallopReport? get report => _report;

  @override
  String? get errorMessage =>
      _errorMessage ??
      (_report?.unavailable.isNotEmpty == true
          ? 'Some tester results are unavailable.'
          : _mtuWarning);

  @override
  bool get diagnosticsRequested => _diagnosticsRequested;

  @override
  bool get otaSupported => _ota.discovered && _report?.identity != null;
  @override
  bool get otaBusy => _ota.busy;
  @override
  double get otaProgress => _ota.progress;
  @override
  String? get otaMessage => _ota.message;

  @override
  bool get connectivityActionBusy => _connectivityActionBusy;

  @override
  bool get captureSupported => _capture.supported;
  @override
  bool get captureBusy => _capture.busy;
  @override
  CaptureStatus? get captureStatus => _capture.latestStatus;
  @override
  List<CaptureRecord> get captureRecords => _capture.store.records;
  @override
  int get captureEpoch => _capture.store.epoch;
  @override
  int? get captureFirstTimestampUs => _capture.store.firstTimestampUs;
  @override
  String? get captureError => _capture.lastError;
  @override
  int get captureEvicted => _capture.store.evicted;
  @override
  int get captureDiscardedBatches => _capture.store.discardedBatches;
  @override
  int get captureMalformedBatches => _capture.store.malformedBatches;
  @override
  int get captureBatchGaps => _capture.store.batchGaps;
  @override
  int get captureRecordGaps => _capture.store.recordGaps;

  @override
  Future<void> initialize() async {
    _trace('initialize: subscribing to connection events');
    _connectionEventsSubscription = _ble.connectedDeviceStream.listen(
      (update) {
        _trace('connection event-channel update: ${update.connectionState}');
      },
      onError: (Object error) {
        _trace('connection event-channel error: $error');
      },
    );
    _statusSubscription = _ble.statusStream.listen((status) {
      final previous = _bluetoothStatus;
      _bluetoothStatus = status;
      if (status == BleStatus.ready) {
        if (_status == DeviceStatus.reconnecting &&
            previous == BleStatus.poweredOff &&
            _activeDeviceId != null) {
          unawaited(
            _retryConnection(_activeDeviceId!, _deviceName ?? 'EtherGallop'),
          );
        } else {
          unawaited(_tryAutoReconnect());
        }
      } else if (status == BleStatus.poweredOff ||
          status == BleStatus.unauthorized ||
          status == BleStatus.unsupported) {
        _errorMessage = _bluetoothStatusMessage(status);
        _intent++;
        if (_status == DeviceStatus.scanning) {
          unawaited(stopScan());
        } else if (_activeDeviceId case final id?
            when _status == DeviceStatus.connected ||
                _status == DeviceStatus.connecting ||
                _status == DeviceStatus.reconnecting) {
          _connectionLost(
            _deviceName ?? 'EtherGallop',
            id,
            null,
            disconnected: true,
          );
          unawaited(_connectionSubscription?.cancel());
          _errorMessage = _bluetoothStatusMessage(status);
        }
        if (status == BleStatus.unauthorized ||
            status == BleStatus.unsupported) {
          _reconnectTimer?.cancel();
          _reconnectTimer = null;
          if (_status == DeviceStatus.reconnecting) {
            _status = DeviceStatus.disconnected;
          }
        }
      }
      notifyListeners();
    }, onError: (Object error) => _setError('Bluetooth status error: $error'));

    try {
      final preferences = await SharedPreferences.getInstance();
      if (_disposed || _intent != 0) return;
      _lastDeviceId = preferences.getString(_lastDeviceKey);
      if (_bluetoothStatus == BleStatus.ready) {
        await _tryAutoReconnect();
      }
    } catch (error) {
      if (_disposed || _intent != 0) return;
      _setError('Could not load the saved tester: $error');
    }
  }

  String? _lastDeviceId;
  bool _identityDisconnectPending = false;
  bool _identityDisconnectObserved = false;
  String? _identityDisconnectMessage;

  Future<void> _tryAutoReconnect() async {
    if (_expired ||
        _autoReconnectPermissionPending ||
        _status != DeviceStatus.disconnected ||
        _lastDeviceId == null) {
      return;
    }
    final intent = _intent;
    _autoReconnectPermissionPending = true;
    try {
      if (!await _ensureConnectPermission() || intent != _intent) return;
      if (_bluetoothStatus != BleStatus.ready ||
          _status != DeviceStatus.disconnected ||
          _lastDeviceId == null) {
        return;
      }
      await _connect(
        _lastDeviceId!,
        _deviceName ?? 'EtherGallop',
        reconnecting: true,
      );
    } finally {
      _autoReconnectPermissionPending = false;
    }
  }

  Future<bool> _ensureConnectPermission() async {
    final intent = _intent;
    try {
      if (await _permissionGate.ensureConnectPermission()) return true;
    } catch (error) {
      if (intent != _intent) return false;
      _setError('Could not check Bluetooth permission: $error');
      return false;
    }
    if (intent != _intent) return false;
    _setError('Bluetooth access is denied. Allow access and try again.');
    return false;
  }

  Future<bool> _ensureScanPermission() async {
    final intent = _intent;
    try {
      if (await _permissionGate.ensureScanPermission()) return true;
    } catch (error) {
      if (intent != _intent) return false;
      _setError('Could not check Bluetooth permission: $error');
      return false;
    }
    if (intent != _intent) return false;
    _setError('Bluetooth scan access is denied. Allow access and try again.');
    return false;
  }

  @override
  Future<void> scan() async {
    if (otaBusy) return;
    final intent = ++_intent;
    if (!await _ensureScanPermission() || intent != _intent) return;
    final generation = ++_connectionGeneration;
    _resetAttempt();
    await _scanSubscription?.cancel();
    if (generation != _connectionGeneration) return;
    await _connectionSubscription?.cancel();
    if (generation != _connectionGeneration) return;
    _activeDeviceId = null;
    _deviceName = null;
    _report = null;
    _devices.clear();
    _errorMessage = null;
    _status = DeviceStatus.scanning;
    notifyListeners();
    _scanTimer = Timer(const Duration(seconds: 15), () {
      unawaited(stopScan());
      if (_devices.isEmpty) {
        _setError('No EtherGallop tester found. Try scanning again.');
      }
    });

    _scanSubscription = _ble
        .scanForDevices(
          withServices: [_serviceUuid],
          scanMode: ScanMode.lowLatency,
        )
        .listen(
          (device) {
            if (generation != _connectionGeneration) return;
            _devices[device.id] = DeviceCandidate(
              id: device.id,
              name: device.name,
              rssi: device.rssi,
            );
            notifyListeners();
          },
          onError: (Object error) {
            if (generation != _connectionGeneration) return;
            _scanTimer?.cancel();
            _status = DeviceStatus.disconnected;
            _setError('Bluetooth scan failed: $error');
          },
          onDone: () {
            if (generation == _connectionGeneration &&
                _status == DeviceStatus.scanning) {
              _scanTimer?.cancel();
              _status = DeviceStatus.disconnected;
              notifyListeners();
            }
          },
        );
  }

  @override
  Future<void> stopScan() async {
    final intent = ++_intent;
    _scanTimer?.cancel();
    _scanTimer = null;
    await _scanSubscription?.cancel();
    if (intent != _intent) return;
    _scanSubscription = null;
    if (_status == DeviceStatus.scanning) {
      _connectionGeneration++;
      _status = DeviceStatus.disconnected;
      notifyListeners();
    }
  }

  @override
  Future<void> connect(DeviceCandidate device) async {
    if (otaBusy) return;
    final intent = ++_intent;
    if (!await _ensureConnectPermission() || intent != _intent) return;
    _clearOfflineWindow();
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _identityDisconnectPending = false;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = null;

    _scanTimer?.cancel();
    await _scanSubscription?.cancel();
    if (intent != _intent) return;
    _scanSubscription = null;
    _devices.clear();
    if (intent == _intent) await _connect(device.id, device.name);
  }

  Future<void> _connect(
    String id,
    String name, {
    bool reconnecting = false,
  }) async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _identityDisconnectPending = false;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = null;
    final generation = ++_connectionGeneration;
    _cleanupDisconnectedConnection();
    _capture.store.connectDevice(id);
    await _connectionSubscription?.cancel();
    if (generation != _connectionGeneration) return;
    _activeDeviceId = id;

    _deviceName = name;
    _status = reconnecting
        ? DeviceStatus.reconnecting
        : DeviceStatus.connecting;
    if (reconnecting) _startOfflineWindow();
    _report = null;
    _errorMessage = null;

    notifyListeners();

    _connectionSubscription = _ble
        .connectToDevice(
          id: id,
          servicesWithCharacteristicsToDiscover: {
            _serviceUuid: [
              _reportUuid,
              _commandUuid,
              _refreshUuid,
              _captureStatusUuid,
              _captureStreamUuid,
            ],
            _otaServiceUuid: [
              _otaControlUuid,
              _otaDataUuid,
              _otaStatusUuid,
              _otaCompressedDataUuid,
            ],
          },
          connectionTimeout: monitoring ? null : const Duration(seconds: 20),
        )
        .listen(
          (update) {
            if (generation != _connectionGeneration || _pastDeadline()) return;
            _trace('connect[$generation]: ${update.connectionState}');
            if (update.connectionState == DeviceConnectionState.connected) {
              _reconnectTimer?.cancel();
              _reconnectTimer = null;
              if (_configuredGeneration != generation) {
                _configuredGeneration = generation;
                unawaited(_configureConnection(id, generation));
              }
              notifyListeners();
            } else if (update.connectionState ==
                DeviceConnectionState.disconnected) {
              _connectionLost(name, id, update.failure, disconnected: true);
            }
          },
          onError: (Object error) {
            if (generation == _connectionGeneration) {
              _connectionLost(name, id, error);
            }
          },
        );
  }

  void _connectionLost(
    String name,
    String id,
    Object? failure, {
    bool disconnected = false,
  }) {
    final wasReady = _ready;
    if (!_identityDisconnectPending) _connectionGeneration++;
    _cleanupDisconnectedConnection();
    if (_identityDisconnectPending) {
      _identityDisconnectPending = false;
      _identityDisconnectObserved = true;
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      _status = DeviceStatus.disconnected;
      _activeDeviceId = null;
      _errorMessage = _identityDisconnectMessage;
      notifyListeners();
      return;
    }
    _errorMessage = failure == null
        ? 'Disconnected from $name. Retrying automatically.'
        : _connectionFailureMessage(name, failure, disconnected: disconnected);
    _scheduleReconnect(id, name, immediate: wasReady && !otaBusy);
  }

  void _resetAttempt() {
    _clearOfflineWindow();
    _identityDisconnectPending = false;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = null;
    _scanTimer?.cancel();
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupDisconnectedConnection();
  }

  void _cleanupDisconnectedConnection() {
    _securedGeneration = null;
    _connectivityActionBusy = false;
    _session?.dispose();
    _session = null;
    _report = null;
    _finishDiagnosticsRequest();
    unawaited(_reportSubscription?.cancel());
    _reportSubscription = null;
    _capture.reset();
    _ota.reset();
  }

  @override
  Future<void> disconnect() async {
    if (otaBusy) return;
    _clearOfflineWindow();
    final intent = ++_intent;
    _identityDisconnectPending = false;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = null;
    _securedGeneration = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _connectionGeneration++;
    _activeDeviceId = null;
    _status = DeviceStatus.disconnected;
    _report = null;
    _cleanupDisconnectedConnection();

    await _connectionSubscription?.cancel();
    if (intent != _intent) return;
    _connectionSubscription = null;
    await _clearSavedDeviceId();
    notifyListeners();
  }

  @override
  Future<bool> setDiagnosticTarget(DiagnosticTarget target, String value) {
    final identity = report?.identity;
    if (otaBusy ||
        _identityDisconnectPending ||
        identity == null ||
        target.value(identity).isEmpty ||
        !target.valid(value)) {
      _setError(
        'Cannot update ${target.label}. Check the value and tester status.',
      );
      return Future.value(false);
    }
    return _command(
      '${target.command} $value',
      'update ${target.label}',
      expect: 2,
    );
  }

  @override
  Future<bool> setName(String name) {
    if (!validTesterName(name)) {
      _setError(
        'Name must be 1–31 UTF-8 bytes and contain no control characters.',
      );
      return Future.value(false);
    }
    return _writeIdentityCommand('set_name $name', clearSavedDevice: false);
  }

  @override
  Future<bool> setPin(String pin) {
    if (!validTesterPin(pin)) {
      _setError('PIN must contain exactly six digits (0–9).');
      return Future.value(false);
    }
    return _writeIdentityCommand('set_pin $pin', clearSavedDevice: true);
  }

  @override
  Future<bool> setNameAndPin(String name, String pin) {
    if (!validTesterName(name)) {
      _setError(
        'Name must be 1–31 UTF-8 bytes and contain no control characters.',
      );
      return Future.value(false);
    }
    if (!validTesterPin(pin)) {
      _setError('PIN must contain exactly six digits (0–9).');
      return Future.value(false);
    }
    return _writeIdentityCommand(
      'set_name_pin $name $pin',
      clearSavedDevice: true,
    );
  }

  Future<bool> _writeIdentityCommand(
    String command, {
    required bool clearSavedDevice,
  }) async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected ||
        _identityDisconnectPending ||
        otaBusy ||
        _report?.identity == null ||
        id == null ||
        _securedGeneration != generation) {
      _setError(
        'Connect and authenticate with a tester before changing its identity.',
      );
      return false;
    }
    final bytes = utf8.encode(command);
    if (bytes.length > _negotiatedAttMtu - 3) {
      _setError(
        'Identity command needs ${bytes.length + 3} ATT MTU bytes; '
        'negotiated MTU is $_negotiatedAttMtu.',
      );
      return false;
    }
    _identityDisconnectPending = true;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = clearSavedDevice
        ? 'Tester identity updated. Reconnect and pair with the new PIN.'
        : 'Tester name updated. Reconnect and authenticate.';
    try {
      await _ble.writeCharacteristicWithResponse(
        QualifiedCharacteristic(
          deviceId: id,
          serviceId: _serviceUuid,
          characteristicId: _commandUuid,
        ),
        value: bytes,
      );
      if (generation != _connectionGeneration) return false;
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      if (clearSavedDevice) await _clearSavedDeviceId();
      if (generation != _connectionGeneration) return false;
      _errorMessage = _identityDisconnectMessage;
      notifyListeners();
      return true;
    } catch (error) {
      if (generation == _connectionGeneration && _identityDisconnectObserved) {
        _errorMessage = 'Could not confirm identity update; reconnect and check the tester.';
        notifyListeners();
        return false;
      }
      if (generation != _connectionGeneration) return false;
      _identityDisconnectPending = false;
      _identityDisconnectMessage = null;
      _setError('Could not update tester identity. Reconnect and try again.');
      return false;
    }
  }

  Future<void> _clearSavedDeviceId() async {
    _lastDeviceId = null;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.remove(_lastDeviceKey)) {
        throw StateError('Remove failed');
      }
    } catch (error) {
      _setError('Could not clear the saved tester: $error');
    }
  }

  void _scheduleReconnect(String id, String name, {bool immediate = false}) {
    if (_activeDeviceId != id || _status == DeviceStatus.scanning) {
      return;
    }
    if (_bluetoothStatus == BleStatus.unauthorized ||
        _bluetoothStatus == BleStatus.unsupported) {
      _clearOfflineWindow();
      _status = DeviceStatus.disconnected;
      _errorMessage = _bluetoothStatusMessage(_bluetoothStatus);
      notifyListeners();
      return;
    }
    _status = DeviceStatus.reconnecting;
    _startOfflineWindow();
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (_bluetoothStatus == BleStatus.poweredOff) {
      notifyListeners();
      return;
    }
    _reconnectTimer = Timer(
      immediate ? Duration.zero : const Duration(seconds: 5),
      () {
        _reconnectTimer = null;
        if (_activeDeviceId != id || _status != DeviceStatus.reconnecting) {
          return;
        }
        if (_bluetoothStatus != BleStatus.ready) {
          _scheduleReconnect(id, name);
          return;
        }
        unawaited(_retryConnection(id, name));
      },
    );
    notifyListeners();
  }

  Future<void> _retryConnection(String id, String name) async {
    if (_pastDeadline()) return;
    final intent = _intent;
    final allowed = await _ensureConnectPermission();
    if (intent != _intent) return;
    if (!allowed) {
      _clearOfflineWindow();
      _status = DeviceStatus.disconnected;
      notifyListeners();
      return;
    }
    if (_activeDeviceId != id ||
        _status != DeviceStatus.reconnecting ||
        _bluetoothStatus != BleStatus.ready ||
        _pastDeadline()) {
      return;
    }
    await _connect(id, name, reconnecting: true);
  }

  Future<void> _configureConnection(String id, int generation) async {
    _trace('configure[$generation]: discovering services');
    try {
      try {
        final mtu = await _ble.requestMtu(deviceId: id, mtu: 517);
        if (generation != _connectionGeneration) return;
        final darwin = Platform.isIOS || Platform.isMacOS;
        if (mtu < (darwin ? 20 : 23)) {
          throw StateError('The tester negotiated an invalid ATT MTU: $mtu.');
        }
        _negotiatedAttMtu = mtu;
        // Darwin reports the maximum write value length, Android the ATT MTU.
        final overhead = darwin ? 4 : 7;
        if (overhead == 4) _negotiatedAttMtu += 3;
        _otaCompressedPayloadLimit = (mtu - overhead).clamp(1, 491);
        _mtuWarning = null;
      } catch (error) {
        if (generation != _connectionGeneration) return;
        _negotiatedAttMtu = 23;
        _otaCompressedPayloadLimit = 16;
        _mtuWarning =
            'Could not negotiate ATT MTU; long destination names may not fit: $error';
      }

      // The replacement Service API hides instance IDs required to match notifications.
      // ignore: deprecated_member_use
      final services = await _ble.discoverServices(id);
      if (generation != _connectionGeneration) return;
      final service = services
          .where((s) => s.serviceId == _serviceUuid)
          .singleOrNull;
      DiscoveredCharacteristic? find(Uuid id) => service?.characteristics
          .where((c) => c.characteristicId == id)
          .singleOrNull;
      final report = find(_reportUuid);
      if (service == null ||
          report == null ||
          !report.isNotifiable ||
          find(_refreshUuid)?.isWritableWithResponse != true ||
          find(_commandUuid)?.isWritableWithResponse != true) {
        await _connectionSubscription?.cancel();
        if (generation != _connectionGeneration) return;
        _status = DeviceStatus.disconnected;
        _activeDeviceId = null;
        _clearOfflineWindow();
        _setError(
          'Incompatible tester firmware. Use the matching app and Report v3 firmware.',
        );
        return;
      }
      final instance = CharacteristicInstance(
        deviceId: id,
        serviceId: service.serviceId,
        serviceInstanceId: service.serviceInstanceId,
        characteristicId: _reportUuid,
        characteristicInstanceId: report.characteristicInstanceId,
      );
      final refresh = QualifiedCharacteristic(
        deviceId: id,
        serviceId: _serviceUuid,
        characteristicId: _refreshUuid,
      );
      Future<void> request(int section) async {
        if (generation != _connectionGeneration || _activeDeviceId != id) {
          return;
        }
        await _ble
            .writeCharacteristicWithResponse(
              refresh,
              value: refreshRequest(section),
            )
            .timeout(const Duration(seconds: 15));
      }

      // Notifications can arrive before the protected write completes.
      EtherGallopReport? early;
      final session = ReportSession(
        maxValueLength: _negotiatedAttMtu - 3,
        refresh: request,
        publish: (next) {
          if (generation != _connectionGeneration) return;
          if (!_ready) {
            early = next;
            return;
          }
          _publish(next);
        },
      );
      _session = session;
      void failed(Object error) {
        if (generation != _connectionGeneration || _session != session) return;
        _connectionGeneration++;
        _cleanupDisconnectedConnection();
        _errorMessage =
            'Could not receive tester reports: $error. Retrying automatically.';
        _scheduleReconnect(id, _deviceName ?? 'EtherGallop');
      }

      _reportSubscription = _ble.characteristicValueStream
          .where((v) => v.characteristic == instance)
          .listen((update) {
            if (_session != session) return;
            final List<int> bytes;
            try {
              bytes = update.result.dematerialize();
            } catch (error) {
              failed(error);
              return;
            }
            session.receive(bytes);
          }, onError: failed);
      await ReactiveBlePlatform.instance
          .subscribeToNotifications(instance)
          .first
          .timeout(const Duration(seconds: 15));
      if (_session != session) return;
      // Some platforms restore the CCCD before pairing completes.
      try {
        await request(0);
      } on Exception {
        if (_session != session) return;
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (_session != session) return;
        await request(0);
      }
      if (_session != session) return;
      session.expectMissing();
      if (_pastDeadline()) return;
      _clearOfflineWindow();
      _securedGeneration = generation;
      _status = DeviceStatus.connected;
      if (early != null) {
        _publish(early!);
      } else {
        notifyListeners();
      }
      await _saveDeviceId(id, generation);
      if (_session != session) return;
      await _ota.configure(id, generation, services);
      if (_session != session) return;
      await _capture.configure(id, generation, service);
    } catch (error) {
      if (generation != _connectionGeneration) return;
      _connectionGeneration++;
      _cleanupDisconnectedConnection();
      _errorMessage =
          'Could not secure the connection or enable tester reports. Check pairing and retry. $error';
      _scheduleReconnect(id, _deviceName ?? 'EtherGallop');
    }
  }

  @override
  Future<void> refreshReports() async {
    final id = _activeDeviceId;
    if (!_ready || id == null) return;
    final gen = _connectionGeneration;
    _session?.expectAll();
    try {
      await _session!.refresh(0);
    } catch (e) {
      if (gen == _connectionGeneration) {
        _connectionGeneration++;
        _cleanupDisconnectedConnection();
        _errorMessage = 'Could not refresh tester reports: $e';
        _scheduleReconnect(id, _deviceName ?? 'EtherGallop');
      }
    }
  }

  Future<void> _saveDeviceId(String id, int generation) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (generation != _connectionGeneration) return;
      if (!await preferences.setString(_lastDeviceKey, id)) {
        throw StateError('Save failed');
      }
      if (generation == _connectionGeneration) {
        _lastDeviceId = id;
      }
    } catch (error) {
      if (generation == _connectionGeneration) {
        _setError('Connected, but could not remember this tester: $error');
      }
    }
  }

  bool _disposed = false;
  late final _OtaTransfer _ota = _OtaTransfer(this);
  late final _CaptureTransport _capture = _CaptureTransport(this);
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  Future<void> startFirmwareUpdate(String path) =>
      _ota.startFirmwareUpdate(path);
  @override
  Future<void> cancelFirmwareUpdate() => _ota.cancelFirmwareUpdate();
  @override
  Future<bool> startCapture() => _capture.startCapture();
  @override
  Future<bool> stopCapture() => _capture.stopCapture();
  @override
  Future<void> refreshCaptureStatus() => _capture.refreshCaptureStatus();
  @override
  void clearCaptureRecords() => _capture.clearCaptureRecords();

  @override
  Future<void> runDiagnostics() async {
    final r = _report;
    if (!_ready || _diagnosticsRequested || r == null || !r.canRunDiagnostics) {
      return;
    }
    if (r.ipv4Configured) {
      _waiting[3] = (
        address: r.connection!.ipv4.addressId,
        run: r.ipv4?.runId ?? 0,
      );
    }
    if (r.ipv6Configured) {
      _waiting[4] = (
        address: r.connection!.ipv6.addressId,
        run: r.ipv6?.runId ?? 0,
      );
    }
    for (final key in _waiting.keys) {
      _session?.expectUpdate(key, changed: true);
    }
    _diagnosticsRequested = true;
    final timeout = Timer(const Duration(seconds: 60), () {
      _finishDiagnosticsRequest();
      _setError('Diagnostic progress unavailable. Check the tester and retry.');
    });
    _diagnosticsTimeoutTimer = timeout;
    notifyListeners();
    if (!await _command('netdiag', 'start diagnostics') &&
        _diagnosticsTimeoutTimer == timeout) {
      for (final id in _waiting.keys) {
        _session?.cancelExpectation(id);
      }
      _finishDiagnosticsRequest();
      _changed();
    }
  }

  void _publish(EtherGallopReport next) {
    _report = next;
    if (next.identity != null) _deviceName = next.identity!.deviceName;
    _waiting.removeWhere((key, previous) {
      final family = key == 3 ? next.ipv4 : next.ipv6;
      final address = key == 3
          ? next.connection?.ipv4.addressId
          : next.connection?.ipv6.addressId;
      return next.unavailable.contains(key) ||
          address != previous.address ||
          (family != null &&
              family.runId != previous.run &&
              family.state == pb.Family_State.COMPLETE);
    });
    if (_waiting.isEmpty) _finishDiagnosticsRequest();
    notifyListeners();
  }

  @override
  Future<bool> ping(String host) =>
      _writeRouteProbeCommand('ping $host 64', host);

  @override
  Future<bool> startMtr(String host) =>
      _writeRouteProbeCommand('mtr $host', host);

  @override
  Future<bool> stopRouteProbe() => _command('stop', 'stop MTR', expect: 7);

  @override
  Future<bool> flushAddress() =>
      _writeConnectivityCommand('dhcp_flush', 'flush the address');

  @override
  Future<bool> setLinkEnabled(bool enabled) => _writeConnectivityCommand(
    'link_set ${enabled ? 1 : 0}',
    '${enabled ? 'enable' : 'disable'} the link',
  );

  Future<bool> _writeConnectivityCommand(String command, String action) async {
    if (_connectivityActionBusy) return false;
    final generation = _connectionGeneration;
    _connectivityActionBusy = true;
    _changed();
    try {
      return await _command(command, action, expect: 1);
    } finally {
      if (generation == _connectionGeneration) {
        _connectivityActionBusy = false;
        _changed();
      }
    }
  }

  Future<bool> _writeRouteProbeCommand(String command, String host) async {
    if (!_validRouteProbeHost(host)) {
      _setError('Enter an IP address or DNS hostname (up to 253 characters).');
      return false;
    }
    if (_report?.routeProbeActive == true) {
      _setError('A route probe is already active on the tester.');
      return false;
    }
    return _command(command, 'start route probe for $host', expect: 7);
  }

  Future<bool> _command(String command, String action, {int? expect}) async {
    final generation = _connectionGeneration;
    final id = _activeDeviceId;
    if (!_ready || id == null) {
      _setError('Connect to a tester before attempting to $action.');
      return false;
    }
    final bytes = utf8.encode(command);
    if (bytes.length > _negotiatedAttMtu - 3 || bytes.length > 264) {
      _setError('Command is too long for the negotiated BLE MTU.');
      return false;
    }
    if (expect != null) _session?.expectUpdate(expect, changed: expect == 7);
    try {
      await _ble
          .writeCharacteristicWithResponse(
            QualifiedCharacteristic(
              deviceId: id,
              serviceId: _serviceUuid,
              characteristicId: _commandUuid,
            ),
            value: bytes,
          )
          .timeout(const Duration(seconds: 10));
      if (generation != _connectionGeneration || !_ready) return false;
      _errorMessage = null;
      _changed();
      return true;
    } catch (error) {
      if (generation == _connectionGeneration) {
        if (expect != null) _session?.cancelExpectation(expect);
        _setError('Could not $action: $error');
      }
      return false;
    }
  }

  bool _validRouteProbeHost(String host) {
    if (host.isEmpty || host.length > 253) return false;
    if (InternetAddress.tryParse(host) != null) return true;
    return validHostLabels(
      host.endsWith('.') ? host.substring(0, host.length - 1) : host,
    );
  }

  void _finishDiagnosticsRequest() {
    _diagnosticsRequested = false;
    _diagnosticsTimeoutTimer?.cancel();
    _diagnosticsTimeoutTimer = null;
    _waiting.clear();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _trace(String message) {
    if (kDebugMode) debugPrint('[EG-BLE-TRACE] $message');
  }

  String _connectionFailureMessage(
    String name,
    Object error, {
    bool disconnected = false,
  }) {
    final message = error.toString().toLowerCase();
    if (message.contains('timeout') || message.contains('timed out')) {
      return 'Connection to $name timed out. Keep the tester nearby and powered on; retrying automatically.';
    }
    return disconnected
        ? 'Connection to $name was lost. Move the tester nearby; retrying automatically.'
        : 'Could not connect to $name. Make sure the tester is nearby and powered on; retrying automatically.';
  }

  String _bluetoothStatusMessage(BleStatus status) => switch (status) {
    BleStatus.poweredOff => 'Turn on Bluetooth to connect to EtherGallop.',
    BleStatus.unauthorized =>
      'Allow Bluetooth access to connect to EtherGallop.',
    BleStatus.unsupported => 'This device does not support Bluetooth LE.',
    BleStatus.locationServicesDisabled =>
      'Turn on Location Services to scan for EtherGallop.',
    _ => 'Bluetooth is not ready.',
  };

  @override
  void dispose() {
    _connectionGeneration++;
    _intent++;
    _disposed = true;
    _resetAttempt();
    unawaited(_statusSubscription?.cancel());
    unawaited(_connectionEventsSubscription?.cancel());
    unawaited(_scanSubscription?.cancel());
    unawaited(_connectionSubscription?.cancel());
    super.dispose();
  }
}
