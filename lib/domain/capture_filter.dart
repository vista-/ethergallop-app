import 'dart:io';

import 'package:ethergallop/domain/capture.dart';

typedef _Predicate = bool Function(
  CaptureRecord record,
  CaptureDecodedPacket packet,
);

/// Local display filter subset. Filters records already received by phone.
class CaptureFilter {
  /// Creates a filter from its parsed predicate.
  CaptureFilter._(this._test);

  final _Predicate _test;

  /// Returns whether [record] and its decoded [packet] satisfy this filter.
  bool matches(CaptureRecord record, CaptureDecodedPacket packet) =>
      _test(record, packet);

  /// Parses the supported local display filter syntax.
  ///
  /// Empty input matches every record. Invalid syntax and values throw [FormatException].
  static CaptureFilter parse(String input) {
    if (input.length > 512) {
      throw const FormatException('Filter is limited to 512 characters');
    }
    final tokens = <String>[];
    final scanner = RegExp(r'\s*(==|&&|\|\||[!()]|[A-Za-z0-9_.:/-]+)');
    var offset = 0;
    while (offset < input.length) {
      if (input.substring(offset).trim().isEmpty) {
        break;
      }
      final match = scanner.matchAsPrefix(input, offset);
      if (match == null) {
        throw const FormatException('Unsupported filter syntax');
      }
      tokens.add(match.group(1)!);
      offset = match.end;
      if (tokens.length > 128) {
        throw const FormatException('Filter is limited to 128 tokens');
      }
    }
    if (tokens.isEmpty) {
      return CaptureFilter._((record, packet) => true);
    }
    var at = 0;
    var depth = 0;

    late _Predicate Function() parseOr;
    late _Predicate Function() parseAnd;
    late _Predicate Function() parseUnary;

    // Separate levels make && bind more tightly than ||.
    parseOr = () {
      var predicate = parseAnd();
      while (at < tokens.length && tokens[at] == '||') {
        at++;
        final right = parseAnd();
        final left = predicate;
        predicate = (r, p) => left(r, p) || right(r, p);
      }
      return predicate;
    };

    parseAnd = () {
      var predicate = parseUnary();
      while (at < tokens.length && tokens[at] == '&&') {
        at++;
        final right = parseUnary();
        final left = predicate;
        predicate = (r, p) => left(r, p) && right(r, p);
      }
      return predicate;
    };

    parseUnary = () {
      if (at >= tokens.length) {
        throw const FormatException('Expected expression');
      }
      if (tokens[at] == '!') {
        at++;
        final inner = parseUnary();
        return (r, p) => !inner(r, p);
      }
      if (tokens[at] == '(') {
        if (++depth > 16) {
          throw const FormatException('Filter nesting is limited to 16');
        }
        at++;
        final inner = parseOr();
        if (at >= tokens.length || tokens[at++] != ')') {
          throw const FormatException('Missing closing parenthesis');
        }
        depth--;
        return inner;
      }
      final field = tokens[at++].toLowerCase();
      if (const {
        'arp',
        'icmp',
        'icmpv6',
        'tcp',
        'udp',
        'mdns',
        'lldp',
        'cdp',
        'ip',
        'ipv6',
      }.contains(field)) {
        return (r, p) =>
            p.protocol.toLowerCase() == field ||
            (field == 'udp' && p.ipProtocol == 17) ||
            (field == 'mdns' && p.protocol.toLowerCase() == 'mdns') ||
            (field == 'ip' && p.ipVersion == 4) ||
            (field == 'ipv6' && p.ipVersion == 6);
      }
      if (!const {
        'ip.addr',
        'ip.src',
        'ip.dst',
        'ipv6.addr',
        'ipv6.src',
        'ipv6.dst',
        'tcp.port',
        'udp.port',
        'icmpv6.type',
      }.contains(field)) {
        throw FormatException('Unsupported filter field: $field');
      }
      if (at >= tokens.length || tokens[at++] != '==') {
        throw const FormatException('Expected ==');
      }
      if (at >= tokens.length) {
        throw const FormatException('Expected comparison value');
      }
      final expected = tokens[at++];
      if (field == 'icmpv6.type') {
        final type = int.tryParse(expected);
        if (type == null || type < 0 || type > 255) {
          throw const FormatException('ICMPv6 type must be between 0 and 255');
        }
        return (r, p) => p.protocol == 'ICMPv6' && p.icmpType == type;
      }
      if (field.endsWith('.port')) {
        final port = int.tryParse(expected);
        if (port == null || port < 0 || port > 65535) {
          throw const FormatException('Port must be between 0 and 65535');
        }
        return (r, p) =>
            (p.protocol == (field.startsWith('tcp.') ? 'TCP' : 'UDP') ||
                (field.startsWith('udp.') && p.ipProtocol == 17)) &&
            (p.sourcePort == port || p.destinationPort == port);
      }
      final ipv6 = field.startsWith('ipv6.');
      if ('/'.allMatches(expected).length > 1) {
        throw const FormatException('Invalid CIDR address');
      }
      final address = expected.split('/').first;
      final parsed = InternetAddress.tryParse(address);
      if (parsed == null || (parsed.type == InternetAddressType.IPv6) != ipv6) {
        throw FormatException('Invalid address for $field: $expected');
      }
      final prefixText = expected.contains('/')
          ? expected.split('/').last
          : null;
      final prefix = prefixText == null
          ? parsed.rawAddress.length * 8
          : int.tryParse(prefixText);
      if (prefix == null ||
          prefix < 0 ||
          prefix > parsed.rawAddress.length * 8) {
        throw const FormatException('Invalid CIDR prefix');
      }
      // Compare prefix bits directly so CIDR matching does not normalize host addresses.
      bool addressMatches(String? actual) {
        final actualAddress = actual == null
            ? null
            : InternetAddress.tryParse(actual);
        if (actualAddress == null ||
            actualAddress.rawAddress.length != parsed.rawAddress.length) {
          return false;
        }
        for (var bit = 0; bit < prefix; bit++) {
          final mask = 1 << (7 - bit % 8);
          if ((actualAddress.rawAddress[bit ~/ 8] & mask) !=
              (parsed.rawAddress[bit ~/ 8] & mask)) {
            return false;
          }
        }
        return true;
      }

      return (r, p) {
        if (p.ipVersion != (ipv6 ? 6 : 4)) return false;
        final source = field.endsWith('.src') || field.endsWith('.addr');
        final destination = field.endsWith('.dst') || field.endsWith('.addr');
        return (source && addressMatches(p.sourceAddress)) ||
            (destination && addressMatches(p.destinationAddress));
      };
    };

    final predicate = parseOr();
    if (at != tokens.length) {
      throw const FormatException('Unexpected filter token');
    }
    return CaptureFilter._(predicate);
  }
}
