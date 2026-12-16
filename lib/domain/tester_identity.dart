import 'dart:convert';

bool validTesterName(String name) {
  if (name.isEmpty) return false;
  final encoded = utf8.encode(name);
  if (encoded.length > 31 || utf8.decode(encoded) != name) return false;
  return !RegExp(r'\p{Cc}', unicode: true).hasMatch(name);
}

bool validTesterPin(String pin) => RegExp(r'^[0-9]{6}$').hasMatch(pin);
