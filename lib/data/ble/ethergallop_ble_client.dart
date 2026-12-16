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
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/capture_store.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/data/ble/report_transfer.dart';
import 'package:ethergallop/data/ble/ota_protocol.dart';

const _serviceId = '7B9E4D4E-1A6B-4E81-9A6D-454748000001';
const _reportId = '7B9E4D4E-1A6B-4E81-9A6D-454748000002';
const _commandId = '7B9E4D4E-1A6B-4E81-9A6D-454748000003';
const _reportControlId = '7B9E4D4E-1A6B-4E81-9A6D-454748000004';
const _captureStatusId = '7B9E4D4E-1A6B-4E81-9A6D-454748000005';
const _captureStreamId = '7B9E4D4E-1A6B-4E81-9A6D-454748000006';
const _lastDeviceKey = 'last_ethergallop_device_id';
const _otaMaxSize = 2 * 1024 * 1024;

/// Shows the current connection step for the selected tester.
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

  /// Number of complete reports accepted in the current client lifetime.
  int get reportRefreshGeneration => 0;

  /// Number of scheduled report refreshes that failed.
  int get reportRefreshFailureGeneration => 0;

  /// Whether the latest accepted report completed a scheduled refresh.
  bool get lastReportWasScheduledRefresh => false;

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

