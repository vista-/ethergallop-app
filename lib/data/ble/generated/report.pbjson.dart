// This is a generated file - do not edit.
//
// Generated from report.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use testStateDescriptor instead')
const TestState$json = {
  '1': 'TestState',
  '2': [
    {'1': 'TEST_UNSPECIFIED', '2': 0},
    {'1': 'WAITING', '2': 1},
    {'1': 'RUNNING', '2': 2},
    {'1': 'DONE', '2': 3},
    {'1': 'FAILED', '2': 4},
    {'1': 'SKIPPED', '2': 5},
  ],
};

/// Descriptor for `TestState`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List testStateDescriptor = $convert.base64Decode(
    'CglUZXN0U3RhdGUSFAoQVEVTVF9VTlNQRUNJRklFRBAAEgsKB1dBSVRJTkcQARILCgdSVU5OSU'
    '5HEAISCAoERE9ORRADEgoKBkZBSUxFRBAEEgsKB1NLSVBQRUQQBQ==');

@$core.Deprecated('Use reasonDescriptor instead')
const Reason$json = {
  '1': 'Reason',
  '2': [
    {'1': 'REASON_UNSPECIFIED', '2': 0},
    {'1': 'DNS', '2': 1},
    {'1': 'SETUP', '2': 2},
    {'1': 'TIMEOUT', '2': 3},
    {'1': 'IO', '2': 4},
    {'1': 'NO_GATEWAY', '2': 5},
    {'1': 'CAPTIVE_PORTAL', '2': 6},
  ],
};

/// Descriptor for `Reason`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List reasonDescriptor = $convert.base64Decode(
    'CgZSZWFzb24SFgoSUkVBU09OX1VOU1BFQ0lGSUVEEAASBwoDRE5TEAESCQoFU0VUVVAQAhILCg'
    'dUSU1FT1VUEAMSBgoCSU8QBBIOCgpOT19HQVRFV0FZEAUSEgoOQ0FQVElWRV9QT1JUQUwQBg==');

@$core.Deprecated('Use sectionDescriptor instead')
const Section$json = {
  '1': 'Section',
  '2': [
    {
      '1': 'connection',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.eg.Connection',
      '9': 0,
      '10': 'connection'
    },
    {
      '1': 'identity',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.eg.Identity',
      '9': 0,
      '10': 'identity'
    },
    {
      '1': 'ipv4',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.eg.Family',
      '9': 0,
      '10': 'ipv4'
    },
    {
      '1': 'ipv6',
      '3': 4,
      '4': 1,
      '5': 11,
      '6': '.eg.Family',
      '9': 0,
      '10': 'ipv6'
    },
    {
      '1': 'options',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.eg.Options',
      '9': 0,
      '10': 'options'
    },
    {
      '1': 'lldp',
      '3': 6,
      '4': 1,
      '5': 11,
      '6': '.eg.Neighbor',
      '9': 0,
      '10': 'lldp'
    },
    {
      '1': 'route',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.eg.Route',
      '9': 0,
      '10': 'route'
    },
    {'1': 'ptp', '3': 8, '4': 1, '5': 11, '6': '.eg.Ptp', '9': 0, '10': 'ptp'},
    {'1': 'clear', '3': 9, '4': 1, '5': 8, '9': 0, '10': 'clear'},
  ],
  '8': [
    {'1': 'payload'},
  ],
};

/// Descriptor for `Section`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List sectionDescriptor = $convert.base64Decode(
    'CgdTZWN0aW9uEjAKCmNvbm5lY3Rpb24YASABKAsyDi5lZy5Db25uZWN0aW9uSABSCmNvbm5lY3'
    'Rpb24SKgoIaWRlbnRpdHkYAiABKAsyDC5lZy5JZGVudGl0eUgAUghpZGVudGl0eRIgCgRpcHY0'
    'GAMgASgLMgouZWcuRmFtaWx5SABSBGlwdjQSIAoEaXB2NhgEIAEoCzIKLmVnLkZhbWlseUgAUg'
    'RpcHY2EicKB29wdGlvbnMYBSABKAsyCy5lZy5PcHRpb25zSABSB29wdGlvbnMSIgoEbGxkcBgG'
    'IAEoCzIMLmVnLk5laWdoYm9ySABSBGxsZHASIQoFcm91dGUYByABKAsyCS5lZy5Sb3V0ZUgAUg'
    'Vyb3V0ZRIbCgNwdHAYCCABKAsyBy5lZy5QdHBIAFIDcHRwEhYKBWNsZWFyGAkgASgISABSBWNs'
    'ZWFyQgkKB3BheWxvYWQ=');

@$core.Deprecated('Use identityDescriptor instead')
const Identity$json = {
  '1': 'Identity',
  '2': [
    {'1': 'device_name', '3': 1, '4': 1, '5': 9, '10': 'deviceName'},
    {'1': 'board_version', '3': 2, '4': 1, '5': 9, '10': 'boardVersion'},
    {'1': 'firmware_version', '3': 3, '4': 1, '5': 9, '10': 'firmwareVersion'},
    {'1': 'ping_ipv4', '3': 4, '4': 1, '5': 9, '10': 'pingIpv4'},
    {'1': 'ping_ipv6', '3': 5, '4': 1, '5': 9, '10': 'pingIpv6'},
    {'1': 'dns_tcp_host', '3': 6, '4': 1, '5': 9, '10': 'dnsTcpHost'},
    {'1': 'ethernet_mac', '3': 7, '4': 1, '5': 12, '10': 'ethernetMac'},
  ],
};

