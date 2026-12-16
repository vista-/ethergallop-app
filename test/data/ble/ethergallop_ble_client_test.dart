import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ethergallop/data/ble/ble_permission_gate.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/data/ble/ota_protocol.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reactive_ble_platform_interface/reactive_ble_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _serviceId = '7B9E4D4E-1A6B-4E81-9A6D-454748000001';
const _reportId = '7B9E4D4E-1A6B-4E81-9A6D-454748000002';
const _commandId = '7B9E4D4E-1A6B-4E81-9A6D-454748000003';
const _reportControlId = '7B9E4D4E-1A6B-4E81-9A6D-454748000004';
const _captureStatusId = '7B9E4D4E-1A6B-4E81-9A6D-454748000005';
const _captureStreamId = '7B9E4D4E-1A6B-4E81-9A6D-454748000006';
const _otaServiceId = OtaProtocol.serviceId;
const _otaControlId = OtaProtocol.controlId;
const _otaDataId = OtaProtocol.dataId;
const _otaStatusId = OtaProtocol.statusId;
final _otaCompressedDataUuid = Uuid.parse(OtaProtocol.compressedDataId);
const _reportJson =
    '{"version":1,"revision":12,"data":{"linkUp":true,"ipv4Configured":true}}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReactiveBlePlatform previousPlatform;

  setUp(() {
    previousPlatform = ReactiveBlePlatform.instance;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ReactiveBlePlatform.instance = previousPlatform;
  });

  test(
    'OTA sends, verifies, activates, and checks a fresh postboot report',
    () async {
      final platform = _FakeReactiveBlePlatform()
        ..otaCharacteristicsPresent = true;
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
        ..reportJson = jsonEncode({
          'version': 1,
          'revision': 12,
          'data': {
            'linkUp': true,
            'ipv4Configured': true,
            'boardVersion': 'dev-WS-S3-ETH',
            'firmwareVersion': 'v0.0.0-old0001',
          },
        });
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      addTearDown(client.dispose);
      addTearDown(platform.close);
      final temp = await Directory.systemTemp.createTemp('ethergallop-ota-');
      addTearDown(() => temp.delete(recursive: true));
      final firmware = File('${temp.path}/test.bin');
      final image = [1, 2, 3, 4, 5, 6, 7];
      await firmware.writeAsBytes(image);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, 12);
      expect(client.otaSupported, isTrue);

      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 20));

      expect(ble.otaControls.map((value) => value.first), [1, 2, 3]);
      expect(ble.otaCompressedWrites, isEmpty);
      expect(ble.otaDataWrites, hasLength(1));
      expect(ble.otaDataWrites.single, [0, 0, 0, 0, ...image]);
      expect(ble.otaDigestMatched, isTrue);
      expect(client.report?.data['firmwareVersion'], 'v0.0.0-new0002');
      expect(client.otaMessage, contains('confirmed'));
      expect(client.otaProgress, 1);
    },
  );

  test(
    'OTA polls Status and checks the flashed digest before activation',
    () async {
      final platform = _FakeReactiveBlePlatform()
        ..otaCharacteristicsPresent = true;
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
        ..corruptOtaFlashedDigest = true
        ..reportJson = jsonEncode({
          'version': 1,
          'revision': 12,
          'data': {
            'linkUp': true,
            'ipv4Configured': true,
            'boardVersion': 'dev-WS-S3-ETH',
            'firmwareVersion': 'v0.0.0-old0001',
          },
        });
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      addTearDown(client.dispose);
      addTearDown(platform.close);
      final temp = await Directory.systemTemp.createTemp(
        'ethergallop-ota-poll-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final firmware = File('${temp.path}/test.bin')
        ..writeAsBytesSync([1, 2, 3]);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, 12);

      await expectLater(
        client.startFirmwareUpdate(firmware.path),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Flashed SHA-256 does not match the firmware file.',
          ),
        ),
      );
      expect(ble.otaControls.map((value) => value.first), [
        OtaProtocol.start,
        OtaProtocol.end,
      ]);

      ble.corruptOtaFlashedDigest = false;
      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 20));

      expect(ble.otaControls.last, [OtaProtocol.activate]);
      expect(client.otaMessage, 'Firmware update confirmed: v0.0.0-new0002.');
      expect(platform.otaNotificationsEnabled, isFalse);
    },
  );

  test('OTA cancellation after disconnect resumes Status and aborts', () async {
    final platform = _FakeReactiveBlePlatform()
      ..otaCharacteristicsPresent = true;
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform)
      ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
      ..disconnectAfterOtaData = true
      ..reportJson = jsonEncode({
        'version': 1,
        'revision': 12,
        'data': {
          'linkUp': true,
          'ipv4Configured': true,
          'boardVersion': 'dev-WS-S3-ETH',
          'firmwareVersion': 'v0.0.0-old0001',
        },
      });
    final client = EtherGallopBleClient(
      ble: ble,
      permissionGate: _FakeBlePermissionGate()..granted = true,
    );
    addTearDown(client.dispose);
    addTearDown(platform.close);
    final temp = await Directory.systemTemp.createTemp(
      'ethergallop-ota-cancel-',
    );
    addTearDown(() => temp.delete(recursive: true));
    final firmware = File('${temp.path}/test.bin')..writeAsBytesSync([1, 2, 3]);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await _waitForReportRevision(client, 12);
    final update = client.startFirmwareUpdate(firmware.path);
    await ble.otaDataStarted.future.timeout(const Duration(seconds: 2));
    final reconnecting = DateTime.now().add(const Duration(seconds: 1));
    while (client.status != DeviceStatus.reconnecting &&
        DateTime.now().isBefore(reconnecting)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(client.status, DeviceStatus.reconnecting);

    await client.cancelFirmwareUpdate().timeout(const Duration(seconds: 12));
    await update.timeout(const Duration(seconds: 2));
    expect(
      ble.otaControls.map((value) => value.first),
      contains(OtaProtocol.abort),
    );
    expect(client.otaMessage, 'Firmware update cancelled.');
  });

  test(
    'OTA reports rollback when old firmware returns without OTA Status',
    () async {
      final platform = _FakeReactiveBlePlatform()
        ..otaCharacteristicsPresent = true;
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
        ..removeOtaAfterActivation = true
        ..keepOldVersionAfterActivation = true
        ..reportJson = jsonEncode({
          'version': 1,
          'revision': 12,
          'data': {
            'linkUp': true,
            'ipv4Configured': true,
            'boardVersion': 'dev-WS-S3-ETH',
            'firmwareVersion': 'v0.0.0-old0001',
          },
        });
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      addTearDown(client.dispose);
      addTearDown(platform.close);
      final temp = await Directory.systemTemp.createTemp(
        'ethergallop-ota-rollback-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final firmware = File('${temp.path}/test.bin')
        ..writeAsBytesSync([1, 2, 3]);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, 12);
      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 15));

      expect(
        ble.otaControls.map((value) => value.first),
        contains(OtaProtocol.activate),
      );
      expect(client.otaSupported, isFalse);
      expect(client.otaMessage, contains('Rollback likely'));
    },
  );

  test('OTA reconnect resumes from the committed offset', () async {
    final platform = _FakeReactiveBlePlatform()
      ..otaCharacteristicsPresent = true;
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform)
      ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
      ..disconnectAfterOtaData = true
      ..reportJson = jsonEncode({
        'version': 1,
        'revision': 12,
        'data': {
          'linkUp': true,
          'ipv4Configured': true,
          'boardVersion': 'dev-WS-S3-ETH',
          'firmwareVersion': 'v0.0.0-old0001',
        },
      });
    final client = EtherGallopBleClient(
      ble: ble,
      permissionGate: _FakeBlePermissionGate()..granted = true,
    );
    addTearDown(client.dispose);
    addTearDown(platform.close);
    final temp = await Directory.systemTemp.createTemp(
      'ethergallop-ota-resume-',
    );
    addTearDown(() => temp.delete(recursive: true));
    final image = List<int>.generate(600, (index) => index & 0xff);
    final firmware = File('${temp.path}/test.bin')..writeAsBytesSync(image);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await _waitForReportRevision(client, 12);
    await client
        .startFirmwareUpdate(firmware.path)
        .timeout(const Duration(seconds: 20));

    final offsets = ble.otaDataWrites
        .map(
          (write) =>
              ByteData.sublistView(Uint8List.fromList(write))
                  .getUint32(0, Endian.little),
        )
        .toList();
    // The negotiated MTU is 517, leaving 510 bytes after the four-byte offset.
    expect(offsets, [0, 510]);
    expect(ble.otaControls.map((value) => value.first), [1, 1, 2, 3]);
    expect(ble.otaDigestMatched, isTrue);
    expect(client.otaMessage, contains('confirmed'));
  });

  test(
    'OTA batches writes and retries a rejected chunk after polling',
    () async {
      final platform = _FakeReactiveBlePlatform()
        ..otaCharacteristicsPresent = true;
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
        ..commitOtaOnRead = true
        ..rejectOtaOffsetOnce = 1020
        ..reportJson = jsonEncode({
          'version': 1,
          'revision': 12,
          'data': {
            'linkUp': true,
            'ipv4Configured': true,
            'boardVersion': 'dev-WS-S3-ETH',
            'firmwareVersion': 'v0.0.0-old0001',
          },
        });
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      addTearDown(client.dispose);
      addTearDown(platform.close);
      final temp = await Directory.systemTemp.createTemp(
        'ethergallop-ota-batch-',
      );
      addTearDown(() => temp.delete(recursive: true));
      const imageSize = 510 * 9 + 1;
      final firmware = File('${temp.path}/test.bin')
        ..writeAsBytesSync(
          List<int>.generate(imageSize, (index) => index & 0xff),
        );

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, 12);
      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 20));

      expect(ble.rejectOtaOffsetOnce, isNull);
      expect(ble.otaCommitOffsets, [1020, 3060, imageSize]);
      expect(ble.otaDigestMatched, isTrue);
      expect(platform.otaNotificationsEnabled, isFalse);
      expect(client.otaMessage, 'Firmware update confirmed: v0.0.0-new0002.');
    },
  );

  for (final scenario in [
    'successful update',
    'dropped command',
    'mid-block disconnect',
  ]) {
    test('compressed OTA handles $scenario', () async {
      final platform = _FakeReactiveBlePlatform()
        ..otaCharacteristicsPresent = true
        ..compressedOtaPresent = true;
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready)
        ..mtuResult = scenario == 'successful update'
            ? (Platform.isIOS || Platform.isMacOS ? 182 : 185)
            : null
        ..dropCompressedCommand = scenario == 'dropped command'
        ..disconnectMidOtaBlock = scenario == 'mid-block disconnect'
        ..reportJson = jsonEncode({
          'version': 1,
          'revision': 12,
          'data': {
            'linkUp': true,
            'ipv4Configured': true,
            'boardVersion': 'dev-WS-S3-ETH',
            'firmwareVersion': 'v0.0.0-old0001',
          },
        });
      platform.onDisconnect = ble.disconnect;
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      addTearDown(client.dispose);
      addTearDown(platform.close);
      final temp = await Directory.systemTemp.createTemp(
        'ethergallop-ota-compressed-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final random = Random(42);
      final image = List<int>.generate(32769, (_) => random.nextInt(256));
      final firmware = File('${temp.path}/test.bin')..writeAsBytesSync(image);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, 12);
      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 25));

      final initialStart = ble.otaControls.first;
      expect(initialStart[0], OtaProtocol.compressedStart);
      expect(initialStart.sublist(6, 38), sha256.convert(image).bytes);
      expect(ble.otaDataWrites, isEmpty);
      expect(ble.otaDigestMatched, isTrue);
      expect(
        ble.longestCompressedValue,
        scenario == 'successful update' ? 182 : 495,
      );
      expect(ble.otaControls.map((value) => value.first), [
        OtaProtocol.compressedStart,
        if (scenario != 'successful update') OtaProtocol.compressedStart,
        OtaProtocol.end,
        OtaProtocol.activate,
      ]);
      if (scenario != 'successful update') {
        expect(ble.otaControls[1], initialStart);
        final checkpoint = ble.otaResumeCheckpoints.single;
        if (scenario == 'mid-block disconnect') {
          expect(checkpoint, greaterThan(0));
          expect(ble.otaDiscardedBytes, greaterThan(0));
        }
        expect(
          ble.otaCompressedWrites.where((write) => write.$1 == 2).first.$2,
          checkpoint,
        );
      }
      expect(
        platform.requestedOtaDisconnects,
        scenario == 'dropped command' ? 1 : 0,
      );
      expect(platform.otaNotificationsEnabled, isFalse);
      expect(client.otaMessage, 'Firmware update confirmed: v0.0.0-new0002.');
    });
  }

  test('permission denial prevents scan and direct connection', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final gate = _FakeBlePermissionGate();
    final client = EtherGallopBleClient(ble: ble, permissionGate: gate);
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.scan();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    expect(ble.scanCalls, 0);
    expect(ble.connectCalls, 0);
    expect(client.status, DeviceStatus.disconnected);
    expect(client.errorMessage, contains('denied'));
    expect(gate.scanChecks, 1);
    expect(gate.connectChecks, 1);

    gate.granted = true;
    await client.scan();
    expect(ble.scanCalls, 1);
    await client.stopScan();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    expect(ble.connectCalls, 1);
  });

  test(
    'scan keeps tester service filter and accepts a renamed tester',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..scanResults = [
          DiscoveredDevice(
            id: 'tester',
            name: 'Bench Tester',
            serviceData: const {},
            manufacturerData: Uint8List(0),
            rssi: -47,
            serviceUuids: [Uuid.parse(_serviceId)],
          ),
        ];
      final client = EtherGallopBleClient(ble: ble);
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.scan();
      await Future<void>.delayed(Duration.zero);

      expect(ble.scannedServices, [Uuid.parse(_serviceId)]);
      expect(client.devices, hasLength(1));
      expect(client.devices.single.id, 'tester');
      expect(client.devices.single.name, 'Bench Tester');
      expect(client.devices.single.rssi, -47);

      await client.connect(client.devices.single);
      expect(client.devices, isEmpty);

      await client.scan();
      await Future<void>.delayed(Duration.zero);
      expect(client.devices.single.name, 'Bench Tester');
    },
  );

  test(
    'saved tester reconnect waits for permission and retries on status',
    () async {
      SharedPreferences.setMockInitialValues({
        'last_ethergallop_device_id': 'tester',
      });
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final statuses = StreamController<BleStatus>.broadcast();
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = statuses.stream;
      final gate = _FakeBlePermissionGate();
      final client = EtherGallopBleClient(ble: ble, permissionGate: gate);
      addTearDown(client.dispose);
      addTearDown(statuses.close);
      addTearDown(platform.close);

      await client.initialize();
      statuses.add(BleStatus.ready);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ble.connectCalls, 0);
      expect(client.status, DeviceStatus.disconnected);
      expect(client.errorMessage, contains('denied'));

      gate.granted = true;
      statuses.add(BleStatus.ready);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ble.connectCalls, 1);
    },
  );

  test(
    'waits for notification setup and restarts from a fresh revision',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform);
      final client = EtherGallopBleClient(ble: ble);
      final reportReady = Completer<void>();
      client.addListener(() {
        if (client.report != null && !reportReady.isCompleted) {
          reportReady.complete();
        }
      });
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await reportReady.future.timeout(const Duration(seconds: 1));

      expect(platform.notificationsEnabled, isTrue);
      expect(ble.readCount, 3);
      expect(ble.notificationsEnabledAtRead, [false, true, true]);
      expect(ble.requests, [
        ReportProtocol.chunkRequest(11, 0),
        ReportProtocol.chunkRequest(12, 0),
      ]);
      expect(client.report?.revision, 12);
      expect(client.reportRefreshGeneration, 1);
      expect(client.reportRefreshFailureGeneration, 0);
      expect(client.errorMessage, isNull);
      expect(
        ble.commands.where((command) => command == 'netdiag'),
        hasLength(1),
      );
      expect(client.diagnosticsRequested, isTrue);
    },
  );

  for (final directReadAt in [null, 2, 3]) {
    test('receives v2 Report with direct read at $directReadAt', () async {
      const firstRevision = 0x7b;
      const finalRevision = 0x17b;
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final data = {
        'connection': {
          'linkUp': true,
          'ipv4': {'configured': true, 'dhcp': null},
          'ipv6': {'configured': true, 'address': '2001:db8::2'},
        },
        'netdiag': directReadAt == 2
            ? null
            : {
                'uptimeS': 123,
                'ipv4': {'state': 'complete'},
                'ipv6': {'state': 'pending'},
              },
      };
      final ble = _FakeFlutterReactiveBle(platform)
        ..firstReportRevision = firstRevision
        ..directReportReadAt = directReadAt
        ..reportChunkCapacity = 8
        ..reportJson = jsonEncode({
          'version': 2,
          'revision': finalRevision,
          'data': data,
        });
      final client = EtherGallopBleClient(ble: ble);
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, finalRevision);

      expect(client.report?.data, data);
      expect(client.reportRefreshGeneration, 1);
      expect(client.errorMessage, isNull);
      expect(ble.commands, isNot(contains('netdiag')));
      final byteLength = utf8.encode(ble.reportJson).length;
      expect(ble.requests, [
        if (directReadAt != 2) ReportProtocol.chunkRequest(firstRevision, 0),
        if (directReadAt == null)
          for (var index = 0; index * 8 < byteLength; index++)
            ReportProtocol.chunkRequest(finalRevision, index),
      ]);
    });
  }

  test('keeps existing diagnostics on a new tester connection', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform)
      ..reportJson = jsonEncode({
        'version': 1,
        'revision': 12,
        'data': {
          'linkUp': true,
          'ipv4Configured': true,
          'netdiag': {'pass': 1},
        },
      });
    final client = EtherGallopBleClient(ble: ble);
    final reportReady = Completer<void>();
    client.addListener(() {
      if (client.report != null && !reportReady.isCompleted) {
        reportReady.complete();
      }
    });
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await reportReady.future.timeout(const Duration(seconds: 1));

    expect(client.report?.section('netdiag'), {'pass': 1});
    expect(ble.commands.where((command) => command == 'netdiag'), isEmpty);
    expect(client.diagnosticsRequested, isFalse);
  });

  test(
    'newer report notification satisfies an overlapping scheduled read',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform);
      final client = EtherGallopBleClient(ble: ble);
      final reportReady = Completer<void>();
      client.addListener(() {
        if (client.report != null && !reportReady.isCompleted) {
          reportReady.complete();
        }
      });
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await reportReady.future.timeout(const Duration(seconds: 1));

      final readStarted = Completer<void>();
      final readGate = Completer<List<int>>();
      ble.scheduledReadStarted = readStarted;
      ble.scheduledReadGate = readGate;
      await readStarted.future.timeout(const Duration(seconds: 12));
      ble.publishReport(13, {'linkUp': true, 'ipv4Configured': true});
      readGate.complete(
        utf8.encode(
          jsonEncode({
            'version': 1,
            'revision': 11,
            'data': {'linkUp': true, 'ipv4Configured': true},
          }),
        ),
      );

      await _waitForReportRevision(client, 13);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(client.reportRefreshFailureGeneration, 0);
      expect(client.lastReportWasScheduledRefresh, isTrue);
    },
  );

  test('shows notification setup failure without requesting chunks', () async {
    final platform = _FakeReactiveBlePlatform(
      notificationError: StateError('CCCD write failed'),
    );
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await platform.notificationAttempted.future.timeout(
      const Duration(seconds: 1),
    );
    await Future<void>.delayed(Duration.zero);

    expect(ble.readCount, 1);
    expect(ble.notificationsEnabledAtRead, [false]);
    expect(ble.requests, isEmpty);
    expect(
      client.errorMessage,
      contains('Could not enable tester report notifications:'),
    );
  });

  test(
    'reruns diagnostics once when the reported link comes back up',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform);
      final client = EtherGallopBleClient(ble: ble);
      final reportReady = Completer<void>();
      client.addListener(() {
        if (client.report != null && !reportReady.isCompleted) {
          reportReady.complete();
        }
      });
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await reportReady.future.timeout(const Duration(seconds: 1));
      expect(
        ble.commands.where((command) => command == 'netdiag'),
        hasLength(1),
      );

      ble.publishReport(11, {'linkUp': false, 'ipv4Configured': false});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(client.report?.revision, 12);

      ble.publishReport(13, {'linkUp': true, 'ipv4Configured': true});
      await _waitForReportRevision(client, 13);
      expect(client.reportRefreshGeneration, 2);
      expect(client.lastReportWasScheduledRefresh, isFalse);
      expect(client.diagnosticsRequested, isTrue);
      ble.publishReport(14, {
        'linkUp': true,
        'ipv4Configured': true,
        'netdiag': {'pass': 1},
      });
      await _waitForReportRevision(client, 14);
      expect(client.diagnosticsRequested, isFalse);
      ble.publishReport(15, {'linkUp': false, 'ipv4Configured': false});
      await _waitForReportRevision(client, 15);
      ble.publishReport(16, {'linkUp': true, 'ipv4Configured': true});
      await _waitForReportRevision(client, 16);

      expect(
        ble.commands.where((command) => command == 'netdiag'),
        hasLength(2),
      );
      expect(client.diagnosticsRequested, isTrue);
    },
  );

  test('waits for IP configuration after the Ethernet link comes up', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform)
      ..reportJson =
          '{"version":1,"revision":12,"data":{"linkUp":true,"ipv4Configured":false}}';
    final client = EtherGallopBleClient(ble: ble);
    final reportReady = Completer<void>();
    client.addListener(() {
      if (client.report != null && !reportReady.isCompleted) {
        reportReady.complete();
      }
    });
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await reportReady.future.timeout(const Duration(seconds: 1));
    expect(ble.commands.where((command) => command == 'netdiag'), isEmpty);

    ble.publishReport(13, {'linkUp': true, 'ipv4Configured': true});
    await _waitForReportRevision(client, 13);
    expect(ble.commands.where((command) => command == 'netdiag'), hasLength(1));
  });

  test('tracks each v2 diagnostic family until its result changes', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform)
      ..reportJson = jsonEncode({
        'version': 2,
        'revision': 12,
        'data': {
          'connection': {
            'linkUp': true,
            'ipv4': {'configured': true},
            'ipv6': {'configured': true},
          },
          'netdiag': {
            'uptimeS': 10,
            'ipv4': {
              'state': 'complete',
              'pingGateway': {'ok': true},
            },
            'ipv6': {'state': 'pending'},
          },
        },
      });
    final client = EtherGallopBleClient(ble: ble);
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await _waitForReportRevision(client, 12);
    expect(ble.commands.where((command) => command == 'netdiag'), isEmpty);

    await client.runDiagnostics();
    expect(client.diagnosticsRequested, isTrue);
    ble.publishReport(13, {
      'connection': {
        'linkUp': true,
        'ipv4': {'configured': true},
        'ipv6': {'configured': true},
      },
      'netdiag': {
        'uptimeS': 11,
        'ipv4': {
          'state': 'complete',
          'pingGateway': {'ok': true},
        },
        'ipv6': {'state': 'pending'},
      },
    }, version: 2);
    await _waitForReportRevision(client, 13);
    expect(client.diagnosticsRequested, isTrue);

    ble.publishReport(14, {
      'connection': {
        'linkUp': true,
        'ipv4': {'configured': true},
        'ipv6': {'configured': true},
      },
      'netdiag': {
        'uptimeS': 12,
        'ipv4': {
          'state': 'complete',
          'pingGateway': {'ok': true},
        },
        'ipv6': {
          'state': 'complete',
          'ping1111': {'ok': true},
        },
      },
      'unrelated': 'updated',
    }, version: 2);
    await _waitForReportRevision(client, 14);
    expect(client.diagnosticsRequested, isTrue);

    final completedV6 = client.report?.ipv6Diagnostics;
    final ipv4Rerun = {
      'connection': client.report?.section('connection'),
      'netdiag': {
        'uptimeS': 13,
        'ipv4': {'state': 'pending'},
        'ipv6': completedV6,
      },
    };
    ble.publishReport(15, ipv4Rerun, version: 2);
    await _waitForReportRevision(client, 15);
    expect(client.report?.ipv6Diagnostics, completedV6);
    expect(client.diagnosticsRequested, isTrue);

    ble.publishReport(16, {
      ...ipv4Rerun,
      'netdiag': {
        'uptimeS': 13,
        'ipv4': {
          'state': 'complete',
          'pingGateway': {'ok': true},
        },
        'ipv6': completedV6,
      },
    }, version: 2);
    await _waitForReportRevision(client, 16);
    expect(client.diagnosticsRequested, isFalse);
  });

  test(
    'settles IPv6-only commands on changed results, timeout, and link loss',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..reportJson = jsonEncode({
          'version': 2,
          'revision': 12,
          'data': {
            'connection': {
              'linkUp': true,
              'ipv4': {'configured': false},
              'ipv6': {'configured': true},
            },
            'netdiag': {
              'uptimeS': 10,
              'ipv4': {'state': 'notApplicable'},
              'ipv6': {
                'state': 'complete',
                'ping1111': {'ok': false},
              },
            },
          },
        });
      final client = EtherGallopBleClient(ble: ble);
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForReportRevision(client, 12);
      expect(ble.commands.where((command) => command == 'netdiag'), isEmpty);
      await client.runDiagnostics();
      expect(client.diagnosticsRequested, isTrue);

      ble.publishReport(13, {
        'connection': {
          'linkUp': true,
          'ipv4': {'configured': false},
          'ipv6': {'configured': true},
        },
        'netdiag': {
          'uptimeS': 11,
          'ipv4': {'state': 'notApplicable'},
          'ipv6': {
            'state': 'complete',
            'ping1111': {'ok': true},
          },
        },
      }, version: 2);
      await _waitForReportRevision(client, 13);
      expect(client.diagnosticsRequested, isFalse);

      late void Function() expireDiagnostics;
      await runZoned(
        client.runDiagnostics,
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            if (duration == const Duration(seconds: 60)) {
              expireDiagnostics = callback;
            }
            return parent.createTimer(zone, duration, callback);
          },
        ),
      );
      ble.publishReport(14, {
        ...client.report!.data,
        'netdiag': {...client.report!.section('netdiag')!, 'uptimeS': 12},
      }, version: 2);
      await _waitForReportRevision(client, 14);
      expect(client.diagnosticsRequested, isTrue);
      expireDiagnostics();
      expect(client.diagnosticsRequested, isFalse);

      await client.runDiagnostics();
      expect(client.diagnosticsRequested, isTrue);
      ble.publishReport(15, {
        'connection': {
          'linkUp': false,
          'ipv4': {'configured': false, 'dhcp': null},
          'ipv6': {'configured': false},
        },
        'netdiag': null,
        'lldp': null,
      }, version: 2);
      await _waitForReportRevision(client, 15);
      expect(client.diagnosticsRequested, isFalse);
      expect(client.report?.section('netdiag'), isNull);
    },
  );

  test('keeps diagnostics compatible when optional capture characteristics are absent', () async {
    final platform = _FakeReactiveBlePlatform()
      ..captureCharacteristicsPresent = false;
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(client.captureSupported, isFalse);
    expect(await client.startCapture(), isFalse);
    expect(
      ble.commands.where((command) => command.startsWith('capture_')),
      isEmpty,
    );
    await client.runDiagnostics();
    expect(ble.commands, contains('netdiag'));
  });

  test('writes valid route-probe commands and rejects invalid hosts', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    final reportReady = Completer<void>();
    client.addListener(() {
      if (client.report != null && !reportReady.isCompleted) {
        reportReady.complete();
      }
    });
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await reportReady.future.timeout(const Duration(seconds: 1));

    expect(ble.requestedMtu, 517);
    expect(await client.ping('1.1.1.1'), isTrue);
    expect(await client.startMtr('google.com'), isTrue);
    expect(await client.stopRouteProbe(), isTrue);
    expect(await client.ping('invalid host'), isFalse);
    expect(ble.commands, [
      'netdiag',
      'ping 1.1.1.1 64',
      'mtr google.com',
      'stop',
    ]);
    expect(client.errorMessage, contains('IPv4 address or DNS hostname'));
  });

  test('writes exact connectivity commands through Command', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    final reportReady = Completer<void>();
    client.addListener(() {
      if (client.report != null && !reportReady.isCompleted) {
        reportReady.complete();
      }
    });
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await reportReady.future.timeout(const Duration(seconds: 1));

    expect(await client.flushAddress(), isTrue);
    expect(await client.setLinkEnabled(false), isTrue);
    expect(await client.setLinkEnabled(true), isTrue);
    expect(ble.commands, ['netdiag', 'dhcp_flush', 'link_set 0', 'link_set 1']);
    expect(client.connectivityActionBusy, isFalse);
  });

  test(
    'tester identity writes only after save and preserves exact values',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform);
      final client = EtherGallopBleClient(ble: ble);
      final reportReady = Completer<void>();
      client.addListener(() {
        if (client.report != null && !reportReady.isCompleted) {
          reportReady.complete();
        }
      });
      addTearDown(client.dispose);
      addTearDown(platform.close);

      expect(await client.setName('Bench Tester'), isFalse);
      expect(await client.setPin('000007'), isFalse);
      expect(await client.setNameAndPin('Bench Tester', '000007'), isFalse);
      expect(ble.commands, isEmpty);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await reportReady.future.timeout(const Duration(seconds: 1));

      expect(await client.setName('Bench Tester'), isTrue);
      expect(await client.setPin('000007'), isTrue);
      expect(await client.setNameAndPin('Bench Tester', '000007'), isTrue);
      expect(ble.commands, [
        'netdiag',
        'set_name Bench Tester',
        'set_pin 000007',
        'set_name_pin Bench Tester 000007',
      ]);
    },
  );

  test('tester identity rejects invalid fields without writing', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    final reportReady = Completer<void>();
    client.addListener(() {
      if (client.report != null && !reportReady.isCompleted) {
        reportReady.complete();
      }
    });
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await reportReady.future.timeout(const Duration(seconds: 1));

    expect(await client.setName(''), isFalse);
    expect(await client.setName(List.filled(32, 'x').join()), isFalse);
    expect(await client.setPin('12345'), isFalse);
    expect(await client.setPin('12345x'), isFalse);
    expect(await client.setNameAndPin('Bench Tester', '12345x'), isFalse);
    expect(ble.commands, ['netdiag']);
    expect(client.errorMessage, isNotNull);
  });

  test(
    'intentional disconnect clears pairing and does not auto reconnect',
    () async {
      SharedPreferences.setMockInitialValues({});
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final statuses = StreamController<BleStatus>.broadcast();
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = statuses.stream;
      final client = EtherGallopBleClient(ble: ble);
      final reportReady = Completer<void>();
      client.addListener(() {
        if (client.report != null && !reportReady.isCompleted) {
          reportReady.complete();
        }
      });
      addTearDown(client.dispose);
      addTearDown(statuses.close);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await reportReady.future.timeout(const Duration(seconds: 1));
      expect(ble.connectCalls, 1);

      await client.disconnect();
      statuses.add(BleStatus.ready);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(client.status, DeviceStatus.disconnected);
      expect(ble.connectCalls, 1);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('last_ethergallop_device_id'), isNull);
    },
  );

  test(
    'connectivity commands fail while disconnected without writing',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform);
      final client = EtherGallopBleClient(ble: ble);
      addTearDown(client.dispose);
      addTearDown(platform.close);

      expect(await client.flushAddress(), isFalse);
      expect(await client.setLinkEnabled(false), isFalse);
      expect(ble.commands, isEmpty);
      expect(client.errorMessage, contains('Connect to a tester'));
    },
  );

  test('subscribes first and preserves fragments before start status confirms session', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(client.captureSupported, isTrue);
    expect(platform.captureNotificationsEnabled, isTrue);
    expect(ble.captureStatusReads, greaterThan(0));

    final statusGate = Completer<void>();
    ble.captureStatusGate = statusGate;
    final started = client.startCapture();
    await Future<void>.delayed(Duration.zero);
    platform.emitCapture(_captureFragment(7, 0, 10));
    await Future<void>.delayed(Duration.zero);
    statusGate.complete();
    expect(await started, isTrue);
    ble.captureStatusGate = null;
    platform.emitCapture(_captureFragment(7, 10, 8));
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(client.captureStatus?.active, isTrue);
    expect(client.captureRecords, hasLength(1));
    expect(client.captureFirstTimestampUs, 1000);
    expect(await client.stopCapture(), isTrue);
    expect(client.captureStatus?.active, isFalse);
    expect(client.captureRecords, hasLength(1));
    expect(await client.startCapture(), isTrue);
    expect(client.captureStatus?.sessionId, 8);
    expect(client.captureRecords, isEmpty);
    expect(client.captureFirstTimestampUs, isNull);
    for (var i = 0; i < 2001; i++) {
      platform.emitCapture(
        _captureRecordFragment(
          sessionId: 8,
          batchSequence: i,
          recordSequence: i,
          timestampUs: i == 0
              ? 5000
              : i == 1
              ? 4000
              : 6000 + i,
        ),
      );
    }
    expect(client.captureRecords, hasLength(2000));
    expect(client.captureEvicted, 1);
    expect(client.captureFirstTimestampUs, 5000);
    client.clearCaptureRecords();
    expect(client.captureFirstTimestampUs, isNull);
    expect(ble.commands, contains('capture_start'));
    expect(ble.commands, contains('capture_stop'));
  });

  test(
    'rejects short capture status and does not restart after disconnect',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)..shortCaptureStatus = true;
      final client = EtherGallopBleClient(ble: ble);
      addTearDown(client.dispose);
      addTearDown(platform.close);

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(client.captureError, contains('expected 32'));
      expect(ble.commands.where((x) => x == 'capture_start'), isEmpty);
      ble.shortCaptureStatus = false;
      await client.refreshCaptureStatus();
      expect(await client.startCapture(), isTrue);
      ble.disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ble.commands.where((x) => x == 'capture_start'), hasLength(1));
    },
  );

  test('failed capture stop retains active state and can be retried', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final client = EtherGallopBleClient(ble: ble);
    addTearDown(client.dispose);
    addTearDown(platform.close);

    await client.initialize();
    await client.connect(
      const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await client.startCapture(), isTrue);
    ble.failCaptureStop = true;
    expect(await client.stopCapture(), isFalse);
    expect(client.captureBusy, isFalse);
    expect(client.captureStatus?.active, isTrue);
    expect(client.captureError, contains('Could not stop capture'));
    ble.failCaptureStop = false;
    expect(await client.stopCapture(), isTrue);
  });
}

