import 'dart:io';

import 'package:ethergallop/domain/ipv6_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('IPv6 bytes follow RFC 5952 zero compression and casing', () {
    const examples = <String, String>{
      '0:0:0:0:0:0:0:0': '::',
      '0:0:0:0:0:0:0:1': '::1',
      '2001:0DB8:0:0:0:0:2:1': '2001:db8::2:1',
      '2001:db8:0:0:1:0:0:1': '2001:db8::1:0:0:1',
      '2001:db8:0:1:1:1:1:1': '2001:db8:0:1:1:1:1:1',
      '2001:db8:1:0:0:0:0:0': '2001:db8:1::',
      '0:0:0:0:0:ffff:c000:201': '::ffff:192.0.2.1',
    };
    for (final example in examples.entries) {
      final bytes = InternetAddress.tryParse(example.key)!.rawAddress;
      expect(formatIpv6Bytes(bytes), example.value, reason: example.key);
      expect(formatIpv6Literal(example.key), example.value);
    }
  });

  test('IPv6 literal formatting leaves other text intact', () {
    expect(formatIpv6Literal('192.0.2.1'), '192.0.2.1');
    expect(formatIpv6Literal('Not run'), 'Not run');
    expect(formatIpv6Literal('fe80:0:0:0:0:0:0:1%en0'), 'fe80::1%en0');
  });
}