/// Descriptor for `Identity`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List identityDescriptor = $convert.base64Decode(
    'CghJZGVudGl0eRIfCgtkZXZpY2VfbmFtZRgBIAEoCVIKZGV2aWNlTmFtZRIjCg1ib2FyZF92ZX'
    'JzaW9uGAIgASgJUgxib2FyZFZlcnNpb24SKQoQZmlybXdhcmVfdmVyc2lvbhgDIAEoCVIPZmly'
    'bXdhcmVWZXJzaW9uEhsKCXBpbmdfaXB2NBgEIAEoCVIIcGluZ0lwdjQSGwoJcGluZ19pcHY2GA'
    'UgASgJUghwaW5nSXB2NhIgCgxkbnNfdGNwX2hvc3QYBiABKAlSCmRuc1RjcEhvc3QSIQoMZXRo'
    'ZXJuZXRfbWFjGAcgASgMUgtldGhlcm5ldE1hYw==');

@$core.Deprecated('Use connectionDescriptor instead')
const Connection$json = {
  '1': 'Connection',
  '2': [
    {'1': 'enabled', '3': 1, '4': 1, '5': 8, '10': 'enabled'},
    {'1': 'link_up', '3': 2, '4': 1, '5': 8, '10': 'linkUp'},
    {'1': 'link_id', '3': 3, '4': 1, '5': 13, '10': 'linkId'},
    {'1': 'ipv4', '3': 4, '4': 1, '5': 11, '6': '.eg.Ipv4', '10': 'ipv4'},
    {'1': 'ipv6', '3': 5, '4': 1, '5': 11, '6': '.eg.Ipv6', '10': 'ipv6'},
  ],
};

/// Descriptor for `Connection`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List connectionDescriptor = $convert.base64Decode(
    'CgpDb25uZWN0aW9uEhgKB2VuYWJsZWQYASABKAhSB2VuYWJsZWQSFwoHbGlua191cBgCIAEoCF'
    'IGbGlua1VwEhcKB2xpbmtfaWQYAyABKA1SBmxpbmtJZBIcCgRpcHY0GAQgASgLMgguZWcuSXB2'
    'NFIEaXB2NBIcCgRpcHY2GAUgASgLMgguZWcuSXB2NlIEaXB2Ng==');

@$core.Deprecated('Use ipv4Descriptor instead')
const Ipv4$json = {
  '1': 'Ipv4',
  '2': [
    {'1': 'address_id', '3': 1, '4': 1, '5': 13, '10': 'addressId'},
    {'1': 'dhcp', '3': 2, '4': 1, '5': 11, '6': '.eg.Lease', '10': 'dhcp'},
  ],
};

/// Descriptor for `Ipv4`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ipv4Descriptor = $convert.base64Decode(
    'CgRJcHY0Eh0KCmFkZHJlc3NfaWQYASABKA1SCWFkZHJlc3NJZBIdCgRkaGNwGAIgASgLMgkuZW'
    'cuTGVhc2VSBGRoY3A=');

@$core.Deprecated('Use leaseDescriptor instead')
const Lease$json = {
  '1': 'Lease',
  '2': [
    {'1': 'ip', '3': 1, '4': 1, '5': 9, '10': 'ip'},
    {'1': 'gateway', '3': 2, '4': 1, '5': 9, '10': 'gateway'},
    {'1': 'netmask', '3': 3, '4': 1, '5': 9, '10': 'netmask'},
    {'1': 'dns_main', '3': 4, '4': 1, '5': 9, '10': 'dnsMain'},
    {'1': 'dns_backup', '3': 5, '4': 1, '5': 9, '10': 'dnsBackup'},
    {'1': 'lease_time_s', '3': 6, '4': 1, '5': 13, '10': 'leaseTimeS'},
    {'1': 'renew_time_s', '3': 7, '4': 1, '5': 13, '10': 'renewTimeS'},
    {'1': 'rebind_time_s', '3': 8, '4': 1, '5': 13, '10': 'rebindTimeS'},
    {
      '1': 'capport_option_present',
      '3': 9,
      '4': 1,
      '5': 8,
      '10': 'capportOptionPresent'
    },
    {
      '1': 'capport_option_captive',
      '3': 10,
      '4': 1,
      '5': 8,
      '10': 'capportOptionCaptive'
    },
  ],
};

/// Descriptor for `Lease`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List leaseDescriptor = $convert.base64Decode(
    'CgVMZWFzZRIOCgJpcBgBIAEoCVICaXASGAoHZ2F0ZXdheRgCIAEoCVIHZ2F0ZXdheRIYCgduZX'
    'RtYXNrGAMgASgJUgduZXRtYXNrEhkKCGRuc19tYWluGAQgASgJUgdkbnNNYWluEh0KCmRuc19i'
    'YWNrdXAYBSABKAlSCWRuc0JhY2t1cBIgCgxsZWFzZV90aW1lX3MYBiABKA1SCmxlYXNlVGltZV'
    'MSIAoMcmVuZXdfdGltZV9zGAcgASgNUgpyZW5ld1RpbWVTEiIKDXJlYmluZF90aW1lX3MYCCAB'
    'KA1SC3JlYmluZFRpbWVTEjQKFmNhcHBvcnRfb3B0aW9uX3ByZXNlbnQYCSABKAhSFGNhcHBvcn'
    'RPcHRpb25QcmVzZW50EjQKFmNhcHBvcnRfb3B0aW9uX2NhcHRpdmUYCiABKAhSFGNhcHBvcnRP'
    'cHRpb25DYXB0aXZl');

