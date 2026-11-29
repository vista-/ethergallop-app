import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ask for permission to scan for Bluetooth devices.
///
/// Return true when the app has permission. Return false when it does not.
abstract class BlePermissionGate {
  /// Ask for permission to scan for Bluetooth devices.
  Future<bool> ensureScanPermission();

  /// Ask for permission to connect to Bluetooth devices.
  Future<bool> ensureConnectPermission();
}

/// Use the platform permission prompt for Bluetooth access.
///
/// On platforms other than Android, this gate returns true.
class MethodChannelBlePermissionGate implements BlePermissionGate {
  /// Create a gate that uses the Android permission channel.
  const MethodChannelBlePermissionGate();

  static const MethodChannel _channel = MethodChannel(
    'com.example.ethergallop/ble_permissions',
  );

  @override
  Future<bool> ensureScanPermission() =>
      _ensurePermission('ensureScanPermission');

  @override
  Future<bool> ensureConnectPermission() =>
      _ensurePermission('ensureConnectPermission');

  Future<bool> _ensurePermission(String method) async {
    if (kIsWeb || !Platform.isAndroid) {
      return true;
    }
    return await _channel.invokeMethod<bool>(method) ?? false;
  }
}

/// The default Bluetooth permission gate for this app.
const BlePermissionGate blePermissionGate = MethodChannelBlePermissionGate();
