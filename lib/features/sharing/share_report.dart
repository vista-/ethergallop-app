import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/domain/ipv6_format.dart';

/// Renders connection and tester report fields as Markdown.
///
/// Missing reports and empty sections produce explicit no-data text.
String statusMarkdown({
  required String title,
  required EtherGallopReport? report,
  required DeviceStatus status,
  String? deviceName,
}) {
  final out = StringBuffer('# $title\n\n## Connection\n\n')
    ..writeln('Status: ${status.name}')
    ..writeln('Device: ${deviceName ?? '—'}')
    ..writeln('\n## Ethernet and DHCP\n');
  if (report == null) {
    out.write(
      'No tester report available.\n\n## IP diagnostics\n\nNo data available.\n\n## LLDP neighbor\n\nNo data available.\n',
    );
    return out.toString();
  }
  out.writeln('Link: ${report.linkUp ? 'Up' : 'Down'}');
  out.writeln(
    'IPv4: ${report.ipv4Configured ? 'Configured' : 'Not configured'}',
  );
  _writeMap(out, report.section('dhcp'), const {
    'valid': 'Lease valid',
    'ip': 'Address',
    'gateway': 'Gateway',
    'netmask': 'Netmask',
    'dnsMain': 'DNS',
    'dnsBackup': 'Backup DNS',
    'leaseTimeS': 'Lease time (s)',
    'renewTimeS': 'Renew in (s)',
    'rebindTimeS': 'Rebind in (s)',
    'capportOptionPresent': 'Captive portal option present',
    'capportOptionCaptive': 'Captive portal',
    'rawOptions': 'DHCP options',
  });
  out.write('\n## IP diagnostics\n');
  _writeMap(out, report.section('netdiag'), const {
    'uptimeS': 'Uptime at pass (s)',
    'captivePortal': 'Captive portal',
    'pingGateway': 'Gateway ping',
    'ping1111': '1.1.1.1 ping',
    'pingGoogle': 'Google ping',
    'tcpGoogle80': 'TCP Google port 80',
    'stun': 'STUN',
    'externalIp': 'External IP',
    'pmtud': 'Path MTU discovery',
  });
  out.write('\n## LLDP neighbor\n');
  _writeMap(out, report.section('lldp'), const {
    'systemName': 'System name',
    'portDescription': 'Port',
    'systemDescription': 'Description',
    'pvidPresent': 'VLAN advertised',
    'pvid': 'VLAN ID',
    'ttlS': 'Expires in (s)',
  });
  return out.toString();
}

void _writeMap(
  StringBuffer out,
  Map<String, dynamic>? values,
  Map<String, String> labels,
) {
  if (values == null || values.isEmpty) {
    out.write('No data available.\n');
    return;
  }
  for (final entry in values.entries) {
    out.writeln(
      '${labels[entry.key] ?? _label(entry.key)}: ${_display(entry.value)}',
    );
  }
}

String _label(String key) => key
    .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
    .replaceFirstMapped(RegExp(r'^[a-z]'), (m) => m[0]!.toUpperCase());

String _display(Object? value) {
  if (value == null) return '—';
  if (value is Map) {
    return value.entries
        .map((e) => '${e.key}: ${_display(e.value)}')
        .join('; ');
  }
  if (value is List) return value.map(_display).join(', ');
  return formatIpv6Literal(value.toString());
}

/// Renders captured Ethernet packets as a compact Markdown packet summary.
///
/// Decodes bounded Ethernet, VLAN, IPv4, IPv6, and common transport headers.
/// Incomplete or malformed headers produce summary lines without reading beyond captured bytes.
String captureMarkdown({
  required String title,
  required List<CaptureRecord> records,
}) {
  final out = StringBuffer('# $title\n\n```text\n');
  for (final record in records) {
    final b = record.bytes;
    out.writeln('=====|');
    if (b.length < 14) {
      out.writeln('Eth  | Incomplete Ethernet header (${b.length}/14 bytes)');
      continue;
    }
    final dst = _mac(b, 0), src = _mac(b, 6);
    var type = _be16(b, 12), offset = 14;
    while ({0x8100, 0x88a8, 0x9100}.contains(type) && b.length >= offset + 4) {
      type = _be16(b, offset + 2);
      offset += 4;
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
      if (b.length < offset + 40 || b[offset] >> 4 != 6) {
        out.writeln('Ip6  | Incomplete or malformed IPv6 header');
        continue;
      }
      final payloadLength = _be16(b, offset + 4);
      final next = b[offset + 6];
      final trafficClass = ((b[offset] & 15) << 4) | (b[offset + 1] >> 4);
      final flow =
          ((b[offset + 1] & 15) << 16) | (b[offset + 2] << 8) | b[offset + 3];
      final source = _ip6(b, offset + 8), target = _ip6(b, offset + 24);
      out.writeln(
        'Ip6  | $source > $target tc $trafficClass fl $flow len $payloadLength ttl ${b[offset + 7]} proto ${_proto(next)}',
      );
      _writeTransport(
        out,
        b,
        offset + 40,
        (offset + 40 + payloadLength).clamp(0, b.length),
        next,
      );
    } else if (type == 0x0800) {
      if (b.length < offset + 20 || b[offset] >> 4 != 4) {
        out.writeln('Ip4  | Incomplete or malformed IPv4 header');
        continue;
      }
      final headerLength = (b[offset] & 15) * 4;
      if (headerLength < 20 || b.length < offset + headerLength) {
        out.writeln('Ip4  | Incomplete or malformed IPv4 header');
        continue;
      }
      final source = b.sublist(offset + 12, offset + 16).join('.');
      final target = b.sublist(offset + 16, offset + 20).join('.');
      final totalLength = _be16(b, offset + 2);
      final protocol = b[offset + 9];
      out.writeln(
        'Ip4  | $source > $target tc ${b[offset + 1]} len $totalLength ttl ${b[offset + 8]} proto ${_proto(protocol)}',
      );
      if ((_be16(b, offset + 6) & 0x1fff) == 0) {
        _writeTransport(
          out,
          b,
          offset + headerLength,
          (offset + totalLength).clamp(0, b.length),
          protocol,
        );
      }
    } else if (type == 0x0806 || type == 0x88cc) {
      final decoded = decodeCapturePacket(record);
      out.writeln('${type == 0x0806 ? 'ARP  ' : 'LLDP '}| ${decoded.summary}');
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
String _mac(List<int> bytes, int offset) => List.generate(
  6,
  (i) => bytes[offset + i].toRadixString(16).padLeft(2, '0').toUpperCase(),
).join(':');
String _ip6(List<int> bytes, int offset) => formatIpv6Bytes(bytes, offset);
String _proto(int number) =>
    const {1: 'Icmp', 6: 'Tcp', 17: 'Udp', 58: 'Icmp6'}[number] ?? '$number';
