import '../../data/ble/generated/report.pb.dart' as pb;

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/domain/ipv6_format.dart';
import 'package:ethergallop/domain/ptp.dart';

// Device and packet strings must stay on one line and cannot add Markdown.
String markdownField(String value) => value
    .replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ')
    .replaceAllMapped(RegExp(r'[\\\[\]<>*_\x60|~]'), (m) => '\\${m[0]}');

/// Renders connection and tester report fields as Markdown.
///
/// Missing reports and empty sections produce explicit no-data text.
String statusMarkdown({
  required String title,
  required EtherGallopReport? report,
  required DeviceStatus status,
  String? deviceName,
}) {
  final out = StringBuffer('# ${markdownField(title)}\n\n## Connection\n\n')
    ..writeln('Status: ${status.name}')
    ..writeln('Device: ${markdownField(deviceName ?? '—')}')
    ..writeln('\n## Ethernet and DHCP\n');
  if (report == null) {
    out.write(
      'No tester report available.\n\n## IP diagnostics\n\nNo data available.\n\n## LLDP neighbor\n\nNo data available.\n',
    );
    return out.toString();
  }

  final c = report.connection;
  if (c == null) out.writeln('Connection details unavailable.');
  if (c != null) {
    out.writeln('Ethernet: ${c.enabled ? 'Enabled' : 'Disabled'}');
    out.writeln('Link: ${c.linkUp ? 'Up' : 'Down'}');
    final lease = report.ipv4Dhcp;
    out.writeln(
      'IPv4: ${report.ipv4Configured ? 'Configured' : 'Not configured'}',
    );
    if (lease != null) {
      out.writeln('Address: ${markdownField(lease.ip)}');
      out.writeln('Gateway: ${markdownField(lease.gateway)}');
      out.writeln('Netmask: ${markdownField(lease.netmask)}');
      out.writeln(
        'DNS: ${markdownField(lease.dnsMain)} ${markdownField(lease.dnsBackup)}',
      );
      out.writeln(
        'Lease / renew / rebind (s): ${lease.leaseTimeS} / ${lease.renewTimeS} / ${lease.rebindTimeS}',
      );
      if (lease.capportOptionPresent) {
        out.writeln(
          'Captive portal option: ${lease.capportOptionCaptive ? 'Captive' : 'Unrestricted'}',
        );
      }
    }
    if (report.options case final options?) {
      out.writeln('DHCP options (${options.rawOptions.length})');
      for (final o in options.rawOptions) {
        final raw = o.value
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        out.writeln(
          '${dhcp4OptionName(o.code)} (${o.originalLength} bytes): ${o.originalLength > o.value.length ? '$raw (truncated)' : markdownField(decodeDhcp4OptionValue(o.code, o.value))}',
        );
      }
    }
    final v = c.ipv6;
    out.writeln(
      'IPv6: ${report.ipv6Configured ? 'Configured' : 'Not configured'}',
    );
    out.writeln(
      'SLAAC: ${_display(v.address)}${v.hasPrefixLength() ? '/${v.prefixLength}' : ''}',
    );
    out.writeln(
      'Link-local: ${_display(v.linkLocalAddress)}${v.hasLinkLocalPrefixLength() ? '/${v.linkLocalPrefixLength}' : ''}',
    );
    out.writeln('Router: ${_display(v.router)} (${v.routerLifetimeS} s)');
    out.writeln(
      'RA seen: ${v.raSeen}, managed: ${v.raManaged}, other: ${v.raOther}',
    );
    out.writeln('DHCPv6 enabled: ${v.dhcp6Enabled}');
    out.writeln('DNS: ${_display(v.dnsMain)} ${_display(v.dnsBackup)}');
  } else {
    out.writeln('No connection data available.');
  }
  out.writeln('\n## IP diagnostics');
  for (final (name, f) in [('IPv4', report.ipv4), ('IPv6', report.ipv6)]) {
    out.writeln('\n### $name — ${familyStatus(f)}');
    if (f == null || f.state == pb.Family_State.NOT_APPLICABLE) continue;
    if (f.hasStartedMs()) out.writeln('Uptime at test: ${testUptime(f)}');
    void probes(String label, pb.Probes p) {
      out.write('$label: ${testStatus(p.state, p.reason)}');
      if (p.state == pb.TestState.DONE) {
        out.write(
          ' ${p.received}/${p.sent}, ${p.lossPct.toStringAsFixed(1)}% loss',
        );
        if (p.received > 0) {
          out.write(
            ', RTT min/avg/max ${[p.rttMinMs, p.rttAvgMs, p.rttMaxMs].map((n) => n.toStringAsFixed(1)).join('/')} ms, jitter ${p.jitterMs.toStringAsFixed(1)} ms',
          );
        }
        if (label == 'STUN') {
          out.write(
            ', out of order ${p.outOfOrder} (${p.outOfOrderPct.toStringAsFixed(1)}%)',
          );
        }
      }
      out.writeln();
    }

    probes('Gateway ping', f.pingGateway);
    if (f.hasCaptivePortal()) {
      out.writeln('Captive portal: ${portalStatus(f.captivePortal)}');
    }
    final direct = internetPingTarget(f, ipv6: name == 'IPv6');
    final host = dnsTarget(f);
    probes('Internet ping ($direct)', f.ping1111);
    probes('DNS Ping ($host)', f.pingGoogle);
    final t = f.tcpGoogle80;
    out.writeln(
      'DNS TCP :80 ($host): ${t.state == pb.TestState.DONE ? 'port ${t.port}, ${t.ok ? 'Success' : 'Failed'}, ${t.connectMs.toStringAsFixed(1)} ms' : testStatus(t.state, t.reason)}',
    );
    if (f.hasStun()) probes('STUN', f.stun);
    final e = f.externalIp;
    out.writeln(
      'External $name: ${e.state == pb.TestState.DONE ? _display(observedText(e.address)) : testStatus(e.state, e.reason)}',
    );
    final m = f.pmtud;
    out.writeln(
      'Path MTU: ${m.state == pb.TestState.DONE ? '${m.pmtu} bytes' : testStatus(m.state, m.reason)}${m.error == 0 ? '' : ' (${m.error})'}',
    );
  }
  out.writeln('\n## LLDP neighbor\n');
  final n = report.lldp;
  if (n == null) {
    out.writeln(
      report.unavailable.contains(6)
          ? 'LLDP unavailable.'
          : 'No LLDP neighbor detected.',
    );
  } else {
    out.writeln('System name: ${markdownField(observedText(n.systemName))}');
    out.writeln('Port name: ${markdownField(observedText(n.portDescription))}');
    out.writeln(
      'Description: ${markdownField(observedText(n.systemDescription))}',
    );
    out.writeln('VLAN ID: ${n.hasPvid() ? n.pvid : 'Not advertised'}');
    out.writeln('VLAN name: ${markdownField(observedText(n.vlanName))}');
    out.writeln('TTL: ${n.ttlS} s');
  }
  return out.toString();
}