@$core.Deprecated('Use ipv6Descriptor instead')
const Ipv6$json = {
  '1': 'Ipv6',
  '2': [
    {'1': 'address_id', '3': 1, '4': 1, '5': 13, '10': 'addressId'},
    {'1': 'address', '3': 2, '4': 1, '5': 9, '10': 'address'},
    {
      '1': 'prefix_length',
      '3': 3,
      '4': 1,
      '5': 13,
      '9': 0,
      '10': 'prefixLength',
      '17': true
    },
    {
      '1': 'link_local_address',
      '3': 4,
      '4': 1,
      '5': 9,
      '10': 'linkLocalAddress'
    },
    {
      '1': 'link_local_prefix_length',
      '3': 5,
      '4': 1,
      '5': 13,
      '9': 1,
      '10': 'linkLocalPrefixLength',
      '17': true
    },
    {'1': 'ra_seen', '3': 6, '4': 1, '5': 8, '10': 'raSeen'},
    {'1': 'router', '3': 7, '4': 1, '5': 9, '10': 'router'},
    {
      '1': 'router_lifetime_s',
      '3': 8,
      '4': 1,
      '5': 13,
      '10': 'routerLifetimeS'
    },
    {'1': 'ra_managed', '3': 9, '4': 1, '5': 8, '10': 'raManaged'},
    {'1': 'ra_other', '3': 10, '4': 1, '5': 8, '10': 'raOther'},
    {'1': 'dhcp6_enabled', '3': 11, '4': 1, '5': 8, '10': 'dhcp6Enabled'},
    {'1': 'dns_main', '3': 12, '4': 1, '5': 9, '10': 'dnsMain'},
    {'1': 'dns_backup', '3': 13, '4': 1, '5': 9, '10': 'dnsBackup'},
  ],
  '8': [
    {'1': '_prefix_length'},
    {'1': '_link_local_prefix_length'},
  ],
};

/// Descriptor for `Ipv6`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ipv6Descriptor = $convert.base64Decode(
    'CgRJcHY2Eh0KCmFkZHJlc3NfaWQYASABKA1SCWFkZHJlc3NJZBIYCgdhZGRyZXNzGAIgASgJUg'
    'dhZGRyZXNzEigKDXByZWZpeF9sZW5ndGgYAyABKA1IAFIMcHJlZml4TGVuZ3RoiAEBEiwKEmxp'
    'bmtfbG9jYWxfYWRkcmVzcxgEIAEoCVIQbGlua0xvY2FsQWRkcmVzcxI8ChhsaW5rX2xvY2FsX3'
    'ByZWZpeF9sZW5ndGgYBSABKA1IAVIVbGlua0xvY2FsUHJlZml4TGVuZ3RoiAEBEhcKB3JhX3Nl'
    'ZW4YBiABKAhSBnJhU2VlbhIWCgZyb3V0ZXIYByABKAlSBnJvdXRlchIqChFyb3V0ZXJfbGlmZX'
    'RpbWVfcxgIIAEoDVIPcm91dGVyTGlmZXRpbWVTEh0KCnJhX21hbmFnZWQYCSABKAhSCXJhTWFu'
    'YWdlZBIZCghyYV9vdGhlchgKIAEoCFIHcmFPdGhlchIjCg1kaGNwNl9lbmFibGVkGAsgASgIUg'
    'xkaGNwNkVuYWJsZWQSGQoIZG5zX21haW4YDCABKAlSB2Ruc01haW4SHQoKZG5zX2JhY2t1cBgN'
    'IAEoCVIJZG5zQmFja3VwQhAKDl9wcmVmaXhfbGVuZ3RoQhsKGV9saW5rX2xvY2FsX3ByZWZpeF'
    '9sZW5ndGg=');

@$core.Deprecated('Use optionsDescriptor instead')
const Options$json = {
  '1': 'Options',
  '2': [
    {'1': 'address_id', '3': 1, '4': 1, '5': 13, '10': 'addressId'},
    {
      '1': 'raw_options',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.eg.DhcpOption',
      '10': 'rawOptions'
    },
  ],
};

/// Descriptor for `Options`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List optionsDescriptor = $convert.base64Decode(
    'CgdPcHRpb25zEh0KCmFkZHJlc3NfaWQYASABKA1SCWFkZHJlc3NJZBIvCgtyYXdfb3B0aW9ucx'
    'gCIAMoCzIOLmVnLkRoY3BPcHRpb25SCnJhd09wdGlvbnM=');

@$core.Deprecated('Use dhcpOptionDescriptor instead')
const DhcpOption$json = {
  '1': 'DhcpOption',
  '2': [
    {'1': 'code', '3': 1, '4': 1, '5': 13, '10': 'code'},
    {'1': 'original_length', '3': 2, '4': 1, '5': 13, '10': 'originalLength'},
    {'1': 'value', '3': 3, '4': 1, '5': 12, '10': 'value'},
  ],
};

/// Descriptor for `DhcpOption`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dhcpOptionDescriptor = $convert.base64Decode(
    'CgpEaGNwT3B0aW9uEhIKBGNvZGUYASABKA1SBGNvZGUSJwoPb3JpZ2luYWxfbGVuZ3RoGAIgAS'
    'gNUg5vcmlnaW5hbExlbmd0aBIUCgV2YWx1ZRgDIAEoDFIFdmFsdWU=');

@$core.Deprecated('Use neighborDescriptor instead')
const Neighbor$json = {
  '1': 'Neighbor',
  '2': [
    {'1': 'link_id', '3': 1, '4': 1, '5': 13, '10': 'linkId'},
    {'1': 'ttl_s', '3': 2, '4': 1, '5': 13, '10': 'ttlS'},
    {'1': 'system_name', '3': 3, '4': 1, '5': 12, '10': 'systemName'},
    {
      '1': 'system_description',
      '3': 4,
      '4': 1,
      '5': 12,
      '10': 'systemDescription'
    },
    {'1': 'port_description', '3': 5, '4': 1, '5': 12, '10': 'portDescription'},
    {'1': 'pvid', '3': 6, '4': 1, '5': 13, '9': 0, '10': 'pvid', '17': true},
    {'1': 'vlan_name', '3': 7, '4': 1, '5': 12, '10': 'vlanName'},
  ],
  '8': [
    {'1': '_pvid'},
  ],
};

