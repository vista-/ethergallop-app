import 'dart:convert';
import 'dart:io';

import '../data/ble/generated/report.pb.dart' as pb;

const addressWait = Duration(seconds: 8);

/// A point-in-time view. Published messages are frozen at the BLE boundary.
class EtherGallopReport {
  const EtherGallopReport({
    this.connection,
    this.identity,
    this.ipv4,
    this.ipv6,
    this.options,
    this.lldp,
    this.route,
    this.ptp,
    this.unavailable = const {},
  });

  final pb.Connection? connection;
  final pb.Identity? identity;
  final pb.Family? ipv4, ipv6;
  final pb.Options? options;
  final pb.Neighbor? lldp;
  final pb.Route? route;
  final pb.Ptp? ptp;
  final Set<int> unavailable;

  bool get linkUp => connection?.linkUp ?? false;
  bool get ipv4Configured => (connection?.ipv4.addressId ?? 0) != 0;
  bool get ipv6Configured => (connection?.ipv6.addressId ?? 0) != 0;
  bool get canRunDiagnostics =>
      linkUp &&
      (ipv4Configured || ipv6Configured) &&
      ipv4?.state != pb.Family_State.PENDING &&
      ipv6?.state != pb.Family_State.PENDING;
  pb.Lease? get ipv4Dhcp =>
      connection?.ipv4.hasDhcp() == true ? connection!.ipv4.dhcp : null;

  int? get ipv4PrefixLength {
    final mask = InternetAddress.tryParse(ipv4Dhcp?.netmask ?? '');
    if (mask == null || mask.type != InternetAddressType.IPv4) return null;
    final bits = mask.rawAddress
        .map((byte) => byte.toRadixString(2).padLeft(8, '0'))
        .join();
    if (bits.contains('01')) return null;
    return bits.lastIndexOf('1') + 1;
  }

  bool get routeProbeActive => route?.active ?? false;
}

String observedText(List<int> bytes) =>
    utf8.decode(bytes, allowMalformed: true);

String testStatus(pb.TestState state, pb.Reason reason) {
  final detail = switch (reason) {
    pb.Reason.DNS => 'DNS',
    pb.Reason.SETUP => 'Setup',
    pb.Reason.TIMEOUT => 'Timeout',
    pb.Reason.IO => 'I/O',
    pb.Reason.NO_GATEWAY => 'No gateway',
    pb.Reason.CAPTIVE_PORTAL => 'Captive portal',
    _ => null,
  };
  final label = switch (state) {
    pb.TestState.DONE => 'Done',
    pb.TestState.RUNNING => 'Running',
    pb.TestState.WAITING => 'Waiting',
    pb.TestState.SKIPPED => 'Skipped',
    pb.TestState.FAILED => 'Failed',
    _ => 'Unavailable',
  };
  return detail == null ? label : '$label ($detail)';
}

String portalStatus(pb.Portal p) {
  if (p.state != pb.TestState.DONE || !p.hasVerdict()) {
    return testStatus(p.state, p.reason);
  }
  return switch (p.verdict) {
    pb.Portal_Verdict.DETECTED => 'Detected',
    pb.Portal_Verdict.NOT_DETECTED => 'Not detected',
    _ => 'Unknown',
  };
}

// Older firmware used fixed targets and omitted them from the report.
String internetPingTarget(pb.Family family, {required bool ipv6}) {
  if (family.pingTarget.isNotEmpty) return family.pingTarget;
  return ipv6 ? '2606:4700:4700::1111' : '1.1.1.1';
}

String dnsTarget(pb.Family family) =>
    family.dnsTcpHost.isEmpty ? 'google.com' : family.dnsTcpHost;

String testUptime(pb.Family family) =>
    '${(family.startedMs.toInt() / 1000).toStringAsFixed(3)} s';

String familyStatus(pb.Family? f) => switch (f?.state) {
  pb.Family_State.PENDING => 'In progress',
  pb.Family_State.COMPLETE => 'Complete',
  pb.Family_State.NOT_APPLICABLE => 'Not applicable',
  _ => 'Unavailable',
};
