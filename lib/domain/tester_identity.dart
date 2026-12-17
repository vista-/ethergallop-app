import 'dart:convert';
import 'dart:io';

import '../data/ble/generated/report.pb.dart' as pb;

final _dnsLabel = RegExp(r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$');

bool validHostLabels(String name) => name.split('.').every(_dnsLabel.hasMatch);

enum DiagnosticTarget {
  ipv4('IPv4 ping', 'set_ping4'),
  ipv6('IPv6 ping', 'set_ping6'),
  host('DNS/TCP :80 test target', 'set_dns80');

  const DiagnosticTarget(this.label, this.command);
  final String label;
  final String command;

  String value(pb.Identity identity) => switch (this) {
    ipv4 => identity.pingIpv4,
    ipv6 => identity.pingIpv6,
    host => identity.dnsTcpHost,
  };

  bool valid(String text) {
    if (text.isEmpty || text.length > 253 || text.contains('%')) return false;
    final ip = InternetAddress.tryParse(text);
    if (this == host) {
      return ip == null && validHostLabels(text);
    }
    if (ip == null || ip.isMulticast || ip.rawAddress.every((b) => b == 0)) {
      return false;
    }
    if (this == ipv4) {
      return ip.type == InternetAddressType.IPv4 &&
          text == ip.address &&
          text != '255.255.255.255';
    }
    final bytes = ip.rawAddress;
    return ip.type == InternetAddressType.IPv6 &&
        text.length <= 45 &&
        !ip.isLinkLocal &&
        !(bytes.take(10).every((b) => b == 0) &&
            bytes[10] == 255 &&
            bytes[11] == 255);
  }
}

bool validTesterName(String name) {
  if (name.isEmpty) return false;
  final encoded = utf8.encode(name);
  if (encoded.length > 31 || utf8.decode(encoded) != name) return false;
  return !RegExp(r'\p{Cc}', unicode: true).hasMatch(name);
}

bool validTesterPin(String pin) => RegExp(r'^[0-9]{6}$').hasMatch(pin);