/// Descriptor for `Neighbor`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List neighborDescriptor = $convert.base64Decode(
    'CghOZWlnaGJvchIXCgdsaW5rX2lkGAEgASgNUgZsaW5rSWQSEwoFdHRsX3MYAiABKA1SBHR0bF'
    'MSHwoLc3lzdGVtX25hbWUYAyABKAxSCnN5c3RlbU5hbWUSLQoSc3lzdGVtX2Rlc2NyaXB0aW9u'
    'GAQgASgMUhFzeXN0ZW1EZXNjcmlwdGlvbhIpChBwb3J0X2Rlc2NyaXB0aW9uGAUgASgMUg9wb3'
    'J0RGVzY3JpcHRpb24SFwoEcHZpZBgGIAEoDUgAUgRwdmlkiAEBEhsKCXZsYW5fbmFtZRgHIAEo'
    'DFIIdmxhbk5hbWVCBwoFX3B2aWQ=');

@$core.Deprecated('Use familyDescriptor instead')
const Family$json = {
  '1': 'Family',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.eg.Family.State',
      '10': 'state'
    },
    {'1': 'address_id', '3': 2, '4': 1, '5': 13, '10': 'addressId'},
    {'1': 'run_id', '3': 3, '4': 1, '5': 13, '10': 'runId'},
    {
      '1': 'started_ms',
      '3': 4,
      '4': 1,
      '5': 4,
      '9': 0,
      '10': 'startedMs',
      '17': true
    },
    {
      '1': 'ping_gateway',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.eg.Probes',
      '10': 'pingGateway'
    },
    {
      '1': 'ping1111',
      '3': 6,
      '4': 1,
      '5': 11,
      '6': '.eg.Probes',
      '10': 'ping1111'
    },
    {
      '1': 'ping_google',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.eg.Probes',
      '10': 'pingGoogle'
    },
    {
      '1': 'tcp_google80',
      '3': 8,
      '4': 1,
      '5': 11,
      '6': '.eg.Tcp',
      '10': 'tcpGoogle80'
    },
    {
      '1': 'external_ip',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.eg.ExternalIp',
      '10': 'externalIp'
    },
    {'1': 'pmtud', '3': 10, '4': 1, '5': 11, '6': '.eg.PathMtu', '10': 'pmtud'},
    {
      '1': 'captive_portal',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.eg.Portal',
      '10': 'captivePortal'
    },
    {'1': 'stun', '3': 12, '4': 1, '5': 11, '6': '.eg.Probes', '10': 'stun'},
    {'1': 'ping_target', '3': 13, '4': 1, '5': 9, '10': 'pingTarget'},
    {'1': 'dns_tcp_host', '3': 14, '4': 1, '5': 9, '10': 'dnsTcpHost'},
  ],
  '4': [Family_State$json],
  '8': [
    {'1': '_started_ms'},
  ],
};

@$core.Deprecated('Use familyDescriptor instead')
const Family_State$json = {
  '1': 'State',
  '2': [
    {'1': 'UNSPECIFIED', '2': 0},
    {'1': 'PENDING', '2': 1},
    {'1': 'COMPLETE', '2': 2},
    {'1': 'NOT_APPLICABLE', '2': 3},
  ],
};

/// Descriptor for `Family`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List familyDescriptor = $convert.base64Decode(
    'CgZGYW1pbHkSJgoFc3RhdGUYASABKA4yEC5lZy5GYW1pbHkuU3RhdGVSBXN0YXRlEh0KCmFkZH'
    'Jlc3NfaWQYAiABKA1SCWFkZHJlc3NJZBIVCgZydW5faWQYAyABKA1SBXJ1bklkEiIKCnN0YXJ0'
    'ZWRfbXMYBCABKARIAFIJc3RhcnRlZE1ziAEBEi0KDHBpbmdfZ2F0ZXdheRgFIAEoCzIKLmVnLl'
    'Byb2Jlc1ILcGluZ0dhdGV3YXkSJgoIcGluZzExMTEYBiABKAsyCi5lZy5Qcm9iZXNSCHBpbmcx'
    'MTExEisKC3BpbmdfZ29vZ2xlGAcgASgLMgouZWcuUHJvYmVzUgpwaW5nR29vZ2xlEioKDHRjcF'
    '9nb29nbGU4MBgIIAEoCzIHLmVnLlRjcFILdGNwR29vZ2xlODASLwoLZXh0ZXJuYWxfaXAYCSAB'
    'KAsyDi5lZy5FeHRlcm5hbElwUgpleHRlcm5hbElwEiEKBXBtdHVkGAogASgLMgsuZWcuUGF0aE'
    '10dVIFcG10dWQSMQoOY2FwdGl2ZV9wb3J0YWwYCyABKAsyCi5lZy5Qb3J0YWxSDWNhcHRpdmVQ'
    'b3J0YWwSHgoEc3R1bhgMIAEoCzIKLmVnLlByb2Jlc1IEc3R1bhIfCgtwaW5nX3RhcmdldBgNIA'
    'EoCVIKcGluZ1RhcmdldBIgCgxkbnNfdGNwX2hvc3QYDiABKAlSCmRuc1RjcEhvc3QiRwoFU3Rh'
    'dGUSDwoLVU5TUEVDSUZJRUQQABILCgdQRU5ESU5HEAESDAoIQ09NUExFVEUQAhISCg5OT1RfQV'
    'BQTElDQUJMRRADQg0KC19zdGFydGVkX21z');

