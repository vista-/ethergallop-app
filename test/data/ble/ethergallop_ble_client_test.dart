import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ethergallop/data/ble/ble_permission_gate.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/tester_identity.dart';
import 'package:ethergallop/data/ble/ota_protocol.dart';
import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;
import 'package:ethergallop/features/live_status/live_status.dart';
import 'package:flutter/services.dart' show MethodChannel;

import '../../fixtures/report_frames.dart' show frame;
import '../../fixtures/reports.dart';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reactive_ble_platform_interface/reactive_ble_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _serviceId = '7B9E4D4E-1A6B-4E81-9A6D-454748000001';
const _reportId = '7B9E4D4E-1A6B-4E81-9A6D-45474800000C';
const _commandId = '7B9E4D4E-1A6B-4E81-9A6D-454748000003';
const _refreshId = '7B9E4D4E-1A6B-4E81-9A6D-45474800000D';
const _captureStatusId = '7B9E4D4E-1A6B-4E81-9A6D-454748000005';
const _captureStreamId = '7B9E4D4E-1A6B-4E81-9A6D-454748000006';
const _otaServiceId = OtaProtocol.serviceId;
const _otaControlId = OtaProtocol.controlId;
const _otaDataId = OtaProtocol.dataId;
const _otaStatusId = OtaProtocol.statusId;
final _otaCompressedDataUuid = Uuid.parse(OtaProtocol.compressedDataId);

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

  testWidgets(
    'one saved connection expires after 30 minutes offline, resume re-arms it',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'last_ethergallop_device_id': 'tester',
      });
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final statuses = StreamController<BleStatus>.broadcast();
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = statuses.stream
        ..offline = true;
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      final calls = <String>[];
      const channel = MethodChannel('horse.ip.ethergallop/live_status');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call.method);
        return null;
      });
      final publisher = LiveStatusPublisher(client);
      await client.initialize();
      statuses.add(BleStatus.ready);
      await tester.pump();
      expect(ble.lastTimeout, isNull);
      expect(client.monitoring, isTrue);
      expect(calls.last, 'update');
      statuses.add(BleStatus.ready);
      await tester.pump(const Duration(minutes: 29));
      expect(ble.connectCalls, 1);
      expect(ble._connectionController!.hasListener, isTrue);
      expect(calls.where((call) => call == 'update'), hasLength(1));
      await tester.pump(const Duration(minutes: 1));
      expect(ble._connectionController!.hasListener, isFalse);
      expect(client.monitoring, isFalse);
      expect(calls.last, 'stop');
      statuses.add(BleStatus.ready);
      await tester.pump();
      expect(ble.connectCalls, 1);
      publisher.resume();
      await tester.pump();
      expect(ble.connectCalls, 2);
      publisher.dispose();
      client.dispose();
      expect(ble._connectionController!.hasListener, isFalse);
      await statuses.close();
      await platform.close();
    },
  );

  test(
    'power cycle replaces the secured session with one pending request',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream.value(BleStatus.ready);
      final client = EtherGallopBleClient(
        ble: ble,
        permissionGate: _FakeBlePermissionGate()..granted = true,
      );
      addTearDown(client.dispose);
      addTearDown(platform.close);
      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(ble.lastTimeout, const Duration(seconds: 20));
      expect(client.monitoring, isTrue);
      ble.offline = true;
      ble.disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(ble.connectCalls, 2);
      expect(ble.lastTimeout, isNull);
      expect(client.report, isNull);
      expect(client.offlineUntil, isNotNull);
      expect(client.monitoring, isTrue);
      ble._connectionController!.add(
        ConnectionStateUpdate(
          deviceId: 'tester',
          connectionState: DeviceConnectionState.connected,
          failure: null,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(client.status, DeviceStatus.connected);
      expect(client.offlineUntil, isNull);
      expect(client.report, isNotNull);
      ble.disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await client.disconnect();
      expect(ble._connectionController!.hasListener, isFalse);
      expect(client.monitoring, isFalse);
    },
  );

  test(
    'OTA sends, verifies, activates, and checks a fresh postboot report',
    () async {
      final platform = _FakeReactiveBlePlatform()
        ..otaCharacteristicsPresent = true;
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform)
        ..statusUpdates = Stream<BleStatus>.value(BleStatus.ready);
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
      await _waitForOta(client);
      expect(client.otaSupported, isTrue);

      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 20));

      expect(ble.otaControls.map((value) => value.first), [1, 2, 3]);
      expect(ble.otaCompressedWrites, isEmpty);
      expect(ble.otaDataWrites, hasLength(1));
      expect(ble.otaDataWrites.single, [0, 0, 0, 0, ...image]);
      expect(ble.otaDigestMatched, isTrue);
      expect(client.report?.identity?.firmwareVersion, 'v0.0.0-new0002');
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
        ..corruptOtaFlashedDigest = true;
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
      await _waitForOta(client);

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
      ..disconnectAfterOtaData = true;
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
    await _waitForOta(client);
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
        ..keepOldVersionAfterActivation = true;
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
      await _waitForOta(client);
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
      ..disconnectAfterOtaData = true;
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
    await _waitForOta(client);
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
    // The ATT value limit is 512, leaving 508 bytes after the four-byte offset.
    expect(offsets, [0, 508]);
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
        ..rejectOtaOffsetOnce = 1016;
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
      const imageSize = 508 * 9 + 1;
      final firmware = File('${temp.path}/test.bin')
        ..writeAsBytesSync(
          List<int>.generate(imageSize, (index) => index & 0xff),
        );

      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await _waitForOta(client);
      await client
          .startFirmwareUpdate(firmware.path)
          .timeout(const Duration(seconds: 20));

      expect(ble.rejectOtaOffsetOnce, isNull);
      expect(ble.otaCommitOffsets, [1016, 3048, imageSize]);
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
        ..disconnectMidOtaBlock = scenario == 'mid-block disconnect';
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
      await _waitForOta(client);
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

  test('manual disconnect invalidates a delayed permission response', () async {
    final platform = _FakeReactiveBlePlatform();
    ReactiveBlePlatform.instance = platform;
    final ble = _FakeFlutterReactiveBle(platform);
    final gate = _FakeBlePermissionGate()..pending = Completer<bool>();
    final client = EtherGallopBleClient(ble: ble, permissionGate: gate);
    addTearDown(platform.close);
    addTearDown(client.dispose);
    await client.initialize();
    final connect = client.connect(
      const DeviceCandidate(id: 'tester', name: 'test', rssi: -60),
    );
    await client.disconnect();
    gate.pending!.complete(true);
    await connect;
    expect(ble.connectCalls, 0);
    expect(client.status, DeviceStatus.disconnected);
  });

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

  for (final scenario in ['ok', 'legacy', 'denied']) {
    test(
      'v3 discovery, secure subscription and early notifications: $scenario',
      () async {
        final platform = _FakeReactiveBlePlatform(
          notificationError: scenario == 'denied' ? StateError('denied') : null,
        );
        ReactiveBlePlatform.instance = platform;
        final ble = _FakeFlutterReactiveBle(platform)
          ..legacy = scenario == 'legacy';
        final client = EtherGallopBleClient(ble: ble);
        addTearDown(platform.close);
        addTearDown(client.dispose);
        await client.initialize();
        final ready = Completer<void>();
        client.addListener(() {
          if ((client.report != null || client.errorMessage != null) &&
              !ready.isCompleted) {
            ready.complete();
          }
        });
        await client.connect(
          const DeviceCandidate(id: 'tester', name: 'test', rssi: -60),
        );
        await ready.future.timeout(const Duration(seconds: 1));
        if (scenario != 'ok') {
          expect(client.report, isNull);
          expect(
            client.errorMessage,
            contains(scenario == 'legacy' ? 'Incompatible' : 'pairing'),
          );
          expect(await client.ping('test'), isFalse);
          expect(ble.requests, isEmpty);
          expect(ble.commands, isEmpty);
          return;
        }
        expect(ble.requests, [
          [3, 0],
        ]);
        expect(client.report!.identity!.boardVersion, 'dev-WS-S3-ETH');
        await client.refreshReports();
        expect(ble.requests, [
          [3, 0],
          [3, 0],
        ]);
        expect(ble.commands, isEmpty);
        ble.send(
          1,
          13,
          pb.Section(
            connection: pb.Connection(
              enabled: true,
              linkUp: true,
              linkId: 1,
              ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease(ip: '192.0.2.1')),
              ipv6: pb.Ipv6(addressId: 12),
            ),
          ),
        );
        ble.send(4, 13, pb.Section(ipv6: completeFamily(12, 1, ipv6: true)));
        await Future<void>.delayed(Duration.zero);
        expect(client.report!.ipv6?.runId, 1);
        await client.runDiagnostics();
        await client.runDiagnostics();
        expect(client.diagnosticsRequested, isTrue);
        ble.send(3, 13, pb.Section(ipv4: completeFamily(11, 2)));
        await Future<void>.delayed(Duration.zero);
        expect(client.diagnosticsRequested, isTrue);
        ble.send(4, 14, pb.Section(ipv6: completeFamily(12, 2, ipv6: true)));
        await Future<void>.delayed(Duration.zero);
        expect(client.diagnosticsRequested, isFalse);
        expect(ble.commands, ['netdiag']);
      },
    );
  }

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
    expect(ble.commands, ['ping 1.1.1.1 64', 'mtr google.com', 'stop']);
    expect(client.errorMessage, contains('IP address or DNS hostname'));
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
    expect(ble.commands, ['dhcp_flush', 'link_set 0', 'link_set 1']);
    expect(client.connectivityActionBusy, isFalse);
  });

  test(
    'diagnostic target writes validate and keep the session connected',
    () async {
      final platform = _FakeReactiveBlePlatform();
      ReactiveBlePlatform.instance = platform;
      final ble = _FakeFlutterReactiveBle(platform);
      final client = EtherGallopBleClient(ble: ble);
      addTearDown(platform.close);
      addTearDown(client.dispose);
      final ready = Completer<void>();
      client.addListener(() {
        if (client.report?.identity != null && !ready.isCompleted) {
          ready.complete();
        }
      });
      await client.initialize();
      await client.connect(
        const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
      );
      await ready.future.timeout(const Duration(seconds: 1));
      final write = client.setDiagnosticTarget;
      expect(await write(DiagnosticTarget.ipv4, '::1'), isFalse);
      expect(await write(DiagnosticTarget.ipv6, 'fe80::1'), isFalse);
      expect(await write(DiagnosticTarget.host, 'example.com:80'), isFalse);
      expect(await write(DiagnosticTarget.ipv4, '192.0.2.1'), isTrue);
      expect(await write(DiagnosticTarget.ipv6, 'fd00::1'), isTrue);
      expect(await write(DiagnosticTarget.host, 'lab.example'), isTrue);
      expect(ble.commands, [
        'set_ping4 192.0.2.1',
        'set_ping6 fd00::1',
        'set_dns80 lab.example',
      ]);
      expect(client.status, DeviceStatus.connected);
    },
  );

  for (final change in ['name', 'pin', 'both']) {
    test(
      'one $change update per secure session preserves exact input',
      () async {
        final platform = _FakeReactiveBlePlatform();
        ReactiveBlePlatform.instance = platform;
        final ble = _FakeFlutterReactiveBle(platform);
        final client = EtherGallopBleClient(ble: ble);
        addTearDown(platform.close);
        addTearDown(client.dispose);
        final ready = Completer<void>();
        client.addListener(() {
          if (client.report?.identity != null && !ready.isCompleted) {
            ready.complete();
          }
        });
        Future<bool> update() => switch (change) {
          'name' => client.setName('Bench Tester'),
          'pin' => client.setPin('000007'),
          _ => client.setNameAndPin('Bench Tester', '000007'),
        };
        expect(await update(), isFalse);
        await client.initialize();
        await client.connect(
          const DeviceCandidate(id: 'tester', name: 'EtherGallop', rssi: -50),
        );
        await ready.future.timeout(const Duration(seconds: 1));
        expect(await update(), isTrue);
        expect(await update(), isFalse);
        expect(ble.commands, [
          switch (change) {
            'name' => 'set_name Bench Tester',
            'pin' => 'set_pin 000007',
            _ => 'set_name_pin Bench Tester 000007',
          },
        ]);
      },
    );
  }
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
    expect(ble.commands, isEmpty);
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
  Completer<bool>? pending;

  @override
  Future<bool> ensureScanPermission() async {
    scanChecks++;
    return granted;
  }

  @override
  Future<bool> ensureConnectPermission() async {
    connectChecks++;
    if (pending != null) return pending!.future;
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
  bool legacy = false;
  int scanCalls = 0;
  int connectCalls = 0;
  bool offline = false;
  Duration? lastTimeout;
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

  Completer<void>? captureStatusGate;
  bool failCaptureStop = false;
  String firmware = 'v0.0.0-old0001';
  StreamController<ConnectionStateUpdate>? _connectionController;
  Stream<BleStatus>? statusUpdates;

  void send(int id, int revision, pb.Section section) {
    final bytes = section.writeToBuffer();
    final capacity = (mtuResult ?? 517) - 13;
    for (var start = 0; start < bytes.length; start += capacity) {
      platform.emit(
        frame(
          id,
          revision,
          bytes.skip(start).take(capacity).toList(),
          offset: start,
          size: bytes.length,
        ),
      );
    }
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
    lastTimeout = connectionTimeout;
    _connectionController = StreamController<ConnectionStateUpdate>();
    if (offline) return _connectionController!.stream;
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
        Uuid.parse(_refreshId),
        if (platform.captureCharacteristicsPresent) ...[
          Uuid.parse(_captureStatusId),
          Uuid.parse(_captureStreamId),
        ],
      ],
      // Capture stream and status are optional on older firmware.
      characteristics: [
        for (final uuid in [_commandId, _refreshId])
          DiscoveredCharacteristic(
            characteristicId: Uuid.parse(uuid),
            characteristicInstanceId: uuid,
            serviceId: Uuid.parse(_serviceId),
            isReadable: false,
            isWritableWithResponse: true,
            isWritableWithoutResponse: false,
            isNotifiable: false,
            isIndicatable: false,
          ),
        DiscoveredCharacteristic(
          characteristicId: Uuid.parse(
            legacy ? '7B9E4D4E-1A6B-4E81-9A6D-454748000002' : _reportId,
          ),
          characteristicInstanceId: 'report-instance',
          serviceId: Uuid.parse(_serviceId),
          isReadable: false,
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
    throw StateError('Unexpected characteristic read');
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
          firmware = 'v0.0.0-new0002';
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

    expect(characteristic.characteristicId, Uuid.parse(_refreshId));
    expect(value.first, 3);
    requests.add(value);
    final sections = [
      pb.Section(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease(ip: '192.0.2.1')),
        ),
      ),
      pb.Section(
        identity: pb.Identity(
          deviceName: 'Tester',
          boardVersion: 'dev-WS-S3-ETH',
          firmwareVersion: firmware,
          pingIpv4: '1.1.1.1',
          pingIpv6: '2606:4700:4700::1111',
          dnsTcpHost: 'google.com',
        ),
      ),
      pb.Section(ipv4: completeFamily(11, 1)),
      pb.Section(ipv6: pb.Family(state: pb.Family_State.NOT_APPLICABLE)),
      for (var i = 5; i <= 8; i++) pb.Section(clear_9: true),
    ];
    for (var id = 1; id <= 8; id++) {
      if (value.last == 0 || value.last == id) send(id, 12, sections[id - 1]);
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

Future<void> _waitForOta(EtherGallopBleClient client) async {
  final ready = Completer<void>();
  void check() {
    if (client.otaSupported && !ready.isCompleted) ready.complete();
  }

  client.addListener(check);
  check();
  try {
    await ready.future.timeout(const Duration(seconds: 2));
  } finally {
    client.removeListener(check);
  }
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