class _FakeReactiveBlePlatform extends ReactiveBlePlatform {
  _FakeReactiveBlePlatform({this.notificationError});

  final Object? notificationError;
  final StreamController<CharacteristicValue> _characteristicValues =
      StreamController<CharacteristicValue>.broadcast(sync: true);
  final Completer<void> notificationAttempted = Completer<void>();
  bool notificationsEnabled = false;
  bool captureNotificationsEnabled = false;
  bool otaNotificationsEnabled = false;
  bool captureCharacteristicsPresent = true;
  bool otaCharacteristicsPresent = false;
  bool compressedOtaPresent = false;
  void Function()? onDisconnect;
  int requestedOtaDisconnects = 0;

  @override
  Future<void> disconnectDevice(String deviceId) async {
    requestedOtaDisconnects++;
    onDisconnect!();
  }

  @override
  Stream<CharacteristicValue> get charValueUpdateStream =>
      _characteristicValues.stream;

  @override
  Stream<void> subscribeToNotifications(CharacteristicInstance characteristic) {
    return Stream<void>.multi((controller) {
      if (!notificationAttempted.isCompleted) {
        notificationAttempted.complete();
      }
      if (notificationError case final error?) {
        controller.addError(error);
        controller.close();
        return;
      }
      notificationsEnabled = true;
      if (characteristic.characteristicId == Uuid.parse(_captureStreamId)) {
        captureNotificationsEnabled = true;
      }
      if (characteristic.characteristicId == Uuid.parse(_otaStatusId)) {
        otaNotificationsEnabled = true;
      }
      controller.add(null);
      controller.close();
    });
  }

