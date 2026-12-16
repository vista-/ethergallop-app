part of 'ethergallop_ble_client.dart';

class _CaptureTransport {
  _CaptureTransport(this.client);
  final EtherGallopBleClient client;
  bool supported = false;
  bool busy = false;
  bool _captureStopping = false;
  bool _captureNotificationsReady = false;
  bool _captureAwaitingStartStatus = false;
  CaptureStatus? latestStatus;
  String? lastError;
  final CaptureStore store = CaptureStore();
  final List<({int sessionId, CaptureRecord record})>
  _captureProvisionalRecords = [];
  int _captureOperation = 0;
  Timer? _captureNotifyTimer;
  Timer? _captureSettlingTimer;
  Timer? _captureExpiryTimer;
  StreamSubscription<CharacteristicValue>? _captureSubscription;

  void reset() {
    unawaited(_captureSubscription?.cancel());
    _captureSubscription = null;
    _captureNotifyTimer?.cancel();
    _captureNotifyTimer = null;
    _resetCaptureConnection();
  }

  Future<void> configure(
    String id,
    int generation,
    DiscoveredService service,
  ) async {
    final status = service.characteristics.where(
      (c) => c.characteristicId == _captureStatusUuid,
    );
    final captureStream = service.characteristics.where(
      (item) => item.characteristicId == _captureStreamUuid,
    );
    final captureStatusFound = status.length == 1 && status.single.isReadable;
    final captureStreamFound = captureStream.length == 1;
    final captureStreamNotifiable =
        captureStreamFound && captureStream.single.isNotifiable;
    supported =
        captureStatusFound && captureStreamFound && captureStreamNotifiable;
    client._trace(
      'configure[$generation]: captureSupported=$supported '
      'statusUUIDfound=$captureStatusFound '
      'streamUUIDfound=$captureStreamFound '
      'streamNotifiable=$captureStreamNotifiable',
    );
    if (supported) {
      final discovered = captureStream.single;
      final streamInstance = CharacteristicInstance(
        deviceId: id,
        serviceId: discovered.serviceId,
        serviceInstanceId: service.serviceInstanceId,
        characteristicId: discovered.characteristicId,
        characteristicInstanceId: discovered.characteristicInstanceId,
      );
      _captureSubscription = client._ble.characteristicValueStream
          .where((update) => update.characteristic == streamInstance)
          .listen(
            (update) {
              try {
                _consumeCaptureFragment(
                  update.result.dematerialize(),
                  generation: generation,
                );
              } catch (error) {
                if (generation == client._connectionGeneration) {
                  lastError = 'Could not receive capture data: $error';
                  _captureNotificationsReady = false;
                  _captureReceiving = false;
                  busy = false;
                  _captureExpiryTimer?.cancel();
                  unawaited(_captureSubscription?.cancel());
                  _scheduleCaptureNotify();
                }
              }
            },
            onError: (Object error) {
              if (generation == client._connectionGeneration) {
                lastError = 'Capture stream disconnected: $error';
                _captureNotificationsReady = false;
                _captureReceiving = false;
                busy = false;
                _captureExpiryTimer?.cancel();
                unawaited(_captureSubscription?.cancel());
                _scheduleCaptureNotify();
              }
            },
          );
      try {
        client._trace(
          'configure[$generation]: enabling capture stream notifications',
        );
        await ReactiveBlePlatform.instance
            .subscribeToNotifications(streamInstance)
            .first
            .timeout(const Duration(seconds: 5));
        if (generation == client._connectionGeneration &&
            client._status == DeviceStatus.connected) {
          _captureNotificationsReady = true;
          client._trace(
            'configure[$generation]: capture stream notifications acknowledged',
          );
          _captureExpiryTimer?.cancel();
          _captureExpiryTimer = Timer.periodic(const Duration(seconds: 1), (_) {
            final before = store.reassembler.discardedBatches;
            store.reassembler.expire();
            if (before != store.reassembler.discardedBatches) {
              _scheduleCaptureNotify();
            }
          });
          await refreshCaptureStatus();
        }
      } catch (error) {
        client._trace(
          'configure[$generation]: capture notification setup failed: $error',
        );
        _captureNotificationsReady = false;
        lastError = 'Could not enable capture notifications: $error';
        await _captureSubscription?.cancel();
        _captureSubscription = null;
        client._changed();
      }
    } else {
      latestStatus = null;
    }
  }