@$core.Deprecated('Use probesDescriptor instead')
const Probes$json = {
  '1': 'Probes',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.eg.TestState',
      '10': 'state'
    },
    {'1': 'reason', '3': 2, '4': 1, '5': 14, '6': '.eg.Reason', '10': 'reason'},
    {'1': 'sent', '3': 3, '4': 1, '5': 13, '10': 'sent'},
    {'1': 'received', '3': 4, '4': 1, '5': 13, '10': 'received'},
    {'1': 'loss_pct', '3': 5, '4': 1, '5': 2, '10': 'lossPct'},
    {'1': 'rtt_min_ms', '3': 6, '4': 1, '5': 2, '10': 'rttMinMs'},
    {'1': 'rtt_avg_ms', '3': 7, '4': 1, '5': 2, '10': 'rttAvgMs'},
    {'1': 'rtt_max_ms', '3': 8, '4': 1, '5': 2, '10': 'rttMaxMs'},
    {'1': 'jitter_ms', '3': 9, '4': 1, '5': 2, '10': 'jitterMs'},
    {'1': 'out_of_order', '3': 10, '4': 1, '5': 13, '10': 'outOfOrder'},
    {'1': 'out_of_order_pct', '3': 11, '4': 1, '5': 2, '10': 'outOfOrderPct'},
  ],
};

/// Descriptor for `Probes`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List probesDescriptor = $convert.base64Decode(
    'CgZQcm9iZXMSIwoFc3RhdGUYASABKA4yDS5lZy5UZXN0U3RhdGVSBXN0YXRlEiIKBnJlYXNvbh'
    'gCIAEoDjIKLmVnLlJlYXNvblIGcmVhc29uEhIKBHNlbnQYAyABKA1SBHNlbnQSGgoIcmVjZWl2'
    'ZWQYBCABKA1SCHJlY2VpdmVkEhkKCGxvc3NfcGN0GAUgASgCUgdsb3NzUGN0EhwKCnJ0dF9taW'
    '5fbXMYBiABKAJSCHJ0dE1pbk1zEhwKCnJ0dF9hdmdfbXMYByABKAJSCHJ0dEF2Z01zEhwKCnJ0'
    'dF9tYXhfbXMYCCABKAJSCHJ0dE1heE1zEhsKCWppdHRlcl9tcxgJIAEoAlIIaml0dGVyTXMSIA'
    'oMb3V0X29mX29yZGVyGAogASgNUgpvdXRPZk9yZGVyEicKEG91dF9vZl9vcmRlcl9wY3QYCyAB'
    'KAJSDW91dE9mT3JkZXJQY3Q=');

@$core.Deprecated('Use tcpDescriptor instead')
const Tcp$json = {
  '1': 'Tcp',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.eg.TestState',
      '10': 'state'
    },
    {'1': 'reason', '3': 2, '4': 1, '5': 14, '6': '.eg.Reason', '10': 'reason'},
    {'1': 'ok', '3': 3, '4': 1, '5': 8, '10': 'ok'},
    {'1': 'port', '3': 4, '4': 1, '5': 13, '10': 'port'},
    {'1': 'connect_ms', '3': 5, '4': 1, '5': 2, '10': 'connectMs'},
  ],
};

/// Descriptor for `Tcp`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tcpDescriptor = $convert.base64Decode(
    'CgNUY3ASIwoFc3RhdGUYASABKA4yDS5lZy5UZXN0U3RhdGVSBXN0YXRlEiIKBnJlYXNvbhgCIA'
    'EoDjIKLmVnLlJlYXNvblIGcmVhc29uEg4KAm9rGAMgASgIUgJvaxISCgRwb3J0GAQgASgNUgRw'
    'b3J0Eh0KCmNvbm5lY3RfbXMYBSABKAJSCWNvbm5lY3RNcw==');

@$core.Deprecated('Use externalIpDescriptor instead')
const ExternalIp$json = {
  '1': 'ExternalIp',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.eg.TestState',
      '10': 'state'
    },
    {'1': 'reason', '3': 2, '4': 1, '5': 14, '6': '.eg.Reason', '10': 'reason'},
    {'1': 'address', '3': 3, '4': 1, '5': 12, '10': 'address'},
  ],
};

/// Descriptor for `ExternalIp`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List externalIpDescriptor = $convert.base64Decode(
    'CgpFeHRlcm5hbElwEiMKBXN0YXRlGAEgASgOMg0uZWcuVGVzdFN0YXRlUgVzdGF0ZRIiCgZyZW'
    'Fzb24YAiABKA4yCi5lZy5SZWFzb25SBnJlYXNvbhIYCgdhZGRyZXNzGAMgASgMUgdhZGRyZXNz');

@$core.Deprecated('Use pathMtuDescriptor instead')
const PathMtu$json = {
  '1': 'PathMtu',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.eg.TestState',
      '10': 'state'
    },
    {'1': 'reason', '3': 2, '4': 1, '5': 14, '6': '.eg.Reason', '10': 'reason'},
    {'1': 'pmtu', '3': 3, '4': 1, '5': 13, '10': 'pmtu'},
    {'1': 'error', '3': 4, '4': 1, '5': 17, '10': 'error'},
  ],
};

/// Descriptor for `PathMtu`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pathMtuDescriptor = $convert.base64Decode(
    'CgdQYXRoTXR1EiMKBXN0YXRlGAEgASgOMg0uZWcuVGVzdFN0YXRlUgVzdGF0ZRIiCgZyZWFzb2'
    '4YAiABKA4yCi5lZy5SZWFzb25SBnJlYXNvbhISCgRwbXR1GAMgASgNUgRwbXR1EhQKBWVycm9y'
    'GAQgASgRUgVlcnJvcg==');

@$core.Deprecated('Use portalDescriptor instead')
const Portal$json = {
  '1': 'Portal',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.eg.TestState',
      '10': 'state'
    },
    {'1': 'reason', '3': 2, '4': 1, '5': 14, '6': '.eg.Reason', '10': 'reason'},
    {
      '1': 'verdict',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.eg.Portal.Verdict',
      '9': 0,
      '10': 'verdict',
      '17': true
    },
  ],
  '4': [Portal_Verdict$json],
  '8': [
    {'1': '_verdict'},
  ],
};