  void emit(List<int> bytes) {
    _characteristicValues.add(
      CharacteristicValue(
        characteristic: _reportInstance,
        result:
            Result<
              List<int>,
              GenericFailure<CharacteristicValueUpdateError>?
            >.success(bytes),
      ),
    );
  }

  void emitCapture(List<int> bytes) {
    _characteristicValues.add(
      CharacteristicValue(
        characteristic: _captureInstance,
        result:
            Result<
              List<int>,
              GenericFailure<CharacteristicValueUpdateError>?
            >.success(bytes),
      ),
    );
  }

  void emitOta(List<int> bytes) {
    if (!otaNotificationsEnabled) return;
    _characteristicValues.add(
      CharacteristicValue(
        characteristic: _otaStatusInstance,
        result:
            Result<
              List<int>,
              GenericFailure<CharacteristicValueUpdateError>?
            >.success(bytes),
      ),
    );
  }

  Future<void> close() => _characteristicValues.close();
}

class _FakeBlePermissionGate implements BlePermissionGate {
  bool granted = false;
  int scanChecks = 0;
  int connectChecks = 0;

  @override
  Future<bool> ensureScanPermission() async {
    scanChecks++;
    return granted;
  }

  @override
  Future<bool> ensureConnectPermission() async {
    connectChecks++;
    return granted;
  }
}

