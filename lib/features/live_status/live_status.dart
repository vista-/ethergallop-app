import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/ble/ethergallop_ble_client.dart';
import '../../data/ble/generated/report.pb.dart' as pb;
import '../../domain/ethergallop_report.dart';
import '../../domain/ipv6_format.dart';

String _ping(pb.Family? family, int addressId, bool unavailable) {
  if (unavailable) return 'Unavailable';
  if (family == null || family.addressId != addressId) return 'Waiting';
  final ping = family.ping1111;
  return switch (ping.state) {
    pb.TestState.DONE => ping.received > 0 ? 'OK' : 'Failed',
    pb.TestState.FAILED => 'Failed',
    pb.TestState.SKIPPED => 'Skipped',
    pb.TestState.RUNNING => 'Testing',
    _ => 'Waiting',
  };
}

String _light(String result) => switch (result) {
  'OK' => 'ok',
  'Failed' || 'Unavailable' || 'Skipped' => 'failed',
  _ => 'waiting',
};

/// Only display values cross the lock-screen boundary.
Map<String, String> liveStatus(
  EtherGallopReport? report, {
  required DateTime? offlineUntil,
  required bool dhcpTimedOut,
}) {
  final c = report?.connection;
  final up = offlineUntil == null && c != null && c.enabled && c.linkUp;
  final ip = up && report!.ipv4Configured
      ? InternetAddress.tryParse(report.ipv4Dhcp?.ip ?? '')
      : null;
  final address = up && report!.ipv6Configured
      ? InternetAddress.tryParse(c.ipv6.address)
      : null;
  final prefix4 = report?.ipv4PrefixLength;
  final prefix6 = c?.ipv6.hasPrefixLength() == true
      ? c!.ipv6.prefixLength
      : null;
  final v4 =
      ip?.type == InternetAddressType.IPv4 && ip != InternetAddress.anyIPv4
      ? ip!.address + (prefix4 == null ? '' : '/$prefix4')
      : '';
  final v6 =
      address?.type == InternetAddressType.IPv6 &&
          address != InternetAddress.anyIPv6
      ? formatIpv6Bytes(address!.rawAddress) +
            (prefix6 == null ? '' : '/$prefix6')
      : '';
  final invalidLease = up && report!.ipv4Configured && v4.isEmpty;
  final ping = v4.isEmpty
      ? '—'
      : _ping(report!.ipv4, c!.ipv4.addressId, report.unavailable.contains(3));
  final ping6 = v6.isEmpty
      ? '—'
      : _ping(report!.ipv6, c!.ipv6.addressId, report.unavailable.contains(4));
  final (link, light) = switch (c) {
    _ when offlineUntil != null => ('Offline', 'waiting'),
    null when report?.unavailable.contains(1) == true => (
      'Unavailable',
      'failed',
    ),
    null => ('Checking', 'waiting'),
    _ when !c.enabled => ('Disabled', 'idle'),
    _ when !c.linkUp => ('Down', 'failed'),
    _ when invalidLease => ('Up', 'failed'),
    _ when v4.isEmpty => ('Up', dhcpTimedOut ? 'failed' : 'waiting'),
    _ => ('Up', _light(ping)),
  };
  return {
    'light': light,
    'link': link,
    'dhcp': !up
        ? '—'
        : v4.isNotEmpty
        ? 'OK'
        : invalidLease
        ? 'Invalid'
        : dhcpTimedOut
        ? 'Timed out'
        : 'Acquiring',
    'ping': ping,
    'ping6': ping6,
    'ipv4': v4,
    'ipv6': v6,
    'light6': v6.isEmpty ? 'idle' : _light(ping6),
    if (offlineUntil != null)
      'until': offlineUntil.millisecondsSinceEpoch.toString(),
  };
}

class LiveStatusPublisher {
  LiveStatusPublisher(this.client) {
    client.addListener(_changed);
  }

  static const _channel = MethodChannel('horse.ip.ethergallop/live_status');
  final EtherGallopBleClient client;
  Timer? _timer;
  int? _waitingLink;
  DateTime? _deadline;
  Map<String, String>? _last;

  void resume() {
    client.resumeMonitoring();
    _changed(force: true);
  }

  void _changed({bool force = false}) {
    final report = client.report;
    final waiting =
        client.monitoring &&
            report?.linkUp == true &&
            report!.connection!.enabled &&
            !report.ipv4Configured
        ? report.connection!.linkId
        : null;
    if (_waitingLink != waiting) {
      _waitingLink = waiting;
      _timer?.cancel();
      _deadline = null;
      if (waiting != null) {
        _deadline = DateTime.now().add(addressWait);
        _timer = Timer(addressWait, _changed);
      }
    }
    final next = client.monitoring
        ? liveStatus(
            report,
            offlineUntil: client.offlineUntil,
            dhcpTimedOut:
                _deadline != null &&
                (!_timer!.isActive || !DateTime.now().isBefore(_deadline!)),
          )
        : const <String, String>{};
    if (next['dhcp'] == 'Acquiring' && _deadline != null) {
      next['dhcpDeadline'] = _deadline!.millisecondsSinceEpoch.toString();
    }
    if (!force && mapEquals(next, _last)) return;
    _last = next;
    unawaited(_send(next));
  }

  Future<void> _send(Map<String, String> values) async {
    try {
      await _channel.invokeMethod<void>(
        values.isEmpty ? 'stop' : 'update',
        values,
      );
    } on PlatformException catch (error) {
      debugPrint('Live status unavailable: ${error.code}');
    } on MissingPluginException {
      // Preview and test engines have no native status surface.
    }
  }

  void dispose() {
    client.removeListener(_changed);
    _timer?.cancel();
  }
}
