part of 'ethergallop_ble_client.dart';

class _OtaTransfer {
  _OtaTransfer(this.client);
  final EtherGallopBleClient client;
  bool discovered = false;
  bool busy = false;
  final Stopwatch _otaPhaseClock = Stopwatch();
  double progress = 0;
  String? message;
  QualifiedCharacteristic? _otaControl;
  QualifiedCharacteristic? _otaData;
  QualifiedCharacteristic? _otaCompressedData;
  QualifiedCharacteristic? _otaStatusCharacteristic;
  OtaStatus? latestStatus;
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
  bool initialized = false;
  void reset() {
    initialized = false;
    _otaControl = null;
    _otaData = null;
    _otaCompressedData = null;
    _otaStatusCharacteristic = null;
    discovered = false;
    latestStatus = null;
  }

  Future<void> configure(
    String id,
    int generation,
    List<DiscoveredService> services,
  ) async {
    discovered = false;
    _otaControl = null;
    _otaData = null;
    _otaCompressedData = null;
    _otaStatusCharacteristic = null;
    final service = services.where((item) => item.serviceId == _otaServiceUuid);
    if (service.length != 1) {
      initialized = true;
      message = 'OTA unsupported: this tester has no OTA service.';
      client._changed();
      return;
    }
    try {
      final otaService = service.single;
      final control = otaService.characteristics.singleWhere(
        (item) => item.characteristicId == _otaControlUuid,
      );
      final data = otaService.characteristics.singleWhere(
        (item) => item.characteristicId == _otaDataUuid,
      );
      final status = otaService.characteristics.singleWhere(
        (item) => item.characteristicId == _otaStatusUuid,
      );
      final compressed = otaService.characteristics.where(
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
        if (generation != client._connectionGeneration) return;
        _acceptOtaStatus(statusNow);
      } catch (error) {
        if (generation != client._connectionGeneration) return;
        message = 'OTA Status read unavailable: $error';
      }
      if (busy &&
          _otaReceiving &&
          _otaDigest != null &&
          !_otaActivated &&
          !_otaCancelRequested &&
          id == _otaDeviceId &&
          generation == client._connectionGeneration) {
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        while (client.report?.identity == null &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          if (generation != client._connectionGeneration ||
              !_otaReceiving ||
              _otaCancelRequested) {
            return;
          }
        }
        if (client.report?.identity?.boardVersion !=
            _boardVersionBeforeUpdate) {
          throw StateError('Cannot confirm tester board for OTA resume.');
        }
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
      if (generation != client._connectionGeneration || _otaData == null) {
        return;
      }
      discovered = true;
      initialized = true;
      client._changed();
    } catch (error) {
      if (generation != client._connectionGeneration) return;
      discovered = false;
      message = 'Could not initialize OTA: $error';
      client._changed();
    }
  }

  void _acceptOtaStatus(OtaStatus status) {
    latestStatus = status;
    if (_otaSize != null && status.totalSize == _otaSize! && _otaSize! > 0) {
      progress = (status.committedOffset / _otaSize!).clamp(0, 1).toDouble();
    }
    if (status.hasError) {
      message = status.isKnownError
          ? 'OTA device error ${status.error}.'
          : 'Unsupported OTA error ${status.error}.';
    }
    client._changed();
  }

  Future<OtaStatus> _readOtaStatus() async {
    final characteristic = _otaStatusCharacteristic;
    if (characteristic == null) throw StateError('OTA Status is unavailable.');
    // The plugin delivers reads and 11-byte notifications on the same stream.
    // Poll full status so a summary cannot satisfy a read for verification.
    final generation = client._connectionGeneration;
    final bytes = await client._ble.readCharacteristic(characteristic);
    if (generation != client._connectionGeneration ||
        !identical(characteristic, _otaStatusCharacteristic)) {
      throw StateError('Connection changed during OTA Status read.');
    }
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
      final generation = client._connectionGeneration;
      try {
        final status = await _readOtaStatus();
        if (generation == client._connectionGeneration && discovered) {
          return status;
        }
      } catch (error) {
        if (error.toString().contains('expected 43')) rethrow;
        client._trace(
          'OTA Status read raced with disconnect; retrying: $error',
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    throw TimeoutException('Could not read OTA Status after reconnect.');
  }

  Future<void> _writeOtaControl(List<int> value) async {
    final characteristic = _otaControl;
    if (characteristic == null) throw StateError('OTA Control is unavailable.');
    if (characteristic.deviceId != _otaDeviceId ||
        client._securedGeneration != client._connectionGeneration) {
      throw StateError('The OTA tester connection changed.');
    }
    await client._ble.writeCharacteristicWithResponse(
      characteristic,
      value: value,
    );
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
      if (client._status == DeviceStatus.connected &&
          client._securedGeneration == client._connectionGeneration) {
        OtaStatus? status;
        try {
          status = await _readOtaStatus();
        } catch (error) {
          client._trace('OTA Status read retry: $error');
        }
        if (status != null) {
          _acceptOtaStatus(status);
          if (!status.isKnownError) {
            throw StateError('Unsupported OTA error ${status.error}.');
          }
          if (status.hasError) {
            throw StateError('OTA device error ${status.error}.');
          }
          if (!status.isKnownState) {
            throw StateError('Unsupported OTA state ${status.state}.');
          }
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
      if (client._activeDeviceId != null &&
          client._activeDeviceId != _otaDeviceId) {
        throw StateError('The connected tester changed during the update.');
      }
      if (client._status == DeviceStatus.connected &&
          client._securedGeneration == client._connectionGeneration &&
          discovered &&
          _otaData != null) {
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
      var generation = client._connectionGeneration;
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
            generation != client._connectionGeneration) {
          lastCommittedOffset = offset;
          commitDeadline = DateTime.now().add(commitTimeout);
        }
        if (DateTime.now().isAfter(commitDeadline)) {
          throw TimeoutException('Timed out waiting for OTA bytes to commit.');
        }
        if (generation == client._connectionGeneration &&
            offset < acceptedOffset) {
          await Future<void>.delayed(commitPollInterval);
          continue;
        }

        generation = client._connectionGeneration;
        acceptedOffset = offset;
        final maxPayload = (client._negotiatedAttMtu - 7).clamp(1, 508).toInt();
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
          if (generation != client._connectionGeneration ||
              characteristic == null) {
            break;
          }
          if (chunk.isEmpty) {
            throw StateError('Firmware file ended before its declared size.');
          }
          try {
            await client._ble.writeCharacteristicWithResponse(
              characteristic,
              value: OtaProtocol.dataValue(acceptedOffset, chunk),
            );
            acceptedOffset += chunk.length;
          } catch (error) {
            client._trace(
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
        !discovered ||
        generation != client._connectionGeneration) {
      return;
    }
    final id = client._activeDeviceId!;
    client._trace(
      'OTA cursor stalled or unavailable; reconnecting for a checkpoint.',
    );
    const timeout = Duration(seconds: 5);
    await ReactiveBlePlatform.instance.disconnectDevice(id).timeout(timeout);
    final deadline = DateTime.now().add(timeout);
    while (discovered && generation == client._connectionGeneration) {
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
      final readGeneration = client._connectionGeneration;
      if (!discovered ||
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
        if (readGeneration != client._connectionGeneration || !discovered) {
          continue;
        }
      }
      final characteristic = _otaCompressedData!;
      late final OtaCursor cursor;
      try {
        cursor = OtaCursor.parse(
          await client._ble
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
      if (readGeneration != client._connectionGeneration || !discovered) {
        continue;
      }
      if (cursor.consumed > encoded.length) {
        throw StateError('Tester reported an invalid compressed OTA cursor.');
      }
      if (cursor.checkpoint == encoded.length) {
        final status = await _readOtaStatusAfterReconnect();
        if (readGeneration != client._connectionGeneration || !discovered) {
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
        if (generation != client._connectionGeneration || !discovered) {
          break;
        }
        final end = (sentThrough + client._otaCompressedPayloadLimit).clamp(
          0,
          encoded.length,
        );
        if (!tracedFirstWrite) {
          tracedFirstWrite = true;
          client._trace(
            'OTA phase first compressed Data write: ${_otaPhaseClock.elapsedMilliseconds} ms.',
          );
        }
        try {
          await client._ble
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

  Future<void> startFirmwareUpdate(String path) async {
    if (busy || _otaCancelRequested) {
      throw StateError('A firmware update is already active.');
    }
    if (!client.otaSupported ||
        client._securedGeneration != client._connectionGeneration) {
      throw StateError('Connect to an OTA-capable tester first.');
    }
    final boardVersion = client._report?.identity?.boardVersion;
    final boardId = switch (boardVersion) {
      'v0.67-YB' => 1,
      'dev-WS-S3-ETH' => 2,
      _ => null,
    };
    if (boardId == null) {
      throw StateError('Unsupported board version: $boardVersion.');
    }
    final generation = client._connectionGeneration;
    final useCompression = _otaCompressedData != null;
    _otaDeviceId = client._activeDeviceId;
    _firmwareVersionBeforeUpdate = client._report?.identity?.firmwareVersion;
    _boardVersionBeforeUpdate = boardVersion;
    _otaPhaseClock
      ..reset()
      ..start();
    busy = true;
    _otaOperationStopped = Completer<void>();
    _otaActivated = false;
    _otaReceiving = false;
    _otaActivationOutcomeUnknown = false;
    _otaGenerationBeforeActivation = null;
    progress = 0;
    message = 'Preparing firmware transfer.';
    client._changed();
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
      if (generation != client._connectionGeneration || !discovered) {
        throw StateError('Tester disconnected during firmware preparation.');
      }
      client._trace(
        'OTA phase prepare: ${_otaPhaseClock.elapsedMilliseconds} ms; encoded=${encoded?.length ?? size} bytes.',
      );
      _otaPath = path;
      _otaBoardId = boardId;
      _otaSize = size;
      _otaDigest = digest;
      _otaEncodedImage = encoded;
      final current = await _readOtaStatus();
      if (generation != client._connectionGeneration ||
          !discovered ||
          client.report?.identity?.boardVersion != boardVersion) {
        throw StateError('Tester changed during firmware preparation.');
      }
      if (!current.bootConfirmed) {
        throw StateError('Tester boot is not confirmed yet.');
      }
      if (current.state == 4) {
        throw StateError('Tester is already activating firmware.');
      }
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
      client._trace(
        'OTA phase START ready: ${_otaPhaseClock.elapsedMilliseconds} ms.',
      );
      message = 'Transferring firmware.';
      client._changed();
      await _sendOtaImage();
      client._trace(
        'OTA phase raw image committed: ${_otaPhaseClock.elapsedMilliseconds} ms.',
      );
      await _waitForOtaState({1}, const Duration(seconds: 5));
      if ((latestStatus?.committedOffset ?? 0) != size) {
        throw StateError('Committed offset does not match the firmware size.');
      }
      client._trace(
        'OTA phase END sent: ${_otaPhaseClock.elapsedMilliseconds} ms.',
      );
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
      client._trace(
        'OTA phase verified: ${_otaPhaseClock.elapsedMilliseconds} ms.',
      );
      _otaReceiving = false;
      message = 'Firmware verified. Restarting tester.';
      client._changed();
      if (_otaCancelRequested) throw StateError('Firmware update cancelled.');
      _otaActivated = true;
      _otaGenerationBeforeActivation = client._connectionGeneration;
      _otaActivationOutcomeUnknown = true;
      try {
        client._trace(
          'OTA phase ACTIVATE sent: ${_otaPhaseClock.elapsedMilliseconds} ms.',
        );
        await _writeOtaControl([OtaProtocol.activate]);
        _otaActivationOutcomeUnknown = false;
        client._trace(
          'OTA phase activation acknowledged: ${_otaPhaseClock.elapsedMilliseconds} ms.',
        );
      } catch (error) {
        client._trace('OTA activation response unresolved: $error');
      }
      final deadline = DateTime.now().add(const Duration(seconds: 150));
      while (DateTime.now().isBefore(deadline)) {
        if (client._connectionGeneration > _otaGenerationBeforeActivation! &&
            client._status == DeviceStatus.connected &&
            client._activeDeviceId == _otaDeviceId &&
            initialized &&
            client._report?.identity != null) {
          if (!client.otaSupported) {
            final version = client._report?.identity?.firmwareVersion;
            final board = client._report?.identity?.boardVersion;
            if (board != _boardVersionBeforeUpdate) {
              message =
                  'Firmware update failed: tester board identity changed.';
            } else if (version == _firmwareVersionBeforeUpdate) {
              message =
                  'Rollback likely: previous firmware version $version is running.';
            } else if (version is String && version.isNotEmpty) {
              message =
                  'Firmware version $version is running; OTA boot confirmation is unavailable.';
            } else {
              message =
                  'Post-boot outcome indeterminate: OTA Status is unavailable.';
            }
            break;
          }
          try {
            final postBoot = await _readOtaStatus();
            _acceptOtaStatus(postBoot);
            if (postBoot.bootConfirmed) {
              final version = client._report?.identity?.firmwareVersion;
              final board = client._report?.identity?.boardVersion;
              if (board != _boardVersionBeforeUpdate) {
                message =
                    'Firmware update failed: tester board identity changed.';
              } else if (version is String &&
                  version.isNotEmpty &&
                  version != _firmwareVersionBeforeUpdate) {
                message = 'Firmware update confirmed: $version.';
                client._trace(
                  'OTA phase boot confirmed: ${_otaPhaseClock.elapsedMilliseconds} ms.',
                );
              } else {
                message = 'Update outcome indeterminate: firmware version did not change.';
              }
              break;
            }
          } catch (error) {
            client._trace('OTA post-boot check retry: $error');
          }
        }
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (message == 'Firmware verified. Restarting tester.') {
        message = _otaActivationOutcomeUnknown
            ? 'Activation outcome unknown; reconnect and inspect firmware status.'
            : 'Tester did not reconnect to confirm the new firmware.';
      }
    } catch (error) {
      if (_otaCancelRequested) {
        message = 'Firmware update cancelled.';
      } else {
        message = 'Firmware update failed: $error';
        rethrow;
      }
    } finally {
      _otaReceiving = false;
      _otaEncodedImage = null;
      _otaPhaseClock.stop();
      busy = false;
      if (!(_otaOperationStopped?.isCompleted ?? true)) {
        _otaOperationStopped!.complete();
      }
      client._changed();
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

  Future<void> cancelFirmwareUpdate() async {
    if (!busy || _otaActivated || _otaCancelRequested) return;
    final transferStarted = _otaReceiving;
    _otaCancelRequested = true;
    try {
      await _otaOperationStopped!.future;
      if (!transferStarted) return;
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(deadline) &&
          !(client._status == DeviceStatus.connected &&
              client._activeDeviceId == _otaDeviceId &&
              client._securedGeneration == client._connectionGeneration &&
              discovered &&
              _otaControl != null)) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (client._status == DeviceStatus.connected &&
          client._activeDeviceId == _otaDeviceId &&
          discovered) {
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
        message = status.state == 3
            ? 'Update cancelled before activation; verified firmware remains inactive.'
            : 'Firmware update cancelled.';
      } else {
        message = 'Cancellation pending; reconnect and inspect OTA Status.';
      }
    } catch (error) {
      message =
          'Could not confirm cancellation; inspect OTA Status after reconnect: $error';
    } finally {
      _otaCancelRequested = false;
      client._changed();
    }
  }
}