class _FakeFlutterReactiveBle implements FlutterReactiveBle {
  _FakeFlutterReactiveBle(this.platform);

  final _FakeReactiveBlePlatform platform;
  final List<List<int>> requests = [];
  final List<String> commands = [];
  final List<Uuid> scannedServices = [];
  List<DiscoveredDevice> scanResults = [];
  final List<bool> notificationsEnabledAtRead = [];
  var readCount = 0;
  int firstReportRevision = 11;
  int? directReportReadAt;
  int? reportChunkCapacity;
  int scanCalls = 0;
  int connectCalls = 0;
  int? requestedMtu;
  int? mtuResult;
  int captureStatusReads = 0;
  final List<List<int>> otaControls = [];
  final List<List<int>> otaDataWrites = [];
  final List<(int, int)> otaCompressedWrites = [];
  int longestCompressedValue = 0;
  final List<int> otaResumeCheckpoints = [];
  int otaDiscardedBytes = 0;
  bool dropCompressedCommand = false;
  bool disconnectMidOtaBlock = false;
  final List<int> _otaCompressedImage = [];
  int _otaCheckpoint = 0;
  int _otaEncodedSize = 0;
  int _otaCommandsSinceCursor = 0;
  final List<int> otaCommitOffsets = [];
  final Completer<void> otaDataStarted = Completer<void>();
  bool commitOtaOnRead = false;
  int? rejectOtaOffsetOnce;
  bool disconnectAfterOtaData = false;
  int _otaState = 0;
  int _otaError = 0;
  int _otaCommitted = 0;
  int _otaTotal = 0;
  final List<int> _otaImage = [];
  List<int> _otaDeclaredDigest = List<int>.filled(32, 0);
  bool _otaBootConfirmed = true;
  bool otaDigestMatched = false;
  bool corruptOtaFlashedDigest = false;
  bool _otaActivationRequested = false;
  bool removeOtaAfterActivation = false;
  bool keepOldVersionAfterActivation = false;
  bool shortCaptureStatus = false;
  bool captureActive = false;
  int captureSessionId = 6;
  Completer<void>? scheduledReadStarted;
  Completer<List<int>>? scheduledReadGate;
  Completer<void>? captureStatusGate;
  bool failCaptureStop = false;
  String reportJson = _reportJson;
  int get _reportRevision =>
      (jsonDecode(reportJson) as Map<String, dynamic>)['revision'] as int;
  StreamController<ConnectionStateUpdate>? _connectionController;
  Stream<BleStatus>? statusUpdates;