  Future<bool> startCapture() async {
    final id = client._activeDeviceId;
    final generation = client._connectionGeneration;
    if (!supported ||
        !_captureNotificationsReady ||
        client._status != DeviceStatus.connected ||
        id == null) {
      lastError = 'Capture is unavailable until its BLE stream is ready.';
      _scheduleCaptureNotify();
      return false;
    }
    if (busy) return false;
    _captureSettlingTimer?.cancel();
    busy = true;
    final operation = ++_captureOperation;
    _captureStopping = false;
    _captureAwaitingStartStatus = true;
    _captureReceiving = true;
    _captureProvisionalRecords.clear();
    _captureAssemblySession = null;
    store.resetForStart();
    lastError = null;
    client._changed();
    try {
      await client._ble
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
      if (generation != client._connectionGeneration ||
          operation != _captureOperation) {
        return false;
      }
      await _readCaptureStatus(
        id: id,
        generation: generation,
      ).timeout(const Duration(seconds: 5));
      if (generation != client._connectionGeneration ||
          operation != _captureOperation) {
        return false;
      }
      final started = latestStatus?.active == true;
      if (!started) {
        lastError =
            'Tester accepted start but did not report an active capture.';
      } else {
        lastError = null;
      }
      if (operation == _captureOperation) {
        busy = false;
        _scheduleCaptureNotify();
      }
      return started;
    } catch (error) {
      if (generation == client._connectionGeneration &&
          operation == _captureOperation) {
        busy = false;
        _captureAwaitingStartStatus = false;
        _captureProvisionalRecords.clear();
        lastError = 'Could not start capture: $error';
        client._changed();
      }
      return false;
    }
  }