String ptpMarkdown({
  required String title,
  required EtherGallopReport? report,
}) {
  final ptp = report?.ptp;
  final out = StringBuffer(
    '# ${markdownField(title)}\n\n## PTP observation\n\n',
  );
  if (ptp == null) {
    out.write('No PTP snapshot available.\n');
    return out.toString();
  }

  out.writeln('State: ${ptp.state.name.toLowerCase()}');
  out.writeln('Context: ${ptp.contextLabel}');
  if (ptp.state == Ptp_State.STALE) {
    out.writeln('This is the last observation. It is stale.');
  } else if (ptp.state == Ptp_State.ERROR) {
    out.writeln(
      'This observation has an error. Measurements may not be current.',
    );
    out.writeln('Status code: ${_display(ptp.statusCode)}');
  }
  out.writeln('Receive age: ${_withUnit(ptp.lastRxAgeMs, 'ms')}');
  out.writeln(
    'Observed best candidate: ${ptp.observedBest == true ? 'Yes (partial observed result)' : 'No'}',
  );
  out.writeln('Local identity: ${clockId(ptp.localId)}');
  out.writeln(
    'Selected master: ${ptp.hasMasterId() ? clockId(ptp.masterId) : '—'}',
  );
  out.writeln(
    'Master port: ${ptp.hasMasterId() ? _display(ptp.masterPortNumber) : '—'}',
  );
  out.writeln('Grandmaster: ${ptp.hasGmId() ? clockId(ptp.gmId) : '—'}');
  out.writeln('Domain: ${_display(ptp.domain)}');
  out.writeln('Transport specific: ${_display(ptp.transportSpecific)}');
  out.writeln('Profile: ${_display(ptp.profile)}');
  out.writeln('Timestamp mode: ${_display(ptp.timestampMode)}');

  final sampleValid = ptp.current;
  out.writeln(
    'Offset residual: ${_measurement(ptp.offsetNs.toInt(), ptp.hasOffsetNs() && sampleValid, 'ns')}',
  );
  out.writeln(
    'Path delay: ${_measurement(ptp.pathDelayNs.toInt(), ptp.hasPathDelayNs() && sampleValid, 'ns')}',
  );
  out.writeln(
    'Frequency rate: ${_measurement(ptp.ratePpb, ptp.hasRatePpb() && sampleValid, 'ppb')}',
  );
  final time = ptp.hasLocalPtpTimeNs() && sampleValid
      ? formatPtpClock(ptp.anchor, Duration.zero)
      : null;
  out.writeln('Estimated local PTP timescale time: ${time ?? '—'} (not UTC)');
  final announce = ptp.hasAnnounce() ? ptp.announce : null;
  if (announce != null) {
    out.write('\n### Announce dataset\n');
    out.writeln('Priority 1: ${announce.priority1}');
    out.writeln('Priority 2: ${announce.priority2}');
    out.writeln('Clock class: ${announce.clockClass}');
    out.writeln('Clock accuracy: ${announce.clockAccuracy}');
    out.writeln(
      'Offset scaled log variance: ${announce.offsetScaledLogVariance}',
    );
    out.writeln('Steps removed: ${announce.stepsRemoved}');
    out.writeln('UTC offset: ${announce.utcOffset}');
    out.writeln('Time traceable: ${announce.timeTraceable}');
    out.writeln('Frequency traceable: ${announce.frequencyTraceable}');
    out.writeln('PTP timescale: ${announce.ptpTimescale}');
  } else {
    out.write('\nAnnounce dataset: —\n');
  }
  out.write('\n### Message counters\n');
  out.writeln('Sync count: ${_display(ptp.syncCount)}');
  out.writeln('Follow up count: ${_display(ptp.followUpCount)}');
  out.writeln('Delay request count: ${_display(ptp.delayReqCount)}');
  out.writeln('Delay response count: ${_display(ptp.delayRespCount)}');
  out.writeln('Announce count: ${_display(ptp.announceCount)}');
  out.write(
    '\nSoftware timestamps limit precision. These values are observations and estimates, not synchronization status.\n',
  );
  return out.toString();
}