@$core.Deprecated('Use portalDescriptor instead')
const Portal_Verdict$json = {
  '1': 'Verdict',
  '2': [
    {'1': 'UNKNOWN', '2': 0},
    {'1': 'DETECTED', '2': 1},
    {'1': 'NOT_DETECTED', '2': 2},
  ],
};

/// Descriptor for `Portal`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List portalDescriptor = $convert.base64Decode(
    'CgZQb3J0YWwSIwoFc3RhdGUYASABKA4yDS5lZy5UZXN0U3RhdGVSBXN0YXRlEiIKBnJlYXNvbh'
    'gCIAEoDjIKLmVnLlJlYXNvblIGcmVhc29uEjEKB3ZlcmRpY3QYAyABKA4yEi5lZy5Qb3J0YWwu'
    'VmVyZGljdEgAUgd2ZXJkaWN0iAEBIjYKB1ZlcmRpY3QSCwoHVU5LTk9XThAAEgwKCERFVEVDVE'
    'VEEAESEAoMTk9UX0RFVEVDVEVEEAJCCgoIX3ZlcmRpY3Q=');

@$core.Deprecated('Use routeDescriptor instead')
const Route$json = {
  '1': 'Route',
  '2': [
    {'1': 'link_id', '3': 1, '4': 1, '5': 13, '10': 'linkId'},
    {'1': 'run_id', '3': 2, '4': 1, '5': 13, '10': 'runId'},
    {'1': 'mode', '3': 3, '4': 1, '5': 14, '6': '.eg.Route.Mode', '10': 'mode'},
    {'1': 'target', '3': 4, '4': 1, '5': 12, '10': 'target'},
    {
      '1': 'family',
      '3': 5,
      '4': 1,
      '5': 14,
      '6': '.eg.Route.AddressFamily',
      '10': 'family'
    },
    {'1': 'active', '3': 6, '4': 1, '5': 8, '10': 'active'},
    {'1': 'round', '3': 7, '4': 1, '5': 13, '10': 'round'},
    {'1': 'error_code', '3': 8, '4': 1, '5': 17, '10': 'errorCode'},
    {'1': 'hops', '3': 9, '4': 3, '5': 11, '6': '.eg.Hop', '10': 'hops'},
  ],
  '4': [Route_Mode$json, Route_AddressFamily$json],
};

@$core.Deprecated('Use routeDescriptor instead')
const Route_Mode$json = {
  '1': 'Mode',
  '2': [
    {'1': 'UNSPECIFIED', '2': 0},
    {'1': 'PING', '2': 1},
    {'1': 'TRACEROUTE', '2': 2},
    {'1': 'MTR', '2': 3},
  ],
};

@$core.Deprecated('Use routeDescriptor instead')
const Route_AddressFamily$json = {
  '1': 'AddressFamily',
  '2': [
    {'1': 'UNKNOWN', '2': 0},
    {'1': 'IPV4', '2': 1},
    {'1': 'IPV6', '2': 2},
  ],
};

/// Descriptor for `Route`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List routeDescriptor = $convert.base64Decode(
    'CgVSb3V0ZRIXCgdsaW5rX2lkGAEgASgNUgZsaW5rSWQSFQoGcnVuX2lkGAIgASgNUgVydW5JZB'
    'IiCgRtb2RlGAMgASgOMg4uZWcuUm91dGUuTW9kZVIEbW9kZRIWCgZ0YXJnZXQYBCABKAxSBnRh'
    'cmdldBIvCgZmYW1pbHkYBSABKA4yFy5lZy5Sb3V0ZS5BZGRyZXNzRmFtaWx5UgZmYW1pbHkSFg'
    'oGYWN0aXZlGAYgASgIUgZhY3RpdmUSFAoFcm91bmQYByABKA1SBXJvdW5kEh0KCmVycm9yX2Nv'
    'ZGUYCCABKBFSCWVycm9yQ29kZRIbCgRob3BzGAkgAygLMgcuZWcuSG9wUgRob3BzIjoKBE1vZG'
    'USDwoLVU5TUEVDSUZJRUQQABIICgRQSU5HEAESDgoKVFJBQ0VST1VURRACEgcKA01UUhADIjAK'
    'DUFkZHJlc3NGYW1pbHkSCwoHVU5LTk9XThAAEggKBElQVjQQARIICgRJUFY2EAI=');

@$core.Deprecated('Use hopDescriptor instead')
const Hop$json = {
  '1': 'Hop',
  '2': [
    {'1': 'ttl', '3': 1, '4': 1, '5': 13, '10': 'ttl'},
    {
      '1': 'status',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.eg.Hop.Status',
      '10': 'status'
    },
    {'1': 'responder', '3': 3, '4': 1, '5': 9, '10': 'responder'},
    {'1': 'rtt_ms', '3': 4, '4': 1, '5': 2, '10': 'rttMs'},
    {'1': 'error_code', '3': 5, '4': 1, '5': 17, '10': 'errorCode'},
  ],
  '4': [Hop_Status$json],
};

@$core.Deprecated('Use hopDescriptor instead')
const Hop_Status$json = {
  '1': 'Status',
  '2': [
    {'1': 'UNSPECIFIED', '2': 0},
    {'1': 'ECHO_REPLY', '2': 1},
    {'1': 'TTL_EXCEEDED', '2': 2},
    {'1': 'DESTINATION_UNREACHABLE', '2': 3},
    {'1': 'ICMP_ERROR', '2': 4},
    {'1': 'TIMEOUT', '2': 5},
    {'1': 'SEND_ERROR', '2': 6},
    {'1': 'RESOLVE_ERROR', '2': 7},
  ],
};

