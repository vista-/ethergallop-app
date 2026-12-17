import 'dart:async';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/domain/tester_identity.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

class FakeTesterClient extends EtherGallopClient {
  DeviceStatus currentStatus = DeviceStatus.disconnected;
  String? currentDeviceName;
  String? currentErrorMessage;
  EtherGallopReport? currentReport;

  bool scanStarted = false;
  bool diagnosticsRequestedValue = false;
  final List<String> pingTargets = [];
  final List<String> mtrTargets = [];
  int stopRouteProbeCount = 0;
  bool captureSupportedValue = false;
  bool connectivityActionBusyValue = false;
  int flushAddressCalls = 0;
  final List<bool> linkEnabledCalls = [];
  bool captureBusyValue = false;
  CaptureStatus? captureStatusValue;
  List<CaptureRecord> captureRecordsValue = [];
  int? captureFirstTimestampUsValue;
  String? captureErrorValue;
  int captureEvictedValue = 0;
  int captureDiscardedBatchesValue = 0;
  int captureMalformedBatchesValue = 0;
  int captureBatchGapsValue = 0;
  int captureRecordGapsValue = 0;
  int captureStarts = 0;
  int captureStops = 0;
  Completer<bool>? captureStartCompleter;
  final List<String> identityNameCalls = [];
  final List<String> identityPinCalls = [];
  final List<(String, String)> identityCombinedCalls = [];
  int disconnectCalls = 0;

  @override
  DeviceStatus get status => currentStatus;

  @override
  BleStatus get bluetoothStatus => BleStatus.ready;

  @override
  String? get deviceName => currentDeviceName;

  @override
  List<DeviceCandidate> get devices => const [];

  @override
  EtherGallopReport? get report => currentReport;

  @override
  String? get errorMessage => currentErrorMessage;

  @override
  bool get diagnosticsRequested => diagnosticsRequestedValue;

  @override
  bool get connectivityActionBusy => connectivityActionBusyValue;

  @override
  bool get captureSupported => captureSupportedValue;
  @override
  bool get captureBusy => captureBusyValue;
  @override
  CaptureStatus? get captureStatus => captureStatusValue;
  @override
  List<CaptureRecord> get captureRecords => captureRecordsValue;
  @override
  int? get captureFirstTimestampUs => captureFirstTimestampUsValue;
  @override
  String? get captureError => captureErrorValue;
  @override
  int get captureEvicted => captureEvictedValue;
  @override
  int get captureDiscardedBatches => captureDiscardedBatchesValue;
  @override
  int get captureMalformedBatches => captureMalformedBatchesValue;
  @override
  int get captureBatchGaps => captureBatchGapsValue;
  @override
  int get captureRecordGaps => captureRecordGapsValue;

  @override
  Future<void> initialize() async {}
  int refreshCount = 0;
  @override
  Future<void> refreshReports() async {
    refreshCount++;
  }

  @override
  Future<void> scan() async {
    scanStarted = true;
    currentStatus = DeviceStatus.scanning;
    notifyListeners();
  }

  @override
  Future<void> stopScan() async {
    currentStatus = DeviceStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<void> connect(DeviceCandidate device) async {}

  final targetWrites = <String>[];
  @override
  Future<bool> setDiagnosticTarget(DiagnosticTarget target, String value) async {
    targetWrites.add('${target.command} $value');
    return true;
  }

  @override
  Future<bool> setName(String name) async {
    identityNameCalls.add(name);
    return true;
  }

  @override
  Future<bool> setPin(String pin) async {
    identityPinCalls.add(pin);
    return true;
  }

  @override
  Future<bool> setNameAndPin(String name, String pin) async {
    identityCombinedCalls.add((name, pin));
    return true;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    currentStatus = DeviceStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<void> runDiagnostics() async {
    diagnosticsRequestedValue = true;
    notifyListeners();
  }

  @override
  Future<bool> flushAddress() async {
    flushAddressCalls++;
    return true;
  }

  @override
  Future<bool> setLinkEnabled(bool enabled) async {
    linkEnabledCalls.add(enabled);
    return true;
  }

  @override
  Future<bool> ping(String host) async {
    pingTargets.add(host);
    return true;
  }

  @override
  Future<bool> startMtr(String host) async {
    mtrTargets.add(host);
    return true;
  }

  @override
  Future<bool> stopRouteProbe() async {
    stopRouteProbeCount++;
    return true;
  }

  @override
  Future<bool> startCapture() async {
    captureStarts++;
    return captureStartCompleter?.future ?? true;
  }

  @override
  Future<bool> stopCapture() async {
    captureStops++;
    captureStatusValue = null;
    return true;
  }

  @override
  Future<void> refreshCaptureStatus() async {}
  @override
  void clearCaptureRecords() {
    captureRecordsValue = [];
    captureFirstTimestampUsValue = null;
  }

  void publishReport(EtherGallopReport report) {
    currentReport = report;
    notifyListeners();
  }
}
