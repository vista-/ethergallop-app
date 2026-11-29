import 'dart:io';

/// Renders 16 address bytes in RFC 5952 form.
///
/// Compresses the longest zero run and keeps the first run when lengths tie.
/// IPv4-mapped addresses use dotted decimal for the final four bytes.
String formatIpv6Bytes(List<int> bytes, [int offset = 0]) {
  RangeError.checkValidRange(offset, offset + 16, bytes.length);
  final fields = List<int>.generate(
    8,
    (index) => (bytes[offset + index * 2] << 8) | bytes[offset + index * 2 + 1],
  );

  // The well-known IPv4-mapped prefix uses dotted decimal for its final 32 bits.
  if (fields.take(5).every((field) => field == 0) && fields[5] == 0xffff) {
    return '::ffff:${bytes[offset + 12]}.${bytes[offset + 13]}.${bytes[offset + 14]}.${bytes[offset + 15]}';
  }

  var bestStart = -1;
  var bestLength = 1;
  for (var index = 0; index < fields.length;) {
    if (fields[index] != 0) {
      index++;
      continue;
    }
    final start = index;
    while (index < fields.length && fields[index] == 0) {
      index++;
    }
    final length = index - start;
    if (length > bestLength) {
      bestStart = start;
      bestLength = length;
    }
  }

  if (bestStart == -1) {
    return fields.map((field) => field.toRadixString(16)).join(':');
  }
  final before = fields
      .take(bestStart)
      .map((field) => field.toRadixString(16))
      .join(':');
  final after = fields
      .skip(bestStart + bestLength)
      .map((field) => field.toRadixString(16))
      .join(':');
  return '$before::$after';
}

/// Canonicalizes an IPv6 literal; other text stays unchanged.
String formatIpv6Literal(String value) {
  final zoneStart = value.indexOf('%');
  final address = zoneStart == -1 ? value : value.substring(0, zoneStart);
  final parsed = InternetAddress.tryParse(address);
  if (parsed?.type != InternetAddressType.IPv6) return value;
  final zone = zoneStart == -1 ? '' : value.substring(zoneStart);
  return '${formatIpv6Bytes(parsed!.rawAddress)}$zone';
}