  void publishReport(
    int revision,
    Map<String, Object?> data, {
    int version = 1,
  }) {
    platform.emit(
      utf8.encode(
        jsonEncode({'version': version, 'revision': revision, 'data': data}),
      ),
    );
  }

  @override
  Stream<BleStatus> get statusStream => statusUpdates ?? const Stream.empty();

  @override
  Stream<DiscoveredDevice> scanForDevices({
    required List<Uuid> withServices,
    ScanMode scanMode = ScanMode.balanced,
    bool requireLocationServicesEnabled = true,
  }) {
    scanCalls++;
    scannedServices
      ..clear()
      ..addAll(withServices);
    return Stream.fromIterable(scanResults);
  }

  @override
  Stream<ConnectionStateUpdate> get connectedDeviceStream =>
      const Stream.empty();

  @override
  Stream<CharacteristicValue> get characteristicValueStream async* {
    yield* platform.charValueUpdateStream;
  }

  @override
  Stream<ConnectionStateUpdate> connectToDevice({
    required String id,
    Map<Uuid, List<Uuid>>? servicesWithCharacteristicsToDiscover,
    Duration? connectionTimeout,
  }) {
    connectCalls++;
    _connectionController = StreamController<ConnectionStateUpdate>();
    scheduleMicrotask(() {
      if (_otaActivationRequested && connectCalls > 1) {
        _otaState = 0;
        _otaBootConfirmed = true;
      }
      _connectionController?.add(
        ConnectionStateUpdate(
          deviceId: id,
          connectionState: DeviceConnectionState.connected,
          failure: null,
        ),
      );
    });
    return _connectionController!.stream;
  }