enum _DiagnosticFamily { ipv4, ipv6 }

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
  bool _captureSupported = false;
  bool _captureBusy = false;
  bool _captureStopping = false;
  bool _captureNotificationsReady = false;
  bool _captureAwaitingStartStatus = false;
  CaptureStatus? _captureStatus;
  String? _captureError;
  final CaptureStore _captureStore = CaptureStore();
  final List<({int sessionId, CaptureRecord record})>
  _captureProvisionalRecords = [];
  int _captureOperation = 0;
  Timer? _captureNotifyTimer;
  Timer? _captureSettlingTimer;
  Timer? _captureExpiryTimer;
  bool _fetchingReport = false;
  bool _snapshotReadInProgress = false;
  bool _refreshingReportSnapshot = false;
  Timer? _reportRefreshTimer;
  int _reportRefreshGeneration = 0;
  int _reportRefreshFailureGeneration = 0;
  bool _lastReportWasScheduledRefresh = false;
  bool _scheduledRefreshFailureRecorded = false;
  bool _scheduledRefreshSucceeded = false;
  int? _scheduledRefreshStartRevision;
  List<int>? _deferredReportValue;
  bool _connectivityActionBusy = false;
  bool _reportNotificationsReady = false;
  bool _reportSnapshotReady = false;
  int _negotiatedAttMtu = 23;
  int _otaCompressedPayloadLimit = 16;
  int _connectionGeneration = 0;
  int? _sessionReportRevision;
  int? _configuredGeneration;
  int? _securedGeneration;
  String? _activeDeviceId;
  int? _revisionBeforeCommand;
  String? _netdiagBeforeCommand;
  Timer? _diagnosticsTimeoutTimer;
  bool? _reportedDiagnosticsReady;
  final Map<_DiagnosticFamily, String?> _diagnosticsBeforeCommand = {};
  bool _otaDiscovered = false;
  bool _otaBusy = false;
  final Stopwatch _otaPhaseClock = Stopwatch();
  double _otaProgress = 0;
  String? _otaMessage;
  QualifiedCharacteristic? _otaControl;
  QualifiedCharacteristic? _otaData;
  QualifiedCharacteristic? _otaCompressedData;
  QualifiedCharacteristic? _otaStatusCharacteristic;
  OtaStatus? _otaStatus;
  String? _otaDeviceId;
  String? _otaPath;
  int? _otaBoardId;
  int? _otaSize;
  List<int>? _otaDigest;
  Uint8List? _otaEncodedImage;
  String? _firmwareVersionBeforeUpdate;
  bool _otaActivated = false;
  bool _otaReceiving = false;
  bool _otaActivationOutcomeUnknown = false;
  int? _otaGenerationBeforeActivation;
  String? _boardVersionBeforeUpdate;
  bool _otaCancelRequested = false;
  Completer<void>? _otaOperationStopped;

  StreamSubscription<BleStatus>? _statusSubscription;
  StreamSubscription<ConnectionStateUpdate>? _connectionEventsSubscription;
  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  Timer? _scanTimer;
  StreamSubscription<ConnectionStateUpdate>? _connectionSubscription;
  StreamSubscription<CharacteristicValue>? _reportSubscription;
  StreamSubscription<CharacteristicValue>? _captureSubscription;
  Timer? _reconnectTimer;
  final StreamController<ReportChunkFrame> _chunkFrames =
      StreamController<ReportChunkFrame>.broadcast();

  static final _serviceUuid = Uuid.parse(_serviceId);
  static final _reportUuid = Uuid.parse(_reportId);
  static final _commandUuid = Uuid.parse(_commandId);
  static final _reportControlUuid = Uuid.parse(_reportControlId);
  static final _captureStatusUuid = Uuid.parse(_captureStatusId);
  static final _captureStreamUuid = Uuid.parse(_captureStreamId);
  static final _otaServiceUuid = Uuid.parse(OtaProtocol.serviceId);
  static final _otaControlUuid = Uuid.parse(OtaProtocol.controlId);
  static final _otaDataUuid = Uuid.parse(OtaProtocol.dataId);
  static final _otaCompressedDataUuid = Uuid.parse(
    OtaProtocol.compressedDataId,
  );
  static final _otaStatusUuid = Uuid.parse(OtaProtocol.statusId);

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
  int get reportRefreshGeneration => _reportRefreshGeneration;

  @override
  int get reportRefreshFailureGeneration => _reportRefreshFailureGeneration;

  @override
  bool get lastReportWasScheduledRefresh => _lastReportWasScheduledRefresh;

  @override
  String? get errorMessage => _errorMessage ?? _mtuWarning;

  @override
  bool get diagnosticsRequested => _diagnosticsRequested;

  @override
  bool get otaSupported => _otaDiscovered && _report != null;
  @override
  bool get otaBusy => _otaBusy;
  @override
  double get otaProgress => _otaProgress;
  @override
  String? get otaMessage => _otaMessage;

  @override
  bool get connectivityActionBusy => _connectivityActionBusy;

  @override
  bool get captureSupported => _captureSupported;
  @override
  bool get captureBusy => _captureBusy;
  @override
  CaptureStatus? get captureStatus => _captureStatus;
  @override
  List<CaptureRecord> get captureRecords => _captureStore.records;
  @override
  int? get captureFirstTimestampUs => _captureStore.firstTimestampUs;
  @override
  String? get captureError => _captureError;
  @override
  int get captureEvicted => _captureStore.evicted;
  @override
  int get captureDiscardedBatches => _captureStore.discardedBatches;
  @override
  int get captureMalformedBatches => _captureStore.malformedBatches;
  @override
  int get captureBatchGaps => _captureStore.batchGaps;
  @override
  int get captureRecordGaps => _captureStore.recordGaps;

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
      _bluetoothStatus = status;
      if (status == BleStatus.ready) {
        unawaited(_tryAutoReconnect());
      } else if (status == BleStatus.poweredOff ||
          status == BleStatus.unauthorized ||
          status == BleStatus.unsupported) {
        _errorMessage = _bluetoothStatusMessage(status);
        if (status == BleStatus.unauthorized) {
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
      _lastDeviceId = preferences.getString(_lastDeviceKey);
      if (_bluetoothStatus == BleStatus.ready) {
        await _tryAutoReconnect();
      }
    } catch (error) {
      _setError('Could not load the saved tester: $error');
    }
  }

  String? _lastDeviceId;
  bool _identityDisconnectPending = false;
  bool _identityDisconnectObserved = false;
  String? _identityDisconnectMessage;

  Future<void> _tryAutoReconnect() async {
    if (_autoReconnectPermissionPending ||
        _status != DeviceStatus.disconnected ||
        _lastDeviceId == null) {
      return;
    }
    _autoReconnectPermissionPending = true;
    try {
      if (!await _ensureConnectPermission()) return;
      if (_status != DeviceStatus.disconnected || _lastDeviceId == null) return;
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
    try {
      if (await _permissionGate.ensureConnectPermission()) return true;
    } catch (error) {
      _setError('Could not check Bluetooth permission: $error');
      return false;
    }
    _setError('Bluetooth access is denied. Allow access and try again.');
    return false;
  }

  Future<bool> _ensureScanPermission() async {
    try {
      if (await _permissionGate.ensureScanPermission()) return true;
    } catch (error) {
      _setError('Could not check Bluetooth permission: $error');
      return false;
    }
    _setError('Bluetooth scan access is denied. Allow access and try again.');
    return false;
  }

  @override
  Future<void> scan() async {
    if (!await _ensureScanPermission()) return;
    _connectionGeneration++;
    _identityDisconnectPending = false;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = null;
    _securedGeneration = null;
    _reportRefreshTimer?.cancel();
    _reportRefreshTimer = null;
    _refreshingReportSnapshot = false;
    _snapshotReadInProgress = false;
    _deferredReportValue = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _fetchingReport = false;
    _reportNotificationsReady = false;
    _reportSnapshotReady = false;
    _sessionReportRevision = null;
    _finishDiagnosticsRequest();
    _reportedDiagnosticsReady = null;
    _scanTimer?.cancel();
    await _scanSubscription?.cancel();
    await _connectionSubscription?.cancel();
    await _reportSubscription?.cancel();
    await _captureSubscription?.cancel();
    _resetCaptureConnection();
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
            _devices[device.id] = DeviceCandidate(
              id: device.id,
              name: device.name,
              rssi: device.rssi,
            );
            notifyListeners();
          },
          onError: (Object error) {
            _scanTimer?.cancel();
            _status = DeviceStatus.disconnected;
            _setError('Bluetooth scan failed: $error');
          },
          onDone: () {
            if (_status == DeviceStatus.scanning) {
              _scanTimer?.cancel();
              _status = DeviceStatus.disconnected;
              notifyListeners();
            }
          },
        );
  }

  @override
  Future<void> stopScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    if (_status == DeviceStatus.scanning) {
      _status = DeviceStatus.disconnected;
      notifyListeners();
    }
  }

  @override
  Future<void> connect(DeviceCandidate device) async {
    if (!await _ensureConnectPermission()) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _identityDisconnectPending = false;
    _identityDisconnectObserved = false;
    _identityDisconnectMessage = null;
    _lastDeviceId = device.id;
    _scanTimer?.cancel();
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    _devices.clear();
    await _connect(device.id, device.name);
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
    _securedGeneration = null;
    final generation = ++_connectionGeneration;
    _reportRefreshTimer?.cancel();
    _reportRefreshTimer = null;
    _refreshingReportSnapshot = false;
    _snapshotReadInProgress = false;
    _deferredReportValue = null;
    _captureStore.connectDevice(id);
    _trace('connect[$generation]: starting');
    await _connectionSubscription?.cancel();
    await _reportSubscription?.cancel();
    await _captureSubscription?.cancel();
    _resetCaptureConnection();
    _reportNotificationsReady = false;
    _reportSnapshotReady = false;
    _sessionReportRevision = null;
    _activeDeviceId = id;
    _fetchingReport = false;
    _deviceName = name;
    _status = reconnecting
        ? DeviceStatus.reconnecting
        : DeviceStatus.connecting;
    _report = null;
    _errorMessage = null;
    _finishDiagnosticsRequest();
    _reportedDiagnosticsReady = null;
    notifyListeners();

    _connectionSubscription = _ble
        .connectToDevice(
          id: id,
          servicesWithCharacteristicsToDiscover: {
            _serviceUuid: [
              _reportUuid,
              _commandUuid,
              _reportControlUuid,
              _captureStatusUuid,
              _captureStreamUuid,
            ],
            _otaServiceUuid: [_otaControlUuid, _otaDataUuid, _otaStatusUuid],
          },
          connectionTimeout: const Duration(seconds: 20),
        )
        .listen(
          (update) {
            if (generation != _connectionGeneration) return;
            _trace('connect[$generation]: ${update.connectionState}');
            if (update.connectionState == DeviceConnectionState.connected) {
              _securedGeneration = null;
              _reconnectTimer?.cancel();
              _reconnectTimer = null;
              _status = DeviceStatus.connected;
              if (_configuredGeneration != generation) {
                _configuredGeneration = generation;
                unawaited(_configureConnection(id, generation));
              }
              notifyListeners();
            } else if (update.connectionState ==
                DeviceConnectionState.disconnected) {
              final intentionalIdentityDisconnect = _identityDisconnectPending;
              _cleanupDisconnectedConnection();
              _securedGeneration = null;
              if (intentionalIdentityDisconnect) {
                _identityDisconnectPending = false;
                _identityDisconnectObserved = true;
                _reconnectTimer?.cancel();
                _reconnectTimer = null;
                _status = DeviceStatus.disconnected;
                _errorMessage = _identityDisconnectMessage;
                _activeDeviceId = null;
                notifyListeners();
                return;
              }
              _errorMessage = update.failure == null
                  ? 'Disconnected from $name. Retrying automatically.'
                  : _connectionFailureMessage(
                      name,
                      update.failure!,
                      disconnected: true,
                    );
              _scheduleReconnect(id, name);
            }
          },
          onError: (Object error) {
            if (generation != _connectionGeneration) return;
            final intentionalIdentityDisconnect = _identityDisconnectPending;
            _cleanupDisconnectedConnection();
            _securedGeneration = null;
            if (intentionalIdentityDisconnect) {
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
            _errorMessage = _connectionFailureMessage(name, error);
            _scheduleReconnect(id, name);
          },
        );
  }

  void _cleanupDisconnectedConnection() {
    _resetCaptureConnection();
    unawaited(_captureSubscription?.cancel());
    _captureSubscription = null;
    _report = null;
    _reportNotificationsReady = false;
    _reportSnapshotReady = false;
    _refreshingReportSnapshot = false;
    _sessionReportRevision = null;
    _finishDiagnosticsRequest();
    _reportedDiagnosticsReady = null;
    _fetchingReport = false;
    _reportRefreshTimer?.cancel();
    _reportRefreshTimer = null;
    _snapshotReadInProgress = false;
    _deferredReportValue = null;
    unawaited(_reportSubscription?.cancel());
    _reportSubscription = null;
    _otaControl = null;
    _otaData = null;
    _otaCompressedData = null;
    _otaStatusCharacteristic = null;
    _otaDiscovered = false;
    _otaStatus = null;
  }

  @override
  Future<void> disconnect() async {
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
    _reportNotificationsReady = false;
    _reportSnapshotReady = false;
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    await _clearSavedDeviceId();
    notifyListeners();
  }

  @override
  Future<bool> setName(String name) {
    if (!_validTesterName(name)) {
      _setError(
        'Name must be 1–31 UTF-8 bytes and contain no control characters.',
      );
      return Future.value(false);
    }
    return _writeIdentityCommand('set_name $name', clearSavedDevice: false);
  }

  @override
  Future<bool> setPin(String pin) {
    if (!_validTesterPin(pin)) {
      _setError('PIN must contain exactly six digits (0–9).');
      return Future.value(false);
    }
    return _writeIdentityCommand('set_pin $pin', clearSavedDevice: true);
  }

  @override
  Future<bool> setNameAndPin(String name, String pin) {
    if (!_validTesterName(name)) {
      _setError(
        'Name must be 1–31 UTF-8 bytes and contain no control characters.',
      );
      return Future.value(false);
    }
    if (!_validTesterPin(pin)) {
      _setError('PIN must contain exactly six digits (0–9).');
      return Future.value(false);
    }
    return _writeIdentityCommand(
      'set_name_pin $name $pin',
      clearSavedDevice: true,
    );
  }

  bool _validTesterName(String name) {
    if (name.isEmpty) return false;
    final encoded = utf8.encode(name);
    if (encoded.length > 31 || utf8.decode(encoded) != name) return false;
    return !RegExp(r'\p{Cc}', unicode: true).hasMatch(name);
  }

  bool _validTesterPin(String pin) => RegExp(r'^[0-9]{6}$').hasMatch(pin);

  Future<bool> _writeIdentityCommand(
    String command, {
    required bool clearSavedDevice,
  }) async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected ||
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
      if (_identityDisconnectObserved) {
        if (clearSavedDevice) await _clearSavedDeviceId();
        _errorMessage = _identityDisconnectMessage;
        notifyListeners();
        return true;
      }
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      if (clearSavedDevice) await _clearSavedDeviceId();
      _errorMessage = _identityDisconnectMessage;
      notifyListeners();
      return true;
    } catch (error) {
      if (generation == _connectionGeneration && _identityDisconnectObserved) {
        _errorMessage = 'Could not confirm identity update; reconnect and check the tester.';
        notifyListeners();
        return false;
      }
      _identityDisconnectPending = false;
      _identityDisconnectMessage = null;
      if (generation == _connectionGeneration) {
        _setError('Could not update tester identity: $error');
      }
      return false;
    }
  }

  Future<void> _clearSavedDeviceId() async {
    _lastDeviceId = null;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_lastDeviceKey);
    } catch (error) {
      _setError('Could not clear the saved tester: $error');
    }
  }

  void _scheduleReconnect(String id, String name) {
    if (_activeDeviceId != id || _status == DeviceStatus.scanning) {
      return;
    }
    if (_bluetoothStatus == BleStatus.unauthorized) {
      _status = DeviceStatus.disconnected;
      _errorMessage = _bluetoothStatusMessage(_bluetoothStatus);
      notifyListeners();
      return;
    }
    _status = DeviceStatus.reconnecting;
    _reconnectTimer ??= Timer(const Duration(seconds: 5), () {
      _reconnectTimer = null;
      if (_activeDeviceId != id || _status != DeviceStatus.reconnecting) {
        return;
      }
      if (_bluetoothStatus != BleStatus.ready) {
        _scheduleReconnect(id, name);
        return;
      }
      unawaited(_retryConnection(id, name));
    });
    notifyListeners();
  }

  Future<void> _retryConnection(String id, String name) async {
    if (!await _ensureConnectPermission()) {
      _status = DeviceStatus.disconnected;
      notifyListeners();
      return;
    }
    if (_activeDeviceId != id || _status != DeviceStatus.reconnecting) return;
    await _connect(id, name, reconnecting: true);
  }

  Future<void> _configureConnection(String id, int generation) async {
    _trace('configure[$generation]: discovering services');
    try {
      try {
        final mtu = await _ble.requestMtu(deviceId: id, mtu: 517);
        if (generation != _connectionGeneration) return;
        if (mtu < 23) {
          throw StateError('The tester negotiated an invalid ATT MTU: $mtu.');
        }
        _negotiatedAttMtu = mtu;
        // Darwin reports the maximum write value length, Android the ATT MTU.
        final overhead = Platform.isIOS || Platform.isMacOS ? 4 : 7;
        _otaCompressedPayloadLimit = (mtu - overhead).clamp(1, 491);
        _mtuWarning = null;
      } catch (error) {
        if (generation != _connectionGeneration) return;
        _negotiatedAttMtu = 23;
        _otaCompressedPayloadLimit = 16;
        _mtuWarning =
            'Could not negotiate ATT MTU; long destination names may not fit: $error';
      }
      final services = await _ble.discoverServices(id);
      if (generation != _connectionGeneration) return;
      _trace('configure[$generation]: discovered ${services.length} services');
      for (final discoveredService in services) {
        _trace(
          'configure[$generation]: service=${discoveredService.serviceId} '
          'characteristics=${discoveredService.characteristics.length}',
        );
        for (final characteristic in discoveredService.characteristics) {
          _trace(
            'configure[$generation]: characteristic=${characteristic.characteristicId} '
            'read=${characteristic.isReadable} '
            'writeResponse=${characteristic.isWritableWithResponse} '
            'writeWithoutResponse=${characteristic.isWritableWithoutResponse} '
            'notify=${characteristic.isNotifiable} '
            'indicate=${characteristic.isIndicatable}',
          );
        }
      }
      final service = services.where((item) => item.serviceId == _serviceUuid);
      if (service.isEmpty) {
        throw StateError('EtherGallop service was not found.');
      }
      final characteristics = service.single.characteristicIds;
      if (!characteristics.contains(_reportUuid) ||
          !characteristics.contains(_commandUuid) ||
          !characteristics.contains(_reportControlUuid)) {
        throw StateError('EtherGallop is missing a required characteristic.');
      }

      await _saveDeviceId(id, generation);

      final reportCharacteristic = QualifiedCharacteristic(
        deviceId: id,
        serviceId: _serviceUuid,
        characteristicId: _reportUuid,
      );
      final discoveredReport = service.single.characteristics.singleWhere(
        (characteristic) => characteristic.characteristicId == _reportUuid,
      );
      final reportInstance = CharacteristicInstance(
        deviceId: id,
        serviceId: discoveredReport.serviceId,
        serviceInstanceId: service.single.serviceInstanceId,
        characteristicId: discoveredReport.characteristicId,
        characteristicInstanceId: discoveredReport.characteristicInstanceId,
      );
      // Reading this protected characteristic completes any OS-managed pairing
      // before we enable notifications or use protected report-control writes.
      _trace(
        'configure[$generation]: reading protected report to establish security',
      );
      final pairingRead = await _ble.readCharacteristic(reportCharacteristic);
      _trace(
        'configure[$generation]: pairing read returned ${pairingRead.length} bytes',
      );

      if (generation != _connectionGeneration ||
          _status != DeviceStatus.connected) {
        return;
      }
      _securedGeneration = generation;
      await _configureOta(id, generation, services);
      if (generation != _connectionGeneration) return;
      final captureStream = service.single.characteristics.where(
        (item) => item.characteristicId == _captureStreamUuid,
      );
      final captureStatusFound = characteristics.contains(_captureStatusUuid);
      final captureStreamFound = captureStream.isNotEmpty;
      final captureStreamNotifiable =
          captureStreamFound && captureStream.single.isNotifiable;
      _captureSupported =
          captureStatusFound && captureStreamFound && captureStreamNotifiable;
      _trace(
        'configure[$generation]: captureSupported=$_captureSupported '
        'statusUUIDfound=$captureStatusFound '
        'streamUUIDfound=$captureStreamFound '
        'streamNotifiable=$captureStreamNotifiable',
      );
      if (_captureSupported) {
        final discovered = captureStream.single;
        final streamInstance = CharacteristicInstance(
          deviceId: id,
          serviceId: discovered.serviceId,
          serviceInstanceId: service.single.serviceInstanceId,
          characteristicId: discovered.characteristicId,
          characteristicInstanceId: discovered.characteristicInstanceId,
        );
        _captureSubscription = _ble.characteristicValueStream
            .where((update) => update.characteristic == streamInstance)
            .listen(
              (update) {
                try {
                  _consumeCaptureFragment(
                    update.result.dematerialize(),
                    generation: generation,
                  );
                } catch (error) {
                  if (generation == _connectionGeneration) {
                    _captureError = 'Could not receive capture data: $error';
                    _captureNotificationsReady = false;
                    _captureReceiving = false;
                    _captureBusy = false;
                    _captureExpiryTimer?.cancel();
                    unawaited(_captureSubscription?.cancel());
                    _scheduleCaptureNotify();
                  }
                }
              },
              onError: (Object error) {
                if (generation == _connectionGeneration) {
                  _captureError = 'Capture stream disconnected: $error';
                  _captureNotificationsReady = false;
                  _captureReceiving = false;
                  _captureBusy = false;
                  _captureExpiryTimer?.cancel();
                  unawaited(_captureSubscription?.cancel());
                  _scheduleCaptureNotify();
                }
              },
            );
        try {
          _trace(
            'configure[$generation]: enabling capture stream notifications',
          );
          await ReactiveBlePlatform.instance
              .subscribeToNotifications(streamInstance)
              .first
              .timeout(const Duration(seconds: 5));
          if (generation == _connectionGeneration &&
              _status == DeviceStatus.connected) {
            _captureNotificationsReady = true;
            _trace(
              'configure[$generation]: capture stream notifications acknowledged',
            );
            _captureExpiryTimer?.cancel();
            _captureExpiryTimer = Timer.periodic(const Duration(seconds: 1), (
              _,
            ) {
              final before = _captureStore.reassembler.discardedBatches;
              _captureStore.reassembler.expire();
              if (before != _captureStore.reassembler.discardedBatches) {
                _scheduleCaptureNotify();
              }
            });
            await refreshCaptureStatus();
          }
        } catch (error) {
          _trace(
            'configure[$generation]: capture notification setup failed: $error',
          );
          _captureNotificationsReady = false;
          _captureError = 'Could not enable capture notifications: $error';
          await _captureSubscription?.cancel();
          _captureSubscription = null;
          notifyListeners();
        }
      } else {
        _captureStatus = null;
      }
      _reportSubscription = _ble.characteristicValueStream
          .where((update) => update.characteristic == reportInstance)
          .listen(
            (update) {
              try {
                unawaited(
                  _consumeReportValue(
                    update.result.dematerialize(),
                    deviceId: id,
                    generation: generation,
                  ),
                );
              } catch (error) {
                if (generation == _connectionGeneration) {
                  _setError('Could not receive tester reports: $error');
                }
              }
            },
            onError: (Object error) {
              if (generation == _connectionGeneration) {
                _setError('Could not receive tester reports: $error');
              }
            },
          );
      try {
        // Await the platform acknowledgment; subscribeToCharacteristic hides it.
        _trace(
          'configure[$generation]: enabling Report notifications '
          'characteristic=$_reportId instance=${discoveredReport.characteristicInstanceId}',
        );
        await ReactiveBlePlatform.instance
            .subscribeToNotifications(reportInstance)
            .first;
      } catch (error) {
        await _reportSubscription?.cancel();
        _reportSubscription = null;
        if (generation == _connectionGeneration) {
          _trace('configure[$generation]: notification setup failed: $error');
          _setError('Could not enable tester report notifications: $error');
        }
        return;
      }
      if (generation != _connectionGeneration ||
          _status != DeviceStatus.connected) {
        await _reportSubscription?.cancel();
        _reportSubscription = null;
        return;
      }
      _reportNotificationsReady = true;
      _trace('configure[$generation]: report notifications enabled');
      await _readReportSnapshot(id: id, generation: generation);
      if (generation == _connectionGeneration &&
          _status == DeviceStatus.connected) {
        _reportRefreshTimer?.cancel();
        _reportRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
          unawaited(_refreshReportSnapshot(id: id, generation: generation));
        });
      }
    } catch (error) {
      if (generation == _connectionGeneration) {
        _trace('configure[$generation]: failed: $error');
        final name = _deviceName ?? 'EtherGallop';
        _errorMessage =
            'Could not secure the connection to $name. Retrying automatically.';
        _scheduleReconnect(id, name);
      }
    }
  }

  Future<void> _configureOta(
    String id,
    int generation,
    List<DiscoveredService> services,
  ) async {
    _otaDiscovered = false;
    _otaControl = null;
    _otaData = null;
    _otaCompressedData = null;
    _otaStatusCharacteristic = null;
    final service = services.where((item) => item.serviceId == _otaServiceUuid);
    if (service.isEmpty) {
      _otaMessage = 'OTA unsupported: this tester has no OTA service.';
      notifyListeners();
      return;
    }
    try {
      final discovered = service.single;
      final control = discovered.characteristics.singleWhere(
        (item) => item.characteristicId == _otaControlUuid,
      );
      final data = discovered.characteristics.singleWhere(
        (item) => item.characteristicId == _otaDataUuid,
      );
      final status = discovered.characteristics.singleWhere(
        (item) => item.characteristicId == _otaStatusUuid,
      );
      final compressed = discovered.characteristics.where(
        (item) => item.characteristicId == _otaCompressedDataUuid,
      );
      if (!control.isWritableWithResponse ||
          !data.isWritableWithResponse ||
          (compressed.isNotEmpty &&
              (!compressed.single.isWritableWithoutResponse ||
                  !compressed.single.isReadable)) ||
          !status.isReadable) {
        throw StateError('OTA characteristics have incompatible properties.');
      }
      _otaControl = QualifiedCharacteristic(
        deviceId: id,
        serviceId: _otaServiceUuid,
        characteristicId: _otaControlUuid,
      );
      _otaData = QualifiedCharacteristic(
        deviceId: id,
        serviceId: _otaServiceUuid,
        characteristicId: _otaDataUuid,
      );
      if (compressed.isNotEmpty) {
        _otaCompressedData = QualifiedCharacteristic(
          deviceId: id,
          serviceId: _otaServiceUuid,
          characteristicId: _otaCompressedDataUuid,
        );
      }
      _otaStatusCharacteristic = QualifiedCharacteristic(
        deviceId: id,
        serviceId: _otaServiceUuid,
        characteristicId: _otaStatusUuid,
      );
      try {
        // Poll Status because a short notification can complete a pending read.
        final statusNow = await _readOtaStatus();
        if (generation != _connectionGeneration) return;
        _acceptOtaStatus(statusNow);
      } catch (error) {
        _otaMessage = 'OTA Status read unavailable: $error';
      }
      if (_otaBusy &&
          _otaReceiving &&
          _otaDigest != null &&
          !_otaActivated &&
          !_otaCancelRequested &&
          id == _otaDeviceId &&
          generation == _connectionGeneration) {
        if (_otaEncodedImage != null && _otaCompressedData == null) {
          throw StateError(
            'Compressed OTA characteristic is unavailable after reconnect.',
          );
        }
        await _writeOtaControl(
          _otaEncodedImage != null
              ? OtaProtocol.compressedStartValue(
                  boardId: _otaBoardId!,
                  rawSize: _otaSize!,
                  sha256: _otaDigest!,
                  encodedSize: _otaEncodedImage!.length,
                )
              : OtaProtocol.startValue(
                  boardId: _otaBoardId!,
                  size: _otaSize!,
                  sha256: _otaDigest!,
                ),
        );
      }
      if (generation != _connectionGeneration || _otaData == null) return;
      _otaDiscovered = true;
      notifyListeners();
    } catch (error) {
      if (generation != _connectionGeneration) return;
      _otaDiscovered = false;
      _otaMessage = 'Could not initialize OTA: $error';
      notifyListeners();
    }
  }

  void _acceptOtaStatus(OtaStatus status) {
    _otaStatus = status;
    if (_otaSize != null && status.totalSize == _otaSize! && _otaSize! > 0) {
      _otaProgress = (status.committedOffset / _otaSize!)
          .clamp(0, 1)
          .toDouble();
    }
    if (status.hasError) {
      _otaMessage = status.isKnownError
          ? 'OTA device error ${status.error}.'
          : 'Unsupported OTA error ${status.error}.';
    }
    notifyListeners();
  }

  Future<OtaStatus> _readOtaStatus() async {
    final characteristic = _otaStatusCharacteristic;
    if (characteristic == null) throw StateError('OTA Status is unavailable.');
    final bytes = await _ble.readCharacteristic(characteristic);
    if (bytes.length != 43) {
      throw StateError(
        'OTA Status read returned ${bytes.length} bytes; expected 43.',
      );
    }
    return OtaStatus.parse(bytes);
  }

  Future<OtaStatus> _readOtaStatusAfterReconnect() async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      await _waitForOtaConnection(deadline.difference(DateTime.now()));
      final generation = _connectionGeneration;
      try {
        final status = await _readOtaStatus();
        if (generation == _connectionGeneration && _otaDiscovered) {
          return status;
        }
      } catch (error) {
        if (error.toString().contains('expected 43')) rethrow;
        _trace('OTA Status read raced with disconnect; retrying: $error');
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    throw TimeoutException('Could not read OTA Status after reconnect.');
  }

  Future<void> _writeOtaControl(List<int> value) async {
    final characteristic = _otaControl;
    if (characteristic == null) throw StateError('OTA Control is unavailable.');
    if (characteristic.deviceId != _otaDeviceId ||
        _securedGeneration != _connectionGeneration) {
      throw StateError('The OTA tester connection changed.');
    }
    await _ble.writeCharacteristicWithResponse(characteristic, value: value);
  }

  Future<void> _waitForOtaState(
    Set<int> states,
    Duration timeout, {
    bool allowDuringCancel = false,
  }) async {
    final until = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(until)) {
      if (_otaCancelRequested && !allowDuringCancel) {
        throw StateError('Firmware update cancelled.');
      }
      if (_status == DeviceStatus.connected &&
          _securedGeneration == _connectionGeneration) {
        OtaStatus? status;
        try {
          status = await _readOtaStatus();
        } catch (error) {
          _trace('OTA Status read retry: $error');
        }
        if (status != null) {
          _acceptOtaStatus(status);
          if (!status.isKnownError) {
            throw StateError('Unsupported OTA error ${status.error}.');
          }
          if (status.hasError)
            throw StateError('OTA device error ${status.error}.');
          if (!status.isKnownState)
            throw StateError('Unsupported OTA state ${status.state}.');
          if (states.contains(status.state)) return;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    throw TimeoutException(
      'Timed out waiting for OTA state ${states.join(', ')}.',
    );
  }

  Future<void> _waitForOtaConnection(Duration timeout) async {
    final until = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(until)) {
      if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
      if (_activeDeviceId != null && _activeDeviceId != _otaDeviceId) {
        throw StateError('The connected tester changed during the update.');
      }
      if (_status == DeviceStatus.connected &&
          _securedGeneration == _connectionGeneration &&
          _otaDiscovered &&
          _otaData != null &&
          (_otaEncodedImage == null ||
              (_reportSnapshotReady &&
                  !_fetchingReport &&
                  !_refreshingReportSnapshot))) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    throw TimeoutException('Tester did not reconnect within 30 seconds.');
  }

  Future<void> _sendOtaImage() async {
    if (_otaEncodedImage != null) return _sendCompressedOtaImage();
    // Leave room in the eight-job firmware queue for ABORT and resume START.
    const chunksPerBatch = 4;
    const commitPollInterval = Duration(milliseconds: 50);
    const commitTimeout = Duration(seconds: 15);
    final file = File(_otaPath!);
    final handle = await file.open();
    try {
      var generation = _connectionGeneration;
      var acceptedOffset = 0;
      var lastCommittedOffset = -1;
      var commitDeadline = DateTime.now().add(commitTimeout);
      while (true) {
        final status = await _readOtaStatusAfterReconnect();
        _acceptOtaStatus(status);
        if (status.hasError) {
          throw StateError('OTA device error ${status.error}.');
        }
        if (status.state != 1) {
          await _waitForOtaState({1}, const Duration(seconds: 20));
          continue;
        }
        final offset = status.committedOffset;
        if (offset >= _otaSize!) return;
        if (offset != lastCommittedOffset ||
            generation != _connectionGeneration) {
          lastCommittedOffset = offset;
          commitDeadline = DateTime.now().add(commitTimeout);
        }
        if (DateTime.now().isAfter(commitDeadline)) {
          throw TimeoutException('Timed out waiting for OTA bytes to commit.');
        }
        if (generation == _connectionGeneration && offset < acceptedOffset) {
          await Future<void>.delayed(commitPollInterval);
          continue;
        }

        generation = _connectionGeneration;
        acceptedOffset = offset;
        final maxPayload = (_negotiatedAttMtu - 7).clamp(1, 512).toInt();
        await handle.setPosition(offset);
        for (
          var sent = 0;
          sent < chunksPerBatch && acceptedOffset < _otaSize!;
          sent++
        ) {
          final chunk = await handle.read(maxPayload);
          if (_otaCancelRequested) {
            throw StateError('Firmware update cancelled.');
          }
          final characteristic = _otaData;
          if (generation != _connectionGeneration || characteristic == null) {
            break;
          }
          if (chunk.isEmpty) {
            throw StateError('Firmware file ended before its declared size.');
          }
          try {
            await _ble.writeCharacteristicWithResponse(
              characteristic,
              value: OtaProtocol.dataValue(acceptedOffset, chunk),
            );
            acceptedOffset += chunk.length;
          } catch (error) {
            _trace(
              'OTA data write unresolved; reconciling committed offset: $error',
            );
            await Future<void>.delayed(commitPollInterval);
            break;
          }
        }
      }
    } finally {
      await handle.close();
    }
  }

  Future<void> _restartCompressedOtaConnection(int generation) async {
    if (_otaCancelRequested ||
        !_otaDiscovered ||
        generation != _connectionGeneration) {
      return;
    }
    final id = _activeDeviceId!;
    _trace('OTA cursor stalled or unavailable; reconnecting for a checkpoint.');
    const timeout = Duration(seconds: 5);
    await ReactiveBlePlatform.instance.disconnectDevice(id).timeout(timeout);
    final deadline = DateTime.now().add(timeout);
    while (_otaDiscovered && generation == _connectionGeneration) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException(
          'Could not disconnect to resume compressed OTA.',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }

  Future<void> _sendCompressedOtaImage() async {
    const window = 6;
    const stallLimit = Duration(seconds: 15);
    const pollInterval = Duration(milliseconds: 40);
    const operationTimeout = Duration(seconds: 5);
    final encoded = _otaEncodedImage!;
    final pending = Queue<int>();
    final stallClock = Stopwatch()..start();
    final cursorClock = Stopwatch()..start();
    final statusClock = Stopwatch();
    var generation = -1;
    var lastConsumed = -1;
    var furthestConsumed = 0;
    var sentThrough = 0;
    var tracedFirstWrite = false;
    while (true) {
      if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
      final readGeneration = _connectionGeneration;
      if (!_otaDiscovered ||
          generation != readGeneration ||
          statusClock.elapsedMilliseconds >= 250) {
        final status = await _readOtaStatusAfterReconnect();
        statusClock.reset();
        statusClock.start();
        _acceptOtaStatus(status);
        if (status.hasError) {
          throw StateError('OTA device error ${status.error}.');
        }
        if (status.state != 1) {
          await _waitForOtaState({1}, const Duration(seconds: 20));
          continue;
        }
        if (status.committedOffset > _otaSize!) {
          throw StateError('Tester reported an invalid raw OTA offset.');
        }
        if (readGeneration != _connectionGeneration || !_otaDiscovered) {
          continue;
        }
      }
      final characteristic = _otaCompressedData!;
      late final OtaCursor cursor;
      try {
        cursor = OtaCursor.parse(
          await _ble
              .readCharacteristic(characteristic)
              .timeout(operationTimeout),
        );
      } on FormatException {
        rethrow;
      } catch (_) {
        if (stallClock.elapsed >= stallLimit) rethrow;
        await _restartCompressedOtaConnection(readGeneration);
        continue;
      }
      if (readGeneration != _connectionGeneration || !_otaDiscovered) continue;
      if (cursor.consumed > encoded.length) {
        throw StateError('Tester reported an invalid compressed OTA cursor.');
      }
      if (cursor.checkpoint == encoded.length) {
        final status = await _readOtaStatusAfterReconnect();
        if (readGeneration != _connectionGeneration || !_otaDiscovered) {
          continue;
        }
        _acceptOtaStatus(status);
        if (status.hasError) {
          throw StateError('OTA device error ${status.error}.');
        }
        if (status.state == 1 && status.committedOffset == _otaSize) return;
        throw StateError(
          'Compressed OTA cursor completed before raw image commit.',
        );
      }
      if (generation != readGeneration) {
        generation = readGeneration;
        sentThrough = cursor.checkpoint;
        lastConsumed = cursor.checkpoint;
        pending.clear();
        cursorClock.reset();
      }
      if (cursor.consumed < lastConsumed || cursor.consumed > sentThrough) {
        throw StateError(
          'Tester reported an unexpected compressed OTA cursor.',
        );
      }
      final madeProgress = cursor.consumed > lastConsumed;
      if (madeProgress) {
        lastConsumed = cursor.consumed;
        cursorClock.reset();
      }
      if (cursor.consumed > furthestConsumed) {
        furthestConsumed = cursor.consumed;
        stallClock.reset();
      }
      if (stallClock.elapsed >= stallLimit) {
        throw TimeoutException(
          'Timed out waiting for compressed OTA bytes to be consumed.',
        );
      }
      while (pending.isNotEmpty && pending.first <= cursor.consumed) {
        pending.removeFirst();
      }
      if (cursorClock.elapsedMilliseconds >= 350) {
        // A cursor read cannot fence queued native writes. Resume on a new link.
        await _restartCompressedOtaConnection(generation);
        continue;
      }
      var submitted = false;
      while (sentThrough < encoded.length && pending.length < window) {
        if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
        if (generation != _connectionGeneration || !_otaDiscovered) break;
        final end = (sentThrough + _otaCompressedPayloadLimit).clamp(
          0,
          encoded.length,
        );
        if (!tracedFirstWrite) {
          tracedFirstWrite = true;
          _trace(
            'OTA phase first compressed Data write: ${_otaPhaseClock.elapsedMilliseconds} ms.',
          );
        }
        try {
          await _ble
              .writeCharacteristicWithoutResponse(
                characteristic,
                value: OtaProtocol.dataValue(
                  sentThrough,
                  Uint8List.sublistView(encoded, sentThrough, end),
                ),
              )
              .timeout(operationTimeout);
        } catch (_) {
          if (stallClock.elapsed >= stallLimit) rethrow;
          await _restartCompressedOtaConnection(generation);
          break;
        }
        pending.addLast(end);
        sentThrough = end;
        submitted = true;
      }
      if (!madeProgress && !submitted) await Future<void>.delayed(pollInterval);
    }
  }

  @override
  Future<void> startFirmwareUpdate(String path) async {
    if (_otaBusy || _otaCancelRequested) {
      throw StateError('A firmware update is already active.');
    }
    if (!otaSupported || _securedGeneration != _connectionGeneration) {
      throw StateError('Connect to an OTA-capable tester first.');
    }
    final boardVersion = _report?.data['boardVersion'];
    final boardId = switch (boardVersion) {
      'v0.67-YB' => 1,
      'dev-WS-S3-ETH' => 2,
      _ => null,
    };
    if (boardId == null) {
      throw StateError('Unsupported board version: $boardVersion.');
    }
    final generation = _connectionGeneration;
    final useCompression = _otaCompressedData != null;
    _otaDeviceId = _activeDeviceId;
    _firmwareVersionBeforeUpdate = _report?.data['firmwareVersion'] as String?;
    _boardVersionBeforeUpdate = boardVersion as String?;
    _otaPhaseClock
      ..reset()
      ..start();
    _otaBusy = true;
    _otaOperationStopped = Completer<void>();
    _otaActivated = false;
    _otaReceiving = false;
    _otaActivationOutcomeUnknown = false;
    _otaGenerationBeforeActivation = null;
    _otaProgress = 0;
    _otaMessage = 'Preparing firmware transfer.';
    notifyListeners();
    try {
      final file = File(path);
      final size = await file.length();
      if (size < 1 || size > _otaMaxSize) {
        throw StateError('Firmware file must be between 1 byte and 2 MiB.');
      }
      final List<int> digest;
      Uint8List? encoded;
      if (useCompression) {
        final handle = await file.open();
        late final Uint8List bytes;
        try {
          bytes = await handle.read(size + 1);
        } finally {
          await handle.close();
        }
        if (bytes.length != size) {
          throw StateError('Firmware file size changed during preparation.');
        }
        digest = sha256.convert(bytes).bytes;
        encoded = await compute(OtaProtocol.compressBlocks, bytes);
      } else {
        digest = (await file.openRead().transform(sha256).first).bytes;
      }
      if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
      if (generation != _connectionGeneration || !_otaDiscovered) {
        throw StateError('Tester disconnected during firmware preparation.');
      }
      _trace(
        'OTA phase prepare: ${_otaPhaseClock.elapsedMilliseconds} ms; encoded=${encoded?.length ?? size} bytes.',
      );
      _otaPath = path;
      _otaBoardId = boardId;
      _otaSize = size;
      _otaDigest = digest;
      _otaEncodedImage = encoded;
      final current = await _readOtaStatus();
      if (!current.bootConfirmed)
        throw StateError('Tester boot is not confirmed yet.');
      if (current.state == 4)
        throw StateError('Tester is already activating firmware.');
      if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
      _otaReceiving = true;
      await _writeOtaControl(
        encoded != null
            ? OtaProtocol.compressedStartValue(
                boardId: boardId,
                rawSize: size,
                sha256: digest,
                encodedSize: encoded.length,
              )
            : OtaProtocol.startValue(
                boardId: boardId,
                size: size,
                sha256: digest,
              ),
      );
      await _waitForOtaState({1}, const Duration(seconds: 20));
      _trace(
        'OTA phase START ready: ${_otaPhaseClock.elapsedMilliseconds} ms.',
      );
      _otaMessage = 'Transferring firmware.';
      notifyListeners();
      await _sendOtaImage();
      _trace(
        'OTA phase raw image committed: ${_otaPhaseClock.elapsedMilliseconds} ms.',
      );
      await _waitForOtaState({1}, const Duration(seconds: 5));
      if ((_otaStatus?.committedOffset ?? 0) != size) {
        throw StateError('Committed offset does not match the firmware size.');
      }
      _trace('OTA phase END sent: ${_otaPhaseClock.elapsedMilliseconds} ms.');
      await _writeOtaControl([OtaProtocol.end]);
      await _waitForOtaState({3}, const Duration(seconds: 60));
      final verified = await _readOtaStatus();
      if (verified.sha256 == null || verified.sha256!.length != 32) {
        throw StateError('Full OTA Status digest is unavailable.');
      }
      if (!_bytesEqual(verified.sha256!, digest)) {
        throw StateError('Flashed SHA-256 does not match the firmware file.');
      }
      if (verified.state != 3) throw StateError('Firmware was not verified.');
      _trace('OTA phase verified: ${_otaPhaseClock.elapsedMilliseconds} ms.');
      _otaReceiving = false;
      _otaMessage = 'Firmware verified. Restarting tester.';
      notifyListeners();
      if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
      _otaActivated = true;
      _otaGenerationBeforeActivation = _connectionGeneration;
      _otaActivationOutcomeUnknown = true;
      try {
        _trace(
          'OTA phase ACTIVATE sent: ${_otaPhaseClock.elapsedMilliseconds} ms.',
        );
        await _writeOtaControl([OtaProtocol.activate]);
        _otaActivationOutcomeUnknown = false;
        _trace(
          'OTA phase activation acknowledged: ${_otaPhaseClock.elapsedMilliseconds} ms.',
        );
      } catch (error) {
        _trace('OTA activation response unresolved: $error');
      }
      final deadline = DateTime.now().add(const Duration(seconds: 150));
      while (DateTime.now().isBefore(deadline)) {
        if (_connectionGeneration > _otaGenerationBeforeActivation! &&
            _status == DeviceStatus.connected &&
            _activeDeviceId == _otaDeviceId &&
            _report != null) {
          if (!otaSupported) {
            final version = _report?.data['firmwareVersion'];
            final board = _report?.data['boardVersion'];
            if (board != _boardVersionBeforeUpdate) {
              _otaMessage =
                  'Firmware update failed: tester board identity changed.';
            } else if (version == _firmwareVersionBeforeUpdate) {
              _otaMessage =
                  'Rollback likely: previous firmware version $version is running.';
            } else if (version is String) {
              _otaMessage =
                  'Firmware version $version is running; OTA boot confirmation is unavailable.';
            } else {
              _otaMessage =
                  'Post-boot outcome indeterminate: OTA Status is unavailable.';
            }
            break;
          }
          try {
            final postBoot = await _readOtaStatus();
            _acceptOtaStatus(postBoot);
            if (postBoot.bootConfirmed) {
              final version = _report?.data['firmwareVersion'];
              final board = _report?.data['boardVersion'];
              if (board != _boardVersionBeforeUpdate) {
                _otaMessage =
                    'Firmware update failed: tester board identity changed.';
              } else if (version is String &&
                  version != _firmwareVersionBeforeUpdate) {
                _otaMessage = 'Firmware update confirmed: $version.';
                _trace(
                  'OTA phase boot confirmed: ${_otaPhaseClock.elapsedMilliseconds} ms.',
                );
              } else {
                _otaMessage = 'Update outcome indeterminate: firmware version did not change.';
              }
              break;
            }
          } catch (error) {
            _trace('OTA post-boot check retry: $error');
          }
        }
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (_otaMessage == 'Firmware verified. Restarting tester.') {
        _otaMessage = _otaActivationOutcomeUnknown
            ? 'Activation outcome unknown; reconnect and inspect firmware status.'
            : 'Tester did not reconnect to confirm the new firmware.';
      }
    } catch (error) {
      if (_otaCancelRequested) {
        _otaMessage = 'Firmware update cancelled.';
      } else {
        _otaMessage = 'Firmware update failed: $error';
        rethrow;
      }
    } finally {
      _otaReceiving = false;
      _otaEncodedImage = null;
      _otaPhaseClock.stop();
      _otaBusy = false;
      if (!(_otaOperationStopped?.isCompleted ?? true)) {
        _otaOperationStopped!.complete();
      }
      notifyListeners();
    }
  }

  bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }

  @override
  Future<void> cancelFirmwareUpdate() async {
    if (!_otaBusy || _otaActivated || _otaCancelRequested) return;
    final transferStarted = _otaReceiving;
    _otaCancelRequested = true;
    try {
      await _otaOperationStopped!.future;
      if (!transferStarted) return;
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(deadline) &&
          !(_status == DeviceStatus.connected &&
              _activeDeviceId == _otaDeviceId &&
              _securedGeneration == _connectionGeneration &&
              _otaDiscovered &&
              _otaControl != null)) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (_status == DeviceStatus.connected &&
          _activeDeviceId == _otaDeviceId &&
          _otaDiscovered) {
        final status = await _readOtaStatus();
        if (status.state == 1 ||
            status.state == 2 ||
            status.state == 5 ||
            status.state == 6) {
          await _writeOtaControl([OtaProtocol.abort]);
          await _waitForOtaState(
            {0},
            const Duration(seconds: 15),
            allowDuringCancel: true,
          );
        }
        _otaMessage = status.state == 3
            ? 'Update cancelled before activation; verified firmware remains inactive.'
            : 'Firmware update cancelled.';
      } else {
        _otaMessage = 'Cancellation pending; reconnect and inspect OTA Status.';
      }
    } catch (error) {
      _otaMessage =
          'Could not confirm cancellation; inspect OTA Status after reconnect: $error';
    } finally {
      _otaCancelRequested = false;
      notifyListeners();
    }
  }

  Future<void> _saveDeviceId(String id, int generation) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (generation != _connectionGeneration) return;
      await preferences.setString(_lastDeviceKey, id);
      if (generation == _connectionGeneration) {
        _lastDeviceId = id;
      }
    } catch (error) {
      if (generation == _connectionGeneration) {
        _setError('Connected, but could not remember this tester: $error');
      }
    }
  }

  Future<void> _readReportSnapshot({
    required String id,
    required int generation,
    bool scheduledRefresh = false,
  }) async {
    if (generation != _connectionGeneration ||
        _status != DeviceStatus.connected) {
      return;
    }
    if (_snapshotReadInProgress) return;
    _snapshotReadInProgress = true;
    late final List<int> value;
    try {
      value = await _ble.readCharacteristic(
        QualifiedCharacteristic(
          deviceId: id,
          serviceId: _serviceUuid,
          characteristicId: _reportUuid,
        ),
      );
    } finally {
      if (generation == _connectionGeneration) {
        _snapshotReadInProgress = false;
      }
    }
    if (generation != _connectionGeneration ||
        _status != DeviceStatus.connected) {
      return;
    }
    // A fresh read separates this connection's report from prior notifications.
    _reportSnapshotReady = true;
    _trace('snapshot[$generation]: read returned ${value.length} bytes');
    await _consumeReportValue(
      value,
      deviceId: id,
      generation: generation,
      scheduledRefresh: scheduledRefresh,
    );
    if (generation != _connectionGeneration || !_reportSnapshotReady) return;
    final deferredValue = _deferredReportValue;
    _deferredReportValue = null;
    if (deferredValue != null) {
      await _consumeReportValue(
        deferredValue,
        deviceId: id,
        generation: generation,
      );
    }
  }

  Future<void> _refreshReportSnapshot({
    required String id,
    required int generation,
  }) async {
    if ((_otaReceiving && _otaEncodedImage != null) ||
        _refreshingReportSnapshot ||
        _fetchingReport ||
        generation != _connectionGeneration ||
        _status != DeviceStatus.connected ||
        !_reportNotificationsReady) {
      return;
    }
    _refreshingReportSnapshot = true;
    _scheduledRefreshFailureRecorded = false;
    _scheduledRefreshSucceeded = false;
    _scheduledRefreshStartRevision = _report?.revision;
    try {
      await _readReportSnapshot(
        id: id,
        generation: generation,
        scheduledRefresh: true,
      );
      if (generation == _connectionGeneration && !_scheduledRefreshSucceeded) {
        _recordScheduledRefreshFailure();
      }
    } catch (error) {
      if (generation == _connectionGeneration) {
        _trace('refresh[$generation]: read failed: $error');
        _recordScheduledRefreshFailure();
      }
    } finally {
      if (generation == _connectionGeneration) {
        _refreshingReportSnapshot = false;
        _scheduledRefreshFailureRecorded = false;
        _scheduledRefreshSucceeded = false;
        _scheduledRefreshStartRevision = null;
      }
    }
  }

  void _recordScheduledRefreshFailure() {
    if (_scheduledRefreshFailureRecorded) return;
    _scheduledRefreshFailureRecorded = true;
    _reportRefreshFailureGeneration++;
    notifyListeners();
  }

  bool _isDirectReportJson(List<int> value) {
    // At the report size limit, the high byte of binary totalLength is zero.
    // JSON contains no raw NUL, even when a binary revision starts with '{'.
    return value.isNotEmpty &&
        value.first == '{'.codeUnitAt(0) &&
        (value.length < 12 || value[11] != 0);
  }

  Future<void> _consumeReportValue(
    List<int> value, {
    required String deviceId,
    required int generation,
    int staleRetries = 0,
    bool scheduledRefresh = false,
  }) async {
    if (value.isEmpty || generation != _connectionGeneration) return;
    if (_snapshotReadInProgress) {
      _deferredReportValue = value;
      _trace('report[$generation]: saved update during snapshot read');
      return;
    }
    if (!_reportSnapshotReady) {
      _trace('report[$generation]: ignoring update before fresh snapshot read');
      return;
    }
    _trace('report[$generation]: received ${value.length} bytes');
    try {
      if (_isDirectReportJson(value)) {
        _trace('report[$generation]: direct JSON');
        _setReport(
          EtherGallopReport.fromBytes(value),
          scheduledRefresh: scheduledRefresh,
        );
        return;
      }

      if (value.length == 12) {
        final header = ByteData.sublistView(Uint8List.fromList(value));
        final index = header.getUint16(4, Endian.little);
        final count = header.getUint16(6, Endian.little);
        if (index == 0xffff && count > 0) {
          final descriptor = ReportTransferDescriptor.parse(value);
          final acceptedRevision = _report?.revision;
          if (acceptedRevision != null &&
              !_isNewerReportRevision(descriptor.revision, acceptedRevision) &&
              !(scheduledRefresh && descriptor.revision == acceptedRevision)) {
            return;
          }
          _trace(
            'report[$generation]: descriptor revision=${descriptor.revision} '
            'chunks=${descriptor.chunkCount} bytes=${descriptor.totalLength}',
          );
          if (_fetchingReport) {
            _deferredReportValue = value;
            return;
          }
          _sessionReportRevision = descriptor.revision;
          _fetchingReport = true;
          try {
            await _fetchLargeReport(
              descriptor,
              deviceId: deviceId,
              generation: generation,
              staleRetries: staleRetries,
              scheduledRefresh: scheduledRefresh,
            );
          } finally {
            if (generation == _connectionGeneration) {
              _fetchingReport = false;
              final deferredValue = _deferredReportValue;
              _deferredReportValue = null;
              if (deferredValue != null) {
                await _consumeReportValue(
                  deferredValue,
                  deviceId: deviceId,
                  generation: generation,
                );
              }
            }
          }
          return;
        }
      }

      final frame = ReportChunkFrame.parse(value);
      _trace(
        'report[$generation]: frame revision=${frame.revision} '
        'index=${frame.index} count=${frame.chunkCount} '
        'bytes=${frame.payload.length}',
      );
      if (_fetchingReport) _chunkFrames.add(frame);
    } on FormatException catch (error) {
      if (generation == _connectionGeneration) {
        _trace('report[$generation]: invalid frame: ${error.message}');
        _setError('Invalid report from tester: ${error.message}');
      }
    } catch (error) {
      if (generation == _connectionGeneration) {
        _trace('report[$generation]: processing failed: $error');
        _setError('Could not process tester report: $error');
      }
    }
  }

  Future<ReportTransferDescriptor?> _readLatestReportDescriptor({
    required String deviceId,
    required int generation,
    required bool scheduledRefresh,
  }) async {
    final latest = await _ble.readCharacteristic(
      QualifiedCharacteristic(
        deviceId: deviceId,
        serviceId: _serviceUuid,
        characteristicId: _reportUuid,
      ),
    );
    if (generation != _connectionGeneration || !_reportSnapshotReady) {
      return null;
    }
    if (_isDirectReportJson(latest)) {
      _setReport(
        EtherGallopReport.fromBytes(latest),
        scheduledRefresh: scheduledRefresh,
      );
      return null;
    }

    final descriptor = ReportTransferDescriptor.parse(latest);
    _sessionReportRevision = descriptor.revision;
    _trace(
      'report[$generation]: fresh descriptor revision=${descriptor.revision} '
      'chunks=${descriptor.chunkCount} bytes=${descriptor.totalLength}',
    );
    return descriptor;
  }

  Future<void> _fetchLargeReport(
    ReportTransferDescriptor descriptor, {
    required String deviceId,
    required int generation,
    required int staleRetries,
    required bool scheduledRefresh,
  }) async {
    try {
      final report = await ReportTransfer.download(
        descriptor,
        staleRetries: staleRetries,
        isCurrent: () =>
            generation == _connectionGeneration && _reportSnapshotReady,
        notificationsReady: () => _reportNotificationsReady,
        sessionRevision: () => _sessionReportRevision,
        readLatestDescriptor: () => _readLatestReportDescriptor(
          deviceId: deviceId,
          generation: generation,
          scheduledRefresh: scheduledRefresh,
        ),
        requestChunk: (revision, index) => _requestReportChunk(
          revision: revision,
          index: index,
          deviceId: deviceId,
          generation: generation,
        ),
        trace: (message) => _trace('report[$generation]: $message'),
      );
      if (generation == _connectionGeneration &&
          _reportSnapshotReady &&
          report != null) {
        _setReport(report, scheduledRefresh: scheduledRefresh);
      }
    } on TimeoutException catch (error) {
      if (generation == _connectionGeneration && _reportSnapshotReady) {
        _trace('report[$generation]: timeout: ${error.message}');
        _setError(
          'Could not download the full tester report: ${error.message}',
        );
      }
    } catch (error) {
      if (generation == _connectionGeneration && _reportSnapshotReady) {
        _trace('report[$generation]: download failed: $error');
        _setError('Could not download the full tester report: $error');
      }
    }
  }

  Future<ReportChunkFrame> _requestReportChunk({
    required int revision,
    required int index,
    required String deviceId,
    required int generation,
  }) {
    var attempt = 0;
    return ReportProtocol.requestChunk(
      frames: _chunkFrames.stream,
      revision: revision,
      index: index,
      sendRequest: () async {
        if (generation != _connectionGeneration || !_reportSnapshotReady) {
          throw StateError('Report connection changed during transfer.');
        }
        attempt++;
        _trace(
          'report[$generation]: request revision=$revision '
          'index=$index attempt=$attempt',
        );
        await _ble.writeCharacteristicWithResponse(
          QualifiedCharacteristic(
            deviceId: deviceId,
            serviceId: _serviceUuid,
            characteristicId: _reportControlUuid,
          ),
          value: ReportProtocol.chunkRequest(revision, index),
        );
        _trace(
          'report[$generation]: write acknowledged index=$index attempt=$attempt',
        );
      },
      timeout: const Duration(seconds: 8),
      maxRetries: 2,
    );
  }

  @override
  Future<bool> startCapture() async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (!_captureSupported ||
        !_captureNotificationsReady ||
        _status != DeviceStatus.connected ||
        id == null) {
      _captureError = 'Capture is unavailable until its BLE stream is ready.';
      _scheduleCaptureNotify();
      return false;
    }
    if (_captureBusy) return false;
    _captureSettlingTimer?.cancel();
    _captureBusy = true;
    final operation = ++_captureOperation;
    _captureStopping = false;
    _captureAwaitingStartStatus = true;
    _captureReceiving = true;
    _captureProvisionalRecords.clear();
    _captureAssemblySession = null;
    _captureStore.resetForStart();
    _captureError = null;
    notifyListeners();
    try {
      await _ble
          .writeCharacteristicWithResponse(
            QualifiedCharacteristic(
              deviceId: id,
              serviceId: _serviceUuid,
              characteristicId: _commandUuid,
            ),
            value: utf8.encode('capture_start'),
          )
          .timeout(const Duration(seconds: 5));
      // A later stop or reconnect makes this start result invalid.
      if (generation != _connectionGeneration ||
          operation != _captureOperation) {
        return false;
      }
      await _readCaptureStatus(
        id: id,
        generation: generation,
      ).timeout(const Duration(seconds: 5));
      if (generation != _connectionGeneration ||
          operation != _captureOperation) {
        return false;
      }
      final started = _captureStatus?.active == true;
      if (!started) {
        _captureError =
            'Tester accepted start but did not report an active capture.';
      } else {
        _captureError = null;
      }
      if (operation == _captureOperation) {
        _captureBusy = false;
        _scheduleCaptureNotify();
      }
      return started;
    } catch (error) {
      if (generation == _connectionGeneration &&
          operation == _captureOperation) {
        _captureBusy = false;
        _captureAwaitingStartStatus = false;
        _captureProvisionalRecords.clear();
        _captureError = 'Could not start capture: $error';
        notifyListeners();
      }
      return false;
    }
  }

  @override
  Future<bool> stopCapture() async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected || id == null) return false;
    if (_captureStopping) return true;
    _captureStopping = true;
    final operation = ++_captureOperation;
    _captureReceiving = false;
    _captureBusy = true;
    _captureAwaitingStartStatus = false;
    _captureProvisionalRecords.clear();
    _resetCaptureReassembly(preserveCounters: true);
    _captureSettlingTimer?.cancel();
    _captureError = null;
    notifyListeners();
    var accepted = false;
    try {
      await _ble
          .writeCharacteristicWithResponse(
            QualifiedCharacteristic(
              deviceId: id,
              serviceId: _serviceUuid,
              characteristicId: _commandUuid,
            ),
            value: utf8.encode('capture_stop'),
          )
          .timeout(const Duration(seconds: 5));
      accepted =
          generation == _connectionGeneration && operation == _captureOperation;
      if (accepted) {
        await _readCaptureStatus(
          id: id,
          generation: generation,
        ).timeout(const Duration(seconds: 5));
        if (generation != _connectionGeneration ||
            operation != _captureOperation) {
          accepted = false;
        }
        if (_captureStatus?.active == true) {
          _captureError =
              'Tester accepted stop but still reports capture active.';
          accepted = false;
        }
      }
    } catch (error) {
      if (generation == _connectionGeneration &&
          operation == _captureOperation) {
        accepted = false;
        _captureError = 'Could not stop capture: $error';
      }
    } finally {
      if (generation == _connectionGeneration &&
          operation == _captureOperation) {
        _captureStopping = false;
        _captureBusy = false;
        _captureReceiving = _captureStatus?.active == true;
        _scheduleCaptureNotify();
        if (accepted) {
          final settledOperation = operation;
          _captureSettlingTimer = Timer(const Duration(milliseconds: 1200), () {
            if (generation == _connectionGeneration &&
                settledOperation == _captureOperation &&
                _status == DeviceStatus.connected) {
              unawaited(
                _readCaptureStatusSafely(id: id, generation: generation),
              );
            }
          });
        }
      }
    }
    return accepted;
  }

  @override
  Future<void> refreshCaptureStatus() async {
    final id = _activeDeviceId;
    if (id == null || _status != DeviceStatus.connected) return;
    await _readCaptureStatusSafely(id: id, generation: _connectionGeneration);
  }

  Future<void> _readCaptureStatusSafely({
    required String id,
    required int generation,
  }) async {
    final operation = _captureOperation;
    try {
      await _readCaptureStatus(
        id: id,
        generation: generation,
        operation: operation,
      ).timeout(const Duration(seconds: 5));
    } catch (error) {
      if (generation == _connectionGeneration &&
          operation == _captureOperation) {
        _captureError = 'Could not read capture status: $error';
        _scheduleCaptureNotify();
      }
      return;
    }
    if (generation == _connectionGeneration &&
        operation == _captureOperation &&
        _captureError?.startsWith('Could not read capture status:') == true) {
      _captureError = null;
      _scheduleCaptureNotify();
    }
  }

  Future<void> _readCaptureStatus({
    required String id,
    required int generation,
    int? operation,
  }) async {
    final currentOperation = operation ?? _captureOperation;
    if (!_captureSupported || generation != _connectionGeneration) return;
    _trace('capture[$generation]: reading status characteristic');
    final bytes = await _ble.readCharacteristic(
      QualifiedCharacteristic(
        deviceId: id,
        serviceId: _serviceUuid,
        characteristicId: _captureStatusUuid,
      ),
    );
    if (generation != _connectionGeneration ||
        currentOperation != _captureOperation ||
        _status != DeviceStatus.connected) {
      return;
    }
    if (bytes.length != 32) {
      _trace(
        'capture[$generation]: status read returned ${bytes.length} bytes; expected 32',
      );
      throw FormatException(
        'Capture status read returned ${bytes.length} bytes; expected 32. '
        'The BLE plugin must complete long GATT reads.',
      );
    }
    _trace('capture[$generation]: status read returned 32 bytes');
    final parsed = CaptureStatus.parse(bytes);
    final previousSession = _captureStatus?.sessionId;
    final sessionChanged = _captureAssemblySession != parsed.sessionId;
    if (sessionChanged) {
      _resetCaptureReassembly(
        preserveCounters: false,
        sessionId: parsed.sessionId,
      );
    }
    if (_captureAwaitingStartStatus &&
        previousSession != null &&
        previousSession != parsed.sessionId) {
      _captureStore.startReportedSession(id);
    }
    _captureStatus = parsed;
    if (_captureAwaitingStartStatus) {
      _captureAwaitingStartStatus = false;
      if (parsed.active && _captureReceiving) {
        for (final record in _captureProvisionalRecords) {
          if (record.sessionId == parsed.sessionId) {
            _appendCaptureRecord(record.record);
          }
        }
      }
      _captureProvisionalRecords.clear();
    }
    _scheduleCaptureNotify();
  }

  void _consumeCaptureFragment(List<int> bytes, {required int generation}) {
    if (generation != _connectionGeneration ||
        !_captureNotificationsReady ||
        !_captureReceiving ||
        !_captureSupported ||
        bytes.length < 16) {
      return;
    }
    final sessionId = ByteData.sublistView(Uint8List.fromList(bytes))
        .getUint32(2, Endian.little);
    final knownSession = _captureStatus?.sessionId;
    if (!_captureAwaitingStartStatus &&
        (_captureStatus?.active != true || knownSession != sessionId)) {
      return;
    }
    if (_captureAssemblySession != sessionId) {
      _captureStore.reassembler.reset(sessionId: sessionId);
      _captureAssemblySession = sessionId;
    }
    final records = _captureStore.reassembler.add(bytes);
    if (_captureAwaitingStartStatus) {
      // Retain early packets until status confirms their session ID.
      _captureProvisionalRecords.addAll(
        records.map((record) => (sessionId: sessionId, record: record)),
      );
      if (_captureProvisionalRecords.length > 256) {
        _captureProvisionalRecords.removeRange(
          0,
          _captureProvisionalRecords.length - 256,
        );
      }
    } else {
      if (_captureStatus?.active == true && knownSession != null) {
        for (final record in records) {
          _appendCaptureRecord(record);
        }
      }
    }
    _scheduleCaptureNotify();
  }

  void _appendCaptureRecord(CaptureRecord record) {
    _captureStore.add(record, deviceId: _activeDeviceId);
  }

  @override
  void clearCaptureRecords() {
    _captureStore.clear(deviceId: _activeDeviceId);
    _scheduleCaptureNotify();
  }

  void _scheduleCaptureNotify() {
    _captureNotifyTimer ??= Timer(const Duration(milliseconds: 100), () {
      _captureNotifyTimer = null;
      if (!_disposed) notifyListeners();
    });
  }

  bool _disposed = false;
  bool _captureReceiving = false;
  int? _captureAssemblySession;

  void _resetCaptureConnection() {
    _captureSettlingTimer?.cancel();
    _captureExpiryTimer?.cancel();
    _captureNotifyTimer?.cancel();
    _captureNotifyTimer = null;
    _captureSupported = false;
    _captureBusy = false;
    _captureStopping = false;
    _captureNotificationsReady = false;
    _captureReceiving = false;
    _captureAwaitingStartStatus = false;
    _captureProvisionalRecords.clear();
    _captureOperation++;
    _resetCaptureReassembly(preserveCounters: true);
    _captureError = null;
  }

  void _resetCaptureReassembly({
    required bool preserveCounters,
    int? sessionId,
  }) {
    _captureStore.resetReassembly(
      preserveCounters: preserveCounters,
      sessionId: sessionId,
    );
    _captureAssemblySession = sessionId;
  }

  @override
  Future<void> runDiagnostics() async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected ||
        id == null ||
        _diagnosticsRequested) {
      return;
    }
    final report = _report;
    if (report != null && report.version == 2) {
      if (!report.canRunDiagnostics) return;
      if (report.ipv4Configured) {
        _diagnosticsBeforeCommand[_DiagnosticFamily.ipv4] =
            _diagnosticsFingerprint(report.ipv4Diagnostics);
      }
      if (report.ipv6Configured) {
        _diagnosticsBeforeCommand[_DiagnosticFamily.ipv6] =
            _diagnosticsFingerprint(report.ipv6Diagnostics);
      }
    } else {
      _netdiagBeforeCommand = _diagnosticsFingerprint(report?.ipv4Diagnostics);
    }
    _diagnosticsRequested = true;
    _revisionBeforeCommand = report?.revision;
    final timeout = Timer(const Duration(seconds: 60), () {
      _finishDiagnosticsRequest();
      notifyListeners();
    });
    _diagnosticsTimeoutTimer = timeout;
    notifyListeners();
    try {
      await _ble.writeCharacteristicWithResponse(
        QualifiedCharacteristic(
          deviceId: id,
          serviceId: _serviceUuid,
          characteristicId: _commandUuid,
        ),
        value: utf8.encode('netdiag'),
      );
      if (generation != _connectionGeneration ||
          _diagnosticsTimeoutTimer != timeout) {
        return;
      }
      _errorMessage = null;
      notifyListeners();
    } catch (error) {
      if (generation == _connectionGeneration &&
          _diagnosticsTimeoutTimer == timeout) {
        _finishDiagnosticsRequest();
        _setError('Could not start diagnostics: $error');
      }
    }
  }

  @override
  Future<bool> ping(String host) =>
      _writeRouteProbeCommand('ping $host 64', host);

  @override
  Future<bool> startMtr(String host) =>
      _writeRouteProbeCommand('mtr $host', host);

  @override
  Future<bool> stopRouteProbe() async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected || id == null) {
      _setError('Connect to a tester before stopping MTR.');
      return false;
    }
    try {
      await _ble.writeCharacteristicWithResponse(
        QualifiedCharacteristic(
          deviceId: id,
          serviceId: _serviceUuid,
          characteristicId: _commandUuid,
        ),
        value: utf8.encode('stop'),
      );
      return generation == _connectionGeneration;
    } catch (error) {
      if (generation == _connectionGeneration) {
        _setError('Could not stop MTR: $error');
      }
      return false;
    }
  }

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
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected || id == null) {
      _setError('Connect to a tester before attempting to $action.');
      return false;
    }
    _connectivityActionBusy = true;
    notifyListeners();
    try {
      await _ble.writeCharacteristicWithResponse(
        QualifiedCharacteristic(
          deviceId: id,
          serviceId: _serviceUuid,
          characteristicId: _commandUuid,
        ),
        value: utf8.encode(command),
      );
      if (generation != _connectionGeneration) return false;
      _errorMessage = null;
      return true;
    } catch (error) {
      if (generation == _connectionGeneration) {
        _setError('Could not $action: $error');
      }
      return false;
    } finally {
      _connectivityActionBusy = false;
      notifyListeners();
    }
  }

  Future<bool> _writeRouteProbeCommand(String command, String host) async {
    final id = _activeDeviceId;
    final generation = _connectionGeneration;
    if (_status != DeviceStatus.connected || id == null) {
      _setError('Connect to a tester before starting a route probe.');
      return false;
    }
    if (!_validRouteProbeHost(host)) {
      _setError(
        'Enter an IPv4 address or DNS hostname (up to 253 characters).',
      );
      return false;
    }
    if (utf8.encode(command).length > _negotiatedAttMtu - 3) {
      _setError(
        'Destination is too long for the negotiated BLE MTU ($_negotiatedAttMtu bytes).',
      );
      return false;
    }
    if (_report?.routeProbeActive == true) {
      _setError('A route probe is already active on the tester.');
      return false;
    }
    try {
      await _ble.writeCharacteristicWithResponse(
        QualifiedCharacteristic(
          deviceId: id,
          serviceId: _serviceUuid,
          characteristicId: _commandUuid,
        ),
        value: utf8.encode(command),
      );
      if (generation != _connectionGeneration) return false;
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (error) {
      if (generation == _connectionGeneration) {
        _setError('Could not start route probe for $host: $error');
      }
      return false;
    }
  }

  bool _validRouteProbeHost(String host) {
    if (host.isEmpty || host.length > 253) return false;
    final labels = host.endsWith('.')
        ? host.substring(0, host.length - 1).split('.')
        : host.split('.');
    if (labels.isEmpty) return false;
    final labelPattern = RegExp(
      r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
    );
    return labels.every((label) => labelPattern.hasMatch(label));
  }

  void _setReport(EtherGallopReport report, {bool scheduledRefresh = false}) {
    final previousRevision = _report?.revision;
    if (previousRevision != null &&
        report.revision != previousRevision &&
        !_isNewerReportRevision(report.revision, previousRevision)) {
      _trace(
        'report: ignored old revision=${report.revision} '
        'current=$previousRevision',
      );
      return;
    }
    if (_diagnosticsRequested && report.version == 2) {
      if (!report.linkUp ||
          (report.revision != _revisionBeforeCommand &&
              _settleDiagnosticsFamilies(report))) {
        _finishDiagnosticsRequest();
      }
    } else if (_diagnosticsRequested &&
        report.revision != _revisionBeforeCommand &&
        report.ipv4Diagnostics != null &&
        _diagnosticsFingerprint(report.ipv4Diagnostics) !=
            _netdiagBeforeCommand) {
      _finishDiagnosticsRequest();
    }
    final diagnosticsReady =
        report.version == 1 && report.linkUp && report.ipv4Configured;
    final wasDiagnosticsReady = _reportedDiagnosticsReady;
    _reportedDiagnosticsReady = diagnosticsReady;
    _report = report;
    final fullName = report.data['deviceName'];
    if (fullName is String && fullName.isNotEmpty) _deviceName = fullName;
    _reportRefreshGeneration++;
    final refreshStartRevision = _scheduledRefreshStartRevision;
    final newerNotificationDuringRefresh =
        _refreshingReportSnapshot &&
        refreshStartRevision != null &&
        _isNewerReportRevision(report.revision, refreshStartRevision);
    _lastReportWasScheduledRefresh =
        scheduledRefresh || newerNotificationDuringRefresh;
    if (scheduledRefresh || newerNotificationDuringRefresh) {
      _scheduledRefreshSucceeded = true;
    }
    _errorMessage = null;
    notifyListeners();
    if (diagnosticsReady && wasDiagnosticsReady != true) {
      _maybeRunAutoDiagnostics();
    }
  }

  bool _isNewerReportRevision(int candidate, int current) {
    // The firmware revision wraps at 32 bits. Half-range ordering rejects old reports.
    final difference = (candidate - current) & 0xffffffff;
    return difference != 0 && difference < 0x80000000;
  }

  void _maybeRunAutoDiagnostics() {
    if (_status != DeviceStatus.connected ||
        _activeDeviceId == null ||
        _report?.linkUp != true ||
        _report?.version == 2 ||
        _report?.ipv4Configured != true ||
        _report?.ipv4Diagnostics != null ||
        _diagnosticsRequested) {
      return;
    }
    unawaited(runDiagnostics());
  }

  String? _diagnosticsFingerprint(Map<String, dynamic>? diagnostics) =>
      diagnostics == null ? null : jsonEncode(diagnostics);

  bool _settleDiagnosticsFamilies(EtherGallopReport report) {
    for (final family in _DiagnosticFamily.values) {
      if (!_diagnosticsBeforeCommand.containsKey(family)) continue;
      final configured = family == _DiagnosticFamily.ipv4
          ? report.ipv4Configured
          : report.ipv6Configured;
      final diagnostics = family == _DiagnosticFamily.ipv4
          ? report.ipv4Diagnostics
          : report.ipv6Diagnostics;
      final state = diagnostics?['state'];
      if (state == 'pending') {
        // A subsequent completion counts even if its measurements repeat.
        _diagnosticsBeforeCommand[family] = null;
      } else if ((!configured && state == 'notApplicable') ||
          (state == 'complete' &&
              _diagnosticsFingerprint(diagnostics) !=
                  _diagnosticsBeforeCommand[family])) {
        _diagnosticsBeforeCommand.remove(family);
      }
    }
    return _diagnosticsBeforeCommand.isEmpty;
  }

  void _finishDiagnosticsRequest() {
    _diagnosticsRequested = false;
    _diagnosticsTimeoutTimer?.cancel();
    _diagnosticsTimeoutTimer = null;
    _revisionBeforeCommand = null;
    _netdiagBeforeCommand = null;
    _diagnosticsBeforeCommand.clear();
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
    _disposed = true;
    _scanTimer?.cancel();
    _reconnectTimer?.cancel();
    _reportRefreshTimer?.cancel();
    _captureSettlingTimer?.cancel();
    _captureExpiryTimer?.cancel();
    _captureNotifyTimer?.cancel();
    _diagnosticsTimeoutTimer?.cancel();
    unawaited(_statusSubscription?.cancel());
    unawaited(_connectionEventsSubscription?.cancel());
    unawaited(_scanSubscription?.cancel());
    unawaited(_connectionSubscription?.cancel());
    unawaited(_reportSubscription?.cancel());
    unawaited(_captureSubscription?.cancel());
    unawaited(_chunkFrames.close());
    super.dispose();
  }
}