String _withUnit(Object? value, String unit) =>
    value == null ? '—' : '$value $unit';

String _measurement(num? value, bool valid, String unit) =>
    valid ? _withUnit(value, unit) : '—';

String _display(Object? value) => value == null || value == ''
    ? '—'
    : markdownField(formatIpv6Literal(value.toString()));

/// Renders captured Ethernet packets as a compact Markdown packet summary.
///
/// Decodes bounded Ethernet, VLAN, IPv4, IPv6, and common transport headers.
/// Incomplete or malformed headers produce summary lines without reading beyond captured bytes.
String captureMarkdown({
  required String title,
  required List<CaptureRecord> records,
}) {
  final out = StringBuffer('# ${markdownField(title)}\n\n```text\n');
  for (final record in records) {
    final b = record.bytes;
    out.writeln('=====|');
    if (b.length < 14) {
      out.writeln('Eth  | Incomplete Ethernet header (${b.length}/14 bytes)');
      continue;
    }
    final decoded = decodeCapturePacket(record);
    final src = decoded.sourceMac!.toUpperCase(),
        dst = decoded.destinationMac!.toUpperCase();
    final offset = 14 + 4 * decoded.vlanIds.length;
    final type = decoded.etherType;
    if (type == null) {
      out.writeln(
        'Eth  | ${decoded.summary.replaceAll(RegExp(r'[\x00-\x1f]'), ' ')}',
      );
      continue;
    }
    final typeName = switch (type) {
      0x86dd => 'IPv6',
      0x0800 => 'IPv4',
      0x0806 => 'ARP',
      0x88cc => 'LLDP',
      _ => '0x${type.toRadixString(16).padLeft(4, '0')}',
    };
    out.writeln(
      'Eth  | $src > $dst et $typeName len ${record.originalLength}${record.truncated ? ' (captured ${b.length}; truncated)' : ''}',
    );
    if (type == 0x86dd) {
      if (decoded.sourceAddress == null) {
        out.writeln('Ip6  | Incomplete or malformed IPv6 header');
        continue;
      }
      final payloadLength = _be16(b, offset + 4);
      final next = b[offset + 6];
      final trafficClass = ((b[offset] & 15) << 4) | (b[offset + 1] >> 4);
      final flow =
          ((b[offset + 1] & 15) << 16) | (b[offset + 2] << 8) | b[offset + 3];
      final source = decoded.sourceAddress, target = decoded.destinationAddress;
      out.writeln(
        'Ip6  | $source > $target tc $trafficClass fl $flow len $payloadLength ttl ${b[offset + 7]} proto ${_proto(next)}',
      );
    } else if (type == 0x0800) {
      if (decoded.sourceAddress == null) {
        out.writeln('Ip4  | Incomplete or malformed IPv4 header');
        continue;
      }
      final source = decoded.sourceAddress, target = decoded.destinationAddress;
      final totalLength = _be16(b, offset + 2);
      final protocol = b[offset + 9];
      out.writeln(
        'Ip4  | $source > $target tc ${b[offset + 1]} len $totalLength ttl ${b[offset + 8]} proto ${_proto(protocol)}',
      );
    } else if (type == 0x0806 || type == 0x88cc) {
      out.writeln(
        '${type == 0x0806 ? 'ARP  ' : 'LLDP '}| ${decoded.summary.replaceAll(RegExp(r'[\x00-\x1f]'), ' ')}',
      );
    }
    if (decoded.transport case final range?) {
      _writeTransport(out, b, range.start, range.end, decoded.ipProtocol!);
    }
  }
  if (records.isEmpty) out.writeln('No captured packets.');
  out.write('```\n');
  return out.toString();
}