  void disconnect() => _connectionController?.add(
    ConnectionStateUpdate(
      deviceId: 'tester',
      connectionState: DeviceConnectionState.disconnected,
      failure: null,
    ),
  );

  @override
  Future<List<DiscoveredService>> discoverServices(String deviceId) async => [
    DiscoveredService(
      serviceId: Uuid.parse(_serviceId),
      serviceInstanceId: 'service-instance',
      characteristicIds: [
        Uuid.parse(_reportId),
        Uuid.parse(_commandId),
        Uuid.parse(_reportControlId),
        if (platform.captureCharacteristicsPresent) ...[
          Uuid.parse(_captureStatusId),
          Uuid.parse(_captureStreamId),
        ],
      ],
      // Capture stream and status are optional on older firmware.
      characteristics: [
        DiscoveredCharacteristic(
          characteristicId: Uuid.parse(_reportId),
          characteristicInstanceId: 'report-instance',
          serviceId: Uuid.parse(_serviceId),
          isReadable: true,
          isWritableWithResponse: false,
          isWritableWithoutResponse: false,
          isNotifiable: true,
          isIndicatable: false,
        ),
        if (platform.captureCharacteristicsPresent)
          DiscoveredCharacteristic(
            characteristicId: Uuid.parse(_captureStatusId),
            characteristicInstanceId: 'capture-status-instance',
            serviceId: Uuid.parse(_serviceId),
            isReadable: true,
            isWritableWithResponse: false,
            isWritableWithoutResponse: false,
            isNotifiable: false,
            isIndicatable: false,
          ),
        if (platform.captureCharacteristicsPresent)
          DiscoveredCharacteristic(
            characteristicId: Uuid.parse(_captureStreamId),
            characteristicInstanceId: 'capture-stream-instance',
            serviceId: Uuid.parse(_serviceId),
            isReadable: false,
            isWritableWithResponse: false,
            isWritableWithoutResponse: false,
            isNotifiable: true,
            isIndicatable: false,
          ),
      ],
    ),
    if (platform.otaCharacteristicsPresent)
      DiscoveredService(
        serviceId: Uuid.parse(_otaServiceId),
        serviceInstanceId: 'ota-service-instance',
        characteristicIds: [
          Uuid.parse(_otaControlId),
          Uuid.parse(_otaDataId),
          Uuid.parse(_otaStatusId),
          if (platform.compressedOtaPresent) _otaCompressedDataUuid,
        ],
        characteristics: [
          DiscoveredCharacteristic(
            characteristicId: Uuid.parse(_otaControlId),
            characteristicInstanceId: 'ota-control-instance',
            serviceId: Uuid.parse(_otaServiceId),
            isReadable: false,
            isWritableWithResponse: true,
            isWritableWithoutResponse: false,
            isNotifiable: false,
            isIndicatable: false,
          ),
          DiscoveredCharacteristic(
            characteristicId: Uuid.parse(_otaDataId),
            characteristicInstanceId: 'ota-data-instance',
            serviceId: Uuid.parse(_otaServiceId),
            isReadable: false,
            isWritableWithResponse: true,
            isWritableWithoutResponse: false,
            isNotifiable: false,
            isIndicatable: false,
          ),
          DiscoveredCharacteristic(
            characteristicId: Uuid.parse(_otaStatusId),
            characteristicInstanceId: 'ota-status-instance',
            serviceId: Uuid.parse(_otaServiceId),
            isReadable: true,
            isWritableWithResponse: false,
            isWritableWithoutResponse: false,
            isNotifiable: true,
            isIndicatable: false,
          ),
          if (platform.compressedOtaPresent)
            DiscoveredCharacteristic(
              characteristicId: _otaCompressedDataUuid,
              characteristicInstanceId: 'ota-compressed-data-instance',
              serviceId: Uuid.parse(_otaServiceId),
              isReadable: true,
              isWritableWithResponse: false,
              isWritableWithoutResponse: true,
              isNotifiable: false,
              isIndicatable: false,
            ),
        ],
      ),
  ];