/// Descriptor for `Hop`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List hopDescriptor = $convert.base64Decode(
    'CgNIb3ASEAoDdHRsGAEgASgNUgN0dGwSJgoGc3RhdHVzGAIgASgOMg4uZWcuSG9wLlN0YXR1c1'
    'IGc3RhdHVzEhwKCXJlc3BvbmRlchgDIAEoCVIJcmVzcG9uZGVyEhUKBnJ0dF9tcxgEIAEoAlIF'
    'cnR0TXMSHQoKZXJyb3JfY29kZRgFIAEoEVIJZXJyb3JDb2RlIpgBCgZTdGF0dXMSDwoLVU5TUE'
    'VDSUZJRUQQABIOCgpFQ0hPX1JFUExZEAESEAoMVFRMX0VYQ0VFREVEEAISGwoXREVTVElOQVRJ'
    'T05fVU5SRUFDSEFCTEUQAxIOCgpJQ01QX0VSUk9SEAQSCwoHVElNRU9VVBAFEg4KClNFTkRfRV'
    'JST1IQBhIRCg1SRVNPTFZFX0VSUk9SEAc=');

@$core.Deprecated('Use ptpDescriptor instead')
const Ptp$json = {
  '1': 'Ptp',
  '2': [
    {'1': 'address_id', '3': 1, '4': 1, '5': 13, '10': 'addressId'},
    {
      '1': 'state',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.eg.Ptp.State',
      '10': 'state'
    },
    {'1': 'status_code', '3': 3, '4': 1, '5': 17, '10': 'statusCode'},
    {'1': 'detected', '3': 4, '4': 1, '5': 8, '10': 'detected'},
    {'1': 'sample_valid', '3': 5, '4': 1, '5': 8, '10': 'sampleValid'},
    {'1': 'local_id', '3': 6, '4': 1, '5': 12, '10': 'localId'},
    {
      '1': 'master_id',
      '3': 7,
      '4': 1,
      '5': 12,
      '9': 0,
      '10': 'masterId',
      '17': true
    },
    {'1': 'gm_id', '3': 8, '4': 1, '5': 12, '9': 1, '10': 'gmId', '17': true},
    {'1': 'observed_best', '3': 9, '4': 1, '5': 8, '10': 'observedBest'},
    {
      '1': 'master_port_number',
      '3': 10,
      '4': 1,
      '5': 13,
      '10': 'masterPortNumber'
    },
    {'1': 'domain', '3': 11, '4': 1, '5': 13, '10': 'domain'},
    {
      '1': 'transport_specific',
      '3': 12,
      '4': 1,
      '5': 13,
      '10': 'transportSpecific'
    },
    {'1': 'last_rx_age_ms', '3': 13, '4': 1, '5': 13, '10': 'lastRxAgeMs'},
    {
      '1': 'offset_ns',
      '3': 14,
      '4': 1,
      '5': 18,
      '9': 2,
      '10': 'offsetNs',
      '17': true
    },
    {
      '1': 'path_delay_ns',
      '3': 15,
      '4': 1,
      '5': 18,
      '9': 3,
      '10': 'pathDelayNs',
      '17': true
    },
    {
      '1': 'rate_ppb',
      '3': 16,
      '4': 1,
      '5': 17,
      '9': 4,
      '10': 'ratePpb',
      '17': true
    },
    {
      '1': 'local_ptp_time_ns',
      '3': 17,
      '4': 1,
      '5': 3,
      '9': 5,
      '10': 'localPtpTimeNs',
      '17': true
    },
    {'1': 'sync_count', '3': 18, '4': 1, '5': 13, '10': 'syncCount'},
    {'1': 'follow_up_count', '3': 19, '4': 1, '5': 13, '10': 'followUpCount'},
    {'1': 'delay_req_count', '3': 20, '4': 1, '5': 13, '10': 'delayReqCount'},
    {'1': 'delay_resp_count', '3': 21, '4': 1, '5': 13, '10': 'delayRespCount'},
    {'1': 'announce_count', '3': 22, '4': 1, '5': 13, '10': 'announceCount'},
    {'1': 'timestamp_mode', '3': 23, '4': 1, '5': 9, '10': 'timestampMode'},
    {
      '1': 'announce',
      '3': 24,
      '4': 1,
      '5': 11,
      '6': '.eg.Announce',
      '10': 'announce'
    },
    {'1': 'link_id', '3': 25, '4': 1, '5': 13, '10': 'linkId'},
  ],
  '4': [Ptp_State$json],
  '8': [
    {'1': '_master_id'},
    {'1': '_gm_id'},
    {'1': '_offset_ns'},
    {'1': '_path_delay_ns'},
    {'1': '_rate_ppb'},
    {'1': '_local_ptp_time_ns'},
  ],
};

@$core.Deprecated('Use ptpDescriptor instead')
const Ptp_State$json = {
  '1': 'State',
  '2': [
    {'1': 'UNSPECIFIED', '2': 0},
    {'1': 'LISTENING', '2': 1},
    {'1': 'MASTER_OBSERVED', '2': 2},
    {'1': 'SYNC_SEEN', '2': 3},
    {'1': 'ESTIMATING', '2': 4},
    {'1': 'STALE', '2': 5},
    {'1': 'ERROR', '2': 6},
  ],
};