  Future<bool> stopCapture() async {
    final id = client._activeDeviceId;
    final generation = client._connectionGeneration;
    if (client._status != DeviceStatus.connected || id == null) return false;
    if (_captureStopping) return true;
    _captureStopping = true;
    final operation = ++_captureOperation;
    _captureReceiving = false;
    busy = true;
    _captureAwaitingStartStatus = false;
    _captureProvisionalRecords.clear();
    _resetCaptureReassembly(preserveCounters: true);
    _captureSettlingTimer?.cancel();
    lastError = null;
    client._changed();
    var accepted = false;
    try {
      await client._ble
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
          generation == client._connectionGeneration &&
          operation == _captureOperation;
      if (accepted) {
        await _readCaptureStatus(
          id: id,
          generation: generation,
        ).timeout(const Duration(seconds: 5));
        if (generation != client._connectionGeneration ||
            operation != _captureOperation) {
          accepted = false;
        }
        if (latestStatus?.active == true) {
          lastError = 'Tester accepted stop but still reports capture active.';
          accepted = false;
        }
      }
    } catch (error) {
      if (generation == client._connectionGeneration &&
          operation == _captureOperation) {
        accepted = false;
        lastError = 'Could not stop capture: $error';
      }
    } finally {
      if (generation == client._connectionGeneration &&
          operation == _captureOperation) {
        _captureStopping = false;
        busy = false;
        _captureReceiving = latestStatus?.active == true;
        _scheduleCaptureNotify();
        if (accepted) {
          final settledOperation = operation;
          _captureSettlingTimer = Timer(const Duration(milliseconds: 1200), () {
            if (generation == client._connectionGeneration &&
                settledOperation == _captureOperation &&
                client._status == DeviceStatus.connected) {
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

  Future<void> refreshCaptureStatus() async {
    final id = client._activeDeviceId;
    if (id == null || client._status != DeviceStatus.connected) return;
    await _readCaptureStatusSafely(
      id: id,
      generation: client._connectionGeneration,
    );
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
      if (generation == client._connectionGeneration &&
          operation == _captureOperation) {
        lastError = 'Could not read capture status: $error';
        _scheduleCaptureNotify();
      }
      return;
    }
    if (generation == client._connectionGeneration &&
        operation == _captureOperation &&
        lastError?.startsWith('Could not read capture status:') == true) {
      lastError = null;
      _scheduleCaptureNotify();
    }
  }

  Future<void> _readCaptureStatus({
    required String id,
    required int generation,
    int? operation,
  }) async {
    final currentOperation = operation ?? _captureOperation;
    if (!supported || generation != client._connectionGeneration) {
      return;
    }
    client._trace('capture[$generation]: reading status characteristic');
    final bytes = await client._ble.readCharacteristic(
      QualifiedCharacteristic(
        deviceId: id,
        serviceId: _serviceUuid,
        characteristicId: _captureStatusUuid,
      ),
    );
    if (generation != client._connectionGeneration ||
        currentOperation != _captureOperation ||
        client._status != DeviceStatus.connected) {
      return;
    }
    if (bytes.length != 32) {
      client._trace(
        'capture[$generation]: status read returned ${bytes.length} bytes; expected 32',
      );
      throw FormatException(
        'Capture status read returned ${bytes.length} bytes; expected 32. '
        'The BLE plugin must complete long GATT reads.',
      );
    }
    client._trace('capture[$generation]: status read returned 32 bytes');
    final parsed = CaptureStatus.parse(bytes);
    final previousSession = latestStatus?.sessionId;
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
      store.startReportedSession(id);
    }
    latestStatus = parsed;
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
    if (generation != client._connectionGeneration ||
        !_captureNotificationsReady ||
        !_captureReceiving ||
        !supported ||
        bytes.length < 16) {
      return;
    }
    final sessionId = ByteData.sublistView(Uint8List.fromList(bytes))
        .getUint32(2, Endian.little);
    final knownSession = latestStatus?.sessionId;
    if (!_captureAwaitingStartStatus &&
        (latestStatus?.active != true || knownSession != sessionId)) {
      return;
    }
    if (_captureAssemblySession != sessionId) {
      store.reassembler.reset(sessionId: sessionId);
      _captureAssemblySession = sessionId;
    }
    final records = store.reassembler.add(bytes);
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
      if (latestStatus?.active == true && knownSession != null) {
        for (final record in records) {
          _appendCaptureRecord(record);
        }
      }
    }
    _scheduleCaptureNotify();
  }

  void _appendCaptureRecord(CaptureRecord record) {
    store.add(record, deviceId: client._activeDeviceId);
  }

  void clearCaptureRecords() {
    store.clear(deviceId: client._activeDeviceId);
    _scheduleCaptureNotify();
  }

  void _scheduleCaptureNotify() {
    _captureNotifyTimer ??= Timer(const Duration(milliseconds: 100), () {
      _captureNotifyTimer = null;
      if (!client._disposed) client._changed();
    });
  }

  bool _captureReceiving = false;
  int? _captureAssemblySession;

  void _resetCaptureConnection() {
    _captureSettlingTimer?.cancel();
    _captureExpiryTimer?.cancel();
    _captureNotifyTimer?.cancel();
    _captureNotifyTimer = null;
    supported = false;
    busy = false;
    _captureStopping = false;
    _captureNotificationsReady = false;
    _captureReceiving = false;
    _captureAwaitingStartStatus = false;
    _captureProvisionalRecords.clear();
    _captureOperation++;
    _resetCaptureReassembly(preserveCounters: true);
    lastError = null;
  }

  void _resetCaptureReassembly({
    required bool preserveCounters,
    int? sessionId,
  }) {
    store.resetReassembly(
      preserveCounters: preserveCounters,
      sessionId: sessionId,
    );
    _captureAssemblySession = sessionId;
  }
}