  @override
  Future<int> requestMtu({required String deviceId, required int mtu}) async {
    requestedMtu = mtu;
    return mtuResult ?? mtu;
  }

  @override
  Future<List<int>> readCharacteristic(
    QualifiedCharacteristic characteristic,
  ) async {
    if (characteristic.characteristicId == _otaCompressedDataUuid) {
      _otaCommandsSinceCursor = 0;
      final bytes = Uint8List(8);
      ByteData.sublistView(bytes)
        ..setUint32(0, _otaCompressedImage.length, Endian.little)
        ..setUint32(4, _otaCheckpoint, Endian.little);
      return bytes;
    }
    if (characteristic.characteristicId == Uuid.parse(_captureStatusId)) {
      captureStatusReads++;
      if (captureActive && captureStatusGate != null) {
        await captureStatusGate!.future;
      }
      final data = _captureStatus(captureActive, captureSessionId);
      return shortCaptureStatus ? data.sublist(0, 22) : data;
    }
    if (characteristic.characteristicId == Uuid.parse(_otaStatusId)) {
      if (commitOtaOnRead && _otaCommitted < _otaImage.length) {
        _otaCommitted = _otaImage.length;
        otaCommitOffsets.add(_otaCommitted);
      }
      final bytes = _otaStatusBytes();
      if (_otaState == 3 && corruptOtaFlashedDigest) bytes[10] ^= 0xff;
      return bytes;
    }
    readCount++;
    notificationsEnabledAtRead.add(platform.notificationsEnabled);
    if (readCount == 4 && scheduledReadGate != null) {
      if (scheduledReadStarted case final started?) {
        if (!started.isCompleted) started.complete();
      }
      return scheduledReadGate!.future;
    }
    final bytes = utf8.encode(reportJson);
    if (readCount == directReportReadAt) return bytes;
    final capacity = reportChunkCapacity ?? bytes.length;
    return _descriptor(
      readCount < 3 ? firstReportRevision : _reportRevision,
      bytes.length,
      (bytes.length + capacity - 1) ~/ capacity,
    );
  }

  @override
  Future<void> writeCharacteristicWithResponse(
    QualifiedCharacteristic characteristic, {
    required List<int> value,
  }) async {
    expect(platform.notificationsEnabled, isTrue);
    if (characteristic.characteristicId == Uuid.parse(_otaControlId)) {
      otaControls.add(List<int>.from(value));
      if (value.first == OtaProtocol.start ||
          value.first == OtaProtocol.compressedStart) {
        final data = ByteData.sublistView(Uint8List.fromList(value));
        final size = data.getUint32(2, Endian.little);
        final digest = value.sublist(6, 38);
        final encodedSize = value.first == OtaProtocol.compressedStart
            ? data.getUint32(38, Endian.little)
            : 0;
        final resume =
            _otaState == 1 &&
            (_otaCommitted > 0 || encodedSize != 0) &&
            _otaTotal == size &&
            _otaEncodedSize == encodedSize &&
            _otaDeclaredDigest.toString() == digest.toString();
        _otaTotal = size;
        _otaEncodedSize = encodedSize;
        _otaDeclaredDigest = digest;
        _otaError = 0;
        _otaState = 1;
        if (!resume) {
          _otaCommitted = 0;
          _otaImage.clear();
          _otaCompressedImage.clear();
          _otaCheckpoint = 0;
        } else if (encodedSize != 0) {
          otaDiscardedBytes += _otaCompressedImage.length - _otaCheckpoint;
          _otaCompressedImage.removeRange(
            _otaCheckpoint,
            _otaCompressedImage.length,
          );
          otaResumeCheckpoints.add(_otaCheckpoint);
        }
        platform.emitOta(_otaStatusBytes(notification: true));
      } else if (value.first == OtaProtocol.end) {
        if (_otaEncodedSize != 0) expect(_otaCheckpoint, _otaEncodedSize);
        otaDigestMatched =
            _otaCommitted == _otaTotal &&
            sha256.convert(_otaImage).bytes.toString() ==
                _otaDeclaredDigest.toString();
        _otaState = 3;
        platform.emitOta(_otaStatusBytes(notification: true));
      } else if (value.first == OtaProtocol.activate) {
        _otaActivationRequested = true;
        _otaState = 4;
        _otaBootConfirmed = false;
        if (removeOtaAfterActivation) {
          platform.otaCharacteristicsPresent = false;
        }
        if (!keepOldVersionAfterActivation) {
          reportJson = jsonEncode({
            'version': 1,
            'revision': 13,
            'data': {
              'linkUp': true,
              'ipv4Configured': true,
              'boardVersion': 'dev-WS-S3-ETH',
              'firmwareVersion': 'v0.0.0-new0002',
            },
          });
        }
        scheduleMicrotask(disconnect);
      } else if (value.first == OtaProtocol.abort) {
        _otaState = 0;
        _otaCommitted = 0;
        platform.emitOta(_otaStatusBytes(notification: true));
      }
      return;
    }
    if (characteristic.characteristicId == Uuid.parse(_otaDataId)) {
      final data = ByteData.sublistView(Uint8List.fromList(value));
      final offset = data.getUint32(0, Endian.little);
      if (offset == rejectOtaOffsetOnce) {
        rejectOtaOffsetOnce = null;
        throw StateError('OTA queue has insufficient resources.');
      }
      if (offset != _otaImage.length) {
        throw StateError('Unexpected OTA data offset: $offset.');
      }
      otaDataWrites.add(List<int>.from(value));
      _otaImage.addAll(value.skip(4));
      if (!commitOtaOnRead) _otaCommitted = _otaImage.length;
      if (!otaDataStarted.isCompleted) otaDataStarted.complete();
      platform.emitOta(_otaStatusBytes(notification: true));
      if (disconnectAfterOtaData) {
        disconnectAfterOtaData = false;
        scheduleMicrotask(disconnect);
      }
      return;
    }
    if (characteristic.characteristicId == Uuid.parse(_commandId)) {
      final command = utf8.decode(value);
      commands.add(command);
      if (command == 'capture_start') {
        if (!captureActive) captureSessionId++;
        captureActive = true;
      }
      if (command == 'capture_stop') {
        if (failCaptureStop) throw StateError('write rejected');
        captureActive = false;
      }
      return;
    }
    requests.add(value);
    final request = ByteData.sublistView(Uint8List.fromList(value));
    final revision = request.getUint32(0, Endian.little);
    final index = request.getUint16(4, Endian.little);
    final bytes = utf8.encode(reportJson);
    if (revision != _reportRevision) {
      platform.emit(_frame(_reportRevision, index, 0, bytes.length, const []));
    } else {
      final capacity = reportChunkCapacity ?? bytes.length;
      final offset = index * capacity;
      platform.emit(
        _frame(
          revision,
          index,
          (bytes.length + capacity - 1) ~/ capacity,
          bytes.length,
          bytes.skip(offset).take(capacity).toList(),
        ),
      );
    }
  }