/// Descriptor for `Ptp`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ptpDescriptor = $convert.base64Decode(
    'CgNQdHASHQoKYWRkcmVzc19pZBgBIAEoDVIJYWRkcmVzc0lkEiMKBXN0YXRlGAIgASgOMg0uZW'
    'cuUHRwLlN0YXRlUgVzdGF0ZRIfCgtzdGF0dXNfY29kZRgDIAEoEVIKc3RhdHVzQ29kZRIaCghk'
    'ZXRlY3RlZBgEIAEoCFIIZGV0ZWN0ZWQSIQoMc2FtcGxlX3ZhbGlkGAUgASgIUgtzYW1wbGVWYW'
    'xpZBIZCghsb2NhbF9pZBgGIAEoDFIHbG9jYWxJZBIgCgltYXN0ZXJfaWQYByABKAxIAFIIbWFz'
    'dGVySWSIAQESGAoFZ21faWQYCCABKAxIAVIEZ21JZIgBARIjCg1vYnNlcnZlZF9iZXN0GAkgAS'
    'gIUgxvYnNlcnZlZEJlc3QSLAoSbWFzdGVyX3BvcnRfbnVtYmVyGAogASgNUhBtYXN0ZXJQb3J0'
    'TnVtYmVyEhYKBmRvbWFpbhgLIAEoDVIGZG9tYWluEi0KEnRyYW5zcG9ydF9zcGVjaWZpYxgMIA'
    'EoDVIRdHJhbnNwb3J0U3BlY2lmaWMSIwoObGFzdF9yeF9hZ2VfbXMYDSABKA1SC2xhc3RSeEFn'
    'ZU1zEiAKCW9mZnNldF9ucxgOIAEoEkgCUghvZmZzZXROc4gBARInCg1wYXRoX2RlbGF5X25zGA'
    '8gASgSSANSC3BhdGhEZWxheU5ziAEBEh4KCHJhdGVfcHBiGBAgASgRSARSB3JhdGVQcGKIAQES'
    'LgoRbG9jYWxfcHRwX3RpbWVfbnMYESABKANIBVIObG9jYWxQdHBUaW1lTnOIAQESHQoKc3luY1'
    '9jb3VudBgSIAEoDVIJc3luY0NvdW50EiYKD2ZvbGxvd191cF9jb3VudBgTIAEoDVINZm9sbG93'
    'VXBDb3VudBImCg9kZWxheV9yZXFfY291bnQYFCABKA1SDWRlbGF5UmVxQ291bnQSKAoQZGVsYX'
    'lfcmVzcF9jb3VudBgVIAEoDVIOZGVsYXlSZXNwQ291bnQSJQoOYW5ub3VuY2VfY291bnQYFiAB'
    'KA1SDWFubm91bmNlQ291bnQSJQoOdGltZXN0YW1wX21vZGUYFyABKAlSDXRpbWVzdGFtcE1vZG'
    'USKAoIYW5ub3VuY2UYGCABKAsyDC5lZy5Bbm5vdW5jZVIIYW5ub3VuY2USFwoHbGlua19pZBgZ'
    'IAEoDVIGbGlua0lkInEKBVN0YXRlEg8KC1VOU1BFQ0lGSUVEEAASDQoJTElTVEVOSU5HEAESEw'
    'oPTUFTVEVSX09CU0VSVkVEEAISDQoJU1lOQ19TRUVOEAMSDgoKRVNUSU1BVElORxAEEgkKBVNU'
    'QUxFEAUSCQoFRVJST1IQBkIMCgpfbWFzdGVyX2lkQggKBl9nbV9pZEIMCgpfb2Zmc2V0X25zQh'
    'AKDl9wYXRoX2RlbGF5X25zQgsKCV9yYXRlX3BwYkIUChJfbG9jYWxfcHRwX3RpbWVfbnM=');

@$core.Deprecated('Use announceDescriptor instead')
const Announce$json = {
  '1': 'Announce',
  '2': [
    {'1': 'priority1', '3': 1, '4': 1, '5': 13, '10': 'priority1'},
    {'1': 'priority2', '3': 2, '4': 1, '5': 13, '10': 'priority2'},
    {'1': 'clock_class', '3': 3, '4': 1, '5': 13, '10': 'clockClass'},
    {'1': 'clock_accuracy', '3': 4, '4': 1, '5': 13, '10': 'clockAccuracy'},
    {
      '1': 'offset_scaled_log_variance',
      '3': 5,
      '4': 1,
      '5': 13,
      '10': 'offsetScaledLogVariance'
    },
    {'1': 'steps_removed', '3': 6, '4': 1, '5': 13, '10': 'stepsRemoved'},
    {'1': 'utc_offset', '3': 7, '4': 1, '5': 17, '10': 'utcOffset'},
    {'1': 'time_traceable', '3': 8, '4': 1, '5': 8, '10': 'timeTraceable'},
    {
      '1': 'frequency_traceable',
      '3': 9,
      '4': 1,
      '5': 8,
      '10': 'frequencyTraceable'
    },
    {'1': 'ptp_timescale', '3': 10, '4': 1, '5': 8, '10': 'ptpTimescale'},
  ],
};

/// Descriptor for `Announce`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List announceDescriptor = $convert.base64Decode(
    'CghBbm5vdW5jZRIcCglwcmlvcml0eTEYASABKA1SCXByaW9yaXR5MRIcCglwcmlvcml0eTIYAi'
    'ABKA1SCXByaW9yaXR5MhIfCgtjbG9ja19jbGFzcxgDIAEoDVIKY2xvY2tDbGFzcxIlCg5jbG9j'
    'a19hY2N1cmFjeRgEIAEoDVINY2xvY2tBY2N1cmFjeRI7ChpvZmZzZXRfc2NhbGVkX2xvZ192YX'
    'JpYW5jZRgFIAEoDVIXb2Zmc2V0U2NhbGVkTG9nVmFyaWFuY2USIwoNc3RlcHNfcmVtb3ZlZBgG'
    'IAEoDVIMc3RlcHNSZW1vdmVkEh0KCnV0Y19vZmZzZXQYByABKBFSCXV0Y09mZnNldBIlCg50aW'
    '1lX3RyYWNlYWJsZRgIIAEoCFINdGltZVRyYWNlYWJsZRIvChNmcmVxdWVuY3lfdHJhY2VhYmxl'
    'GAkgASgIUhJmcmVxdWVuY3lUcmFjZWFibGUSIwoNcHRwX3RpbWVzY2FsZRgKIAEoCFIMcHRwVG'
    'ltZXNjYWxl');