void _writeTransport(
  StringBuffer out,
  List<int> b,
  int offset,
  int end,
  int protocol,
) {
  if (protocol == 17) {
    if (end - offset < 8) {
      out.writeln('UDP  | Incomplete UDP header');
      return;
    }
    out.writeln(
      'UDP  | ${_be16(b, offset)} > ${_be16(b, offset + 2)} len ${_be16(b, offset + 4)} chk ${_be16(b, offset + 6)}',
    );
  } else if (protocol == 6) {
    if (end - offset < 20) {
      out.writeln('TCP  | Incomplete TCP header');
      return;
    }
    out.writeln(
      'TCP  | ${_be16(b, offset)} > ${_be16(b, offset + 2)} seq ${_be32(b, offset + 4)} ack ${_be32(b, offset + 8)} win ${_be16(b, offset + 14)} chk ${_be16(b, offset + 16)}',
    );
  } else if (protocol == 58 || protocol == 1) {
    final label = protocol == 58 ? 'ICMP6' : 'ICMP ';
    if (end - offset < 4) {
      out.writeln('$label| Incomplete ICMP header');
      return;
    }
    final type = b[offset], code = b[offset + 1];
    final typeName = protocol == 58 && type == 1
        ? 'DestinationUnreachable'
        : '$type';
    final codeName = protocol == 58 && type == 1 && code == 4
        ? 'PortUnreachable'
        : '$code';
    out.writeln(
      '$label| type $typeName code $codeName chk ${_be16(b, offset + 2)}',
    );
  }
}

int _be16(List<int> bytes, int offset) =>
    bytes[offset] << 8 | bytes[offset + 1];
int _be32(List<int> bytes, int offset) =>
    _be16(bytes, offset) << 16 | _be16(bytes, offset + 2);
String _proto(int number) =>
    const {1: 'Icmp', 6: 'Tcp', 17: 'Udp', 58: 'Icmp6'}[number] ?? '$number';