  @override
  Future<void> writeCharacteristicWithoutResponse(
    QualifiedCharacteristic characteristic, {
    required List<int> value,
  }) async {
    expect(characteristic.characteristicId, _otaCompressedDataUuid);
    expect(value.length, inInclusiveRange(5, 495));
    longestCompressedValue = max(longestCompressedValue, value.length);
    expect(++_otaCommandsSinceCursor, lessThanOrEqualTo(6));
    final offset = ByteData.sublistView(Uint8List.fromList(value))
        .getUint32(0, Endian.little);
    otaCompressedWrites.add((connectCalls, offset));
    if (dropCompressedCommand && offset > 0) {
      dropCompressedCommand = false;
      return;
    }
    if (offset != _otaCompressedImage.length) return;
    _otaCompressedImage.addAll(value.skip(4));
    while (_otaCheckpoint + 2 <= _otaCompressedImage.length) {
      final length =
          _otaCompressedImage[_otaCheckpoint] |
          (_otaCompressedImage[_otaCheckpoint + 1] << 8);
      final end = _otaCheckpoint + 2 + length;
      if (end > _otaCompressedImage.length) break;
      _otaImage.addAll(
        ZLibDecoder().convert(
          _otaCompressedImage.sublist(_otaCheckpoint + 2, end),
        ),
      );
      _otaCheckpoint = end;
      _otaCommitted = _otaImage.length;
    }
    if (disconnectMidOtaBlock &&
        _otaCheckpoint > 0 &&
        _otaCheckpoint < _otaCompressedImage.length) {
      disconnectMidOtaBlock = false;
      scheduleMicrotask(disconnect);
    }
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  List<int> _otaStatusBytes({bool notification = false}) {
    final bytes = Uint8List(notification ? 11 : 43);
    bytes[0] = _otaState;
    bytes[1] = _otaError;
    ByteData.sublistView(bytes)
      ..setUint32(2, _otaCommitted, Endian.little)
      ..setUint32(6, _otaTotal, Endian.little);
    if (!notification) bytes.setRange(10, 42, _otaDeclaredDigest);
    bytes[notification ? 10 : 42] = _otaBootConfirmed ? 1 : 0;
    return bytes;
  }
}

Future<void> _waitForReportRevision(
  EtherGallopBleClient client,
  int revision,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 1));
  while (client.report?.revision != revision &&
      DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  expect(client.report?.revision, revision);
}

final _reportInstance = CharacteristicInstance(
  characteristicId: Uuid.parse(_reportId),
  characteristicInstanceId: 'report-instance',
  serviceId: Uuid.parse(_serviceId),
  serviceInstanceId: 'service-instance',
  deviceId: 'tester',
);

final _captureInstance = CharacteristicInstance(
  characteristicId: Uuid.parse(_captureStreamId),
  characteristicInstanceId: 'capture-stream-instance',
  serviceId: Uuid.parse(_serviceId),
  serviceInstanceId: 'service-instance',
  deviceId: 'tester',
);

final _otaStatusInstance = CharacteristicInstance(
  characteristicId: Uuid.parse(_otaStatusId),
  characteristicInstanceId: 'ota-status-instance',
  serviceId: Uuid.parse(_otaServiceId),
  serviceInstanceId: 'ota-service-instance',
  deviceId: 'tester',
);

List<int> _captureStatus(bool active, int sessionId) {
  final bytes = Uint8List(32);
  ByteData.sublistView(bytes)
    ..setUint8(0, 1)
    ..setUint8(1, active ? 1 : 0)
    ..setUint32(4, sessionId, Endian.little)
    ..setUint16(30, 32, Endian.little);
  return bytes;
}

List<int> _captureFragment(int sessionId, int offset, int count) {
  final batch = Uint8List(18);
  ByteData.sublistView(batch)
    ..setUint32(0, 1, Endian.little)
    ..setUint64(4, 1000, Endian.little)
    ..setUint16(12, 0, Endian.little)
    ..setUint16(14, 0, Endian.little)
    ..setUint8(16, 0)
    ..setUint8(17, 0);
  final bytes = Uint8List(16 + count);
  final data = ByteData.sublistView(bytes);
  final isFirst = offset == 0;
  final isLast = offset + count == batch.length;
  data
    ..setUint8(0, 1)
    ..setUint8(1, (isFirst ? 1 : 0) | (isLast ? 2 : 0))
    ..setUint32(2, sessionId, Endian.little)
    ..setUint32(6, 0, Endian.little)
    ..setUint16(10, offset, Endian.little)
    ..setUint16(12, batch.length, Endian.little);
  bytes.setRange(16, bytes.length, batch, offset);
  return bytes;
}

List<int> _captureRecordFragment({
  required int sessionId,
  required int batchSequence,
  required int recordSequence,
  required int timestampUs,
}) {
  final batch = Uint8List(18);
  ByteData.sublistView(batch)
    ..setUint32(0, recordSequence, Endian.little)
    ..setUint64(4, timestampUs, Endian.little)
    ..setUint16(12, 0, Endian.little)
    ..setUint16(14, 0, Endian.little)
    ..setUint8(16, 0)
    ..setUint8(17, 0);
  final bytes = Uint8List(16 + batch.length)
    ..setRange(16, 16 + batch.length, batch);
  ByteData.sublistView(bytes)
    ..setUint8(0, 1)
    ..setUint8(1, 3)
    ..setUint32(2, sessionId, Endian.little)
    ..setUint32(6, batchSequence, Endian.little)
    ..setUint16(10, 0, Endian.little)
    ..setUint16(12, batch.length, Endian.little);
  return bytes;
}

List<int> _descriptor(int revision, int totalLength, int chunkCount) {
  final bytes = Uint8List(12);
  ByteData.sublistView(bytes)
    ..setUint32(0, revision, Endian.little)
    ..setUint16(4, 0xffff, Endian.little)
    ..setUint16(6, chunkCount, Endian.little)
    ..setUint32(8, totalLength, Endian.little);
  return bytes;
}

List<int> _frame(
  int revision,
  int index,
  int count,
  int totalLength,
  List<int> payload,
) {
  final bytes = Uint8List(12 + payload.length);
  ByteData.sublistView(bytes)
    ..setUint32(0, revision, Endian.little)
    ..setUint16(4, index, Endian.little)
    ..setUint16(6, count, Endian.little)
    ..setUint32(8, totalLength, Endian.little);
  bytes.setRange(12, bytes.length, payload);
  return bytes;
}
