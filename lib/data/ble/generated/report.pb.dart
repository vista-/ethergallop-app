// This is a generated file - do not edit.
//
// Generated from report.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'report.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'report.pbenum.dart';

enum Section_Payload {
  connection,
  identity,
  ipv4,
  ipv6,
  options,
  lldp,
  route,
  ptp,
  clear_9,
  notSet
}

/// Report v3. Field numbers 1 through 8 must match the BLE section ID.
/// A withdrawal uses clear=true and the ID of the withdrawn section.
class Section extends $pb.GeneratedMessage {
  factory Section({
    Connection? connection,
    Identity? identity,
    Family? ipv4,
    Family? ipv6,
    Options? options,
    Neighbor? lldp,
    Route? route,
    Ptp? ptp,
    $core.bool? clear_9,
  }) {
    final result = Section._();
    if (connection != null) result.connection = connection;
    if (identity != null) result.identity = identity;
    if (ipv4 != null) result.ipv4 = ipv4;
    if (ipv6 != null) result.ipv6 = ipv6;
    if (options != null) result.options = options;
    if (lldp != null) result.lldp = lldp;
    if (route != null) result.route = route;
    if (ptp != null) result.ptp = ptp;
    if (clear_9 != null) result.clear_9 = clear_9;
    return result;
  }

  Section._();

  factory Section.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Section()..mergeFromBuffer(data, registry);
  factory Section.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Section()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, Section_Payload> _Section_PayloadByTag = {
    1: Section_Payload.connection,
    2: Section_Payload.identity,
    3: Section_Payload.ipv4,
    4: Section_Payload.ipv6,
    5: Section_Payload.options,
    6: Section_Payload.lldp,
    7: Section_Payload.route,
    8: Section_Payload.ptp,
    9: Section_Payload.clear_9,
    0: Section_Payload.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Section',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Section.$_createMessage)
    ..oo(0, [1, 2, 3, 4, 5, 6, 7, 8, 9])
    ..aOM<Connection>(1, _omitFieldNames ? '' : 'connection',
        subBuilder: Connection.$_createMessage)
    ..aOM<Identity>(2, _omitFieldNames ? '' : 'identity',
        subBuilder: Identity.$_createMessage)
    ..aOM<Family>(3, _omitFieldNames ? '' : 'ipv4',
        subBuilder: Family.$_createMessage)
    ..aOM<Family>(4, _omitFieldNames ? '' : 'ipv6',
        subBuilder: Family.$_createMessage)
    ..aOM<Options>(5, _omitFieldNames ? '' : 'options',
        subBuilder: Options.$_createMessage)
    ..aOM<Neighbor>(6, _omitFieldNames ? '' : 'lldp',
        subBuilder: Neighbor.$_createMessage)
    ..aOM<Route>(7, _omitFieldNames ? '' : 'route',
        subBuilder: Route.$_createMessage)
    ..aOM<Ptp>(8, _omitFieldNames ? '' : 'ptp', subBuilder: Ptp.$_createMessage)
    ..aOB(9, _omitFieldNames ? '' : 'clear')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Section clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Section copyWith(void Function(Section) updates) =>
      super.copyWith((message) => updates(message as Section)) as Section;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Section() / Section.new instead')
  static Section create() => Section._();
  static $pb.GeneratedMessage $_createMessage() => Section._();
  @$core.override
  Section createEmptyInstance() => Section._();
  @$core.pragma('dart2js:noInline')
  static Section getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Section>(Section.$_createMessage);
  static Section? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  Section_Payload whichPayload() => _Section_PayloadByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  void clearPayload() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  Connection get connection => $_getN(0);
  @$pb.TagNumber(1)
  set connection(Connection value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasConnection() => $_has(0);
  @$pb.TagNumber(1)
  void clearConnection() => $_clearField(1);
  @$pb.TagNumber(1)
  Connection ensureConnection() => $_ensure(0);

  @$pb.TagNumber(2)
  Identity get identity => $_getN(1);
  @$pb.TagNumber(2)
  set identity(Identity value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasIdentity() => $_has(1);
  @$pb.TagNumber(2)
  void clearIdentity() => $_clearField(2);
  @$pb.TagNumber(2)
  Identity ensureIdentity() => $_ensure(1);

  @$pb.TagNumber(3)
  Family get ipv4 => $_getN(2);
  @$pb.TagNumber(3)
  set ipv4(Family value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasIpv4() => $_has(2);
  @$pb.TagNumber(3)
  void clearIpv4() => $_clearField(3);
  @$pb.TagNumber(3)
  Family ensureIpv4() => $_ensure(2);

  @$pb.TagNumber(4)
  Family get ipv6 => $_getN(3);
  @$pb.TagNumber(4)
  set ipv6(Family value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasIpv6() => $_has(3);
  @$pb.TagNumber(4)
  void clearIpv6() => $_clearField(4);
  @$pb.TagNumber(4)
  Family ensureIpv6() => $_ensure(3);

  @$pb.TagNumber(5)
  Options get options => $_getN(4);
  @$pb.TagNumber(5)
  set options(Options value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasOptions() => $_has(4);
  @$pb.TagNumber(5)
  void clearOptions() => $_clearField(5);
  @$pb.TagNumber(5)
  Options ensureOptions() => $_ensure(4);

  @$pb.TagNumber(6)
  Neighbor get lldp => $_getN(5);
  @$pb.TagNumber(6)
  set lldp(Neighbor value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasLldp() => $_has(5);
  @$pb.TagNumber(6)
  void clearLldp() => $_clearField(6);
  @$pb.TagNumber(6)
  Neighbor ensureLldp() => $_ensure(5);

  @$pb.TagNumber(7)
  Route get route => $_getN(6);
  @$pb.TagNumber(7)
  set route(Route value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasRoute() => $_has(6);
  @$pb.TagNumber(7)
  void clearRoute() => $_clearField(7);
  @$pb.TagNumber(7)
  Route ensureRoute() => $_ensure(6);

  @$pb.TagNumber(8)
  Ptp get ptp => $_getN(7);
  @$pb.TagNumber(8)
  set ptp(Ptp value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasPtp() => $_has(7);
  @$pb.TagNumber(8)
  void clearPtp() => $_clearField(8);
  @$pb.TagNumber(8)
  Ptp ensurePtp() => $_ensure(7);

  @$pb.TagNumber(9)
  $core.bool get clear_9 => $_getBF(8);
  @$pb.TagNumber(9)
  set clear_9($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasClear_9() => $_has(8);
  @$pb.TagNumber(9)
  void clearClear_9() => $_clearField(9);
}

class Identity extends $pb.GeneratedMessage {
  factory Identity({
    $core.String? deviceName,
    $core.String? boardVersion,
    $core.String? firmwareVersion,
    $core.String? pingIpv4,
    $core.String? pingIpv6,
    $core.String? dnsTcpHost,
    $core.List<$core.int>? ethernetMac,
  }) {
    final result = Identity._();
    if (deviceName != null) result.deviceName = deviceName;
    if (boardVersion != null) result.boardVersion = boardVersion;
    if (firmwareVersion != null) result.firmwareVersion = firmwareVersion;
    if (pingIpv4 != null) result.pingIpv4 = pingIpv4;
    if (pingIpv6 != null) result.pingIpv6 = pingIpv6;
    if (dnsTcpHost != null) result.dnsTcpHost = dnsTcpHost;
    if (ethernetMac != null) result.ethernetMac = ethernetMac;
    return result;
  }

  Identity._();

  factory Identity.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Identity()..mergeFromBuffer(data, registry);
  factory Identity.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Identity()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Identity',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Identity.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'deviceName')
    ..aOS(2, _omitFieldNames ? '' : 'boardVersion')
    ..aOS(3, _omitFieldNames ? '' : 'firmwareVersion')
    ..aOS(4, _omitFieldNames ? '' : 'pingIpv4')
    ..aOS(5, _omitFieldNames ? '' : 'pingIpv6')
    ..aOS(6, _omitFieldNames ? '' : 'dnsTcpHost')
    ..a<$core.List<$core.int>>(
        7, _omitFieldNames ? '' : 'ethernetMac', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Identity clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Identity copyWith(void Function(Identity) updates) =>
      super.copyWith((message) => updates(message as Identity)) as Identity;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Identity() / Identity.new instead')
  static Identity create() => Identity._();
  static $pb.GeneratedMessage $_createMessage() => Identity._();
  @$core.override
  Identity createEmptyInstance() => Identity._();
  @$core.pragma('dart2js:noInline')
  static Identity getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Identity>(Identity.$_createMessage);
  static Identity? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get deviceName => $_getSZ(0);
  @$pb.TagNumber(1)
  set deviceName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasDeviceName() => $_has(0);
  @$pb.TagNumber(1)
  void clearDeviceName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get boardVersion => $_getSZ(1);
  @$pb.TagNumber(2)
  set boardVersion($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasBoardVersion() => $_has(1);
  @$pb.TagNumber(2)
  void clearBoardVersion() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get firmwareVersion => $_getSZ(2);
  @$pb.TagNumber(3)
  set firmwareVersion($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasFirmwareVersion() => $_has(2);
  @$pb.TagNumber(3)
  void clearFirmwareVersion() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get pingIpv4 => $_getSZ(3);
  @$pb.TagNumber(4)
  set pingIpv4($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasPingIpv4() => $_has(3);
  @$pb.TagNumber(4)
  void clearPingIpv4() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get pingIpv6 => $_getSZ(4);
  @$pb.TagNumber(5)
  set pingIpv6($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasPingIpv6() => $_has(4);
  @$pb.TagNumber(5)
  void clearPingIpv6() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.String get dnsTcpHost => $_getSZ(5);
  @$pb.TagNumber(6)
  set dnsTcpHost($core.String value) => $_setString(5, value);
  @$pb.TagNumber(6)
  $core.bool hasDnsTcpHost() => $_has(5);
  @$pb.TagNumber(6)
  void clearDnsTcpHost() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.List<$core.int> get ethernetMac => $_getN(6);
  @$pb.TagNumber(7)
  set ethernetMac($core.List<$core.int> value) => $_setBytes(6, value);
  @$pb.TagNumber(7)
  $core.bool hasEthernetMac() => $_has(6);
  @$pb.TagNumber(7)
  void clearEthernetMac() => $_clearField(7);
}

class Connection extends $pb.GeneratedMessage {
  factory Connection({
    $core.bool? enabled,
    $core.bool? linkUp,
    $core.int? linkId,
    Ipv4? ipv4,
    Ipv6? ipv6,
  }) {
    final result = Connection._();
    if (enabled != null) result.enabled = enabled;
    if (linkUp != null) result.linkUp = linkUp;
    if (linkId != null) result.linkId = linkId;
    if (ipv4 != null) result.ipv4 = ipv4;
    if (ipv6 != null) result.ipv6 = ipv6;
    return result;
  }

  Connection._();

  factory Connection.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Connection()..mergeFromBuffer(data, registry);
  factory Connection.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Connection()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Connection',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Connection.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'enabled')
    ..aOB(2, _omitFieldNames ? '' : 'linkUp')
    ..aI(3, _omitFieldNames ? '' : 'linkId', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Ipv4>(4, _omitFieldNames ? '' : 'ipv4',
        subBuilder: Ipv4.$_createMessage)
    ..aOM<Ipv6>(5, _omitFieldNames ? '' : 'ipv6',
        subBuilder: Ipv6.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Connection clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Connection copyWith(void Function(Connection) updates) =>
      super.copyWith((message) => updates(message as Connection)) as Connection;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Connection() / Connection.new instead')
  static Connection create() => Connection._();
  static $pb.GeneratedMessage $_createMessage() => Connection._();
  @$core.override
  Connection createEmptyInstance() => Connection._();
  @$core.pragma('dart2js:noInline')
  static Connection getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Connection>(Connection.$_createMessage);
  static Connection? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get enabled => $_getBF(0);
  @$pb.TagNumber(1)
  set enabled($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasEnabled() => $_has(0);
  @$pb.TagNumber(1)
  void clearEnabled() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get linkUp => $_getBF(1);
  @$pb.TagNumber(2)
  set linkUp($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLinkUp() => $_has(1);
  @$pb.TagNumber(2)
  void clearLinkUp() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get linkId => $_getIZ(2);
  @$pb.TagNumber(3)
  set linkId($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLinkId() => $_has(2);
  @$pb.TagNumber(3)
  void clearLinkId() => $_clearField(3);

  @$pb.TagNumber(4)
  Ipv4 get ipv4 => $_getN(3);
  @$pb.TagNumber(4)
  set ipv4(Ipv4 value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasIpv4() => $_has(3);
  @$pb.TagNumber(4)
  void clearIpv4() => $_clearField(4);
  @$pb.TagNumber(4)
  Ipv4 ensureIpv4() => $_ensure(3);

  @$pb.TagNumber(5)
  Ipv6 get ipv6 => $_getN(4);
  @$pb.TagNumber(5)
  set ipv6(Ipv6 value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasIpv6() => $_has(4);
  @$pb.TagNumber(5)
  void clearIpv6() => $_clearField(5);
  @$pb.TagNumber(5)
  Ipv6 ensureIpv6() => $_ensure(4);
}

class Ipv4 extends $pb.GeneratedMessage {
  factory Ipv4({
    $core.int? addressId,
    Lease? dhcp,
  }) {
    final result = Ipv4._();
    if (addressId != null) result.addressId = addressId;
    if (dhcp != null) result.dhcp = dhcp;
    return result;
  }

  Ipv4._();

  factory Ipv4.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ipv4()..mergeFromBuffer(data, registry);
  factory Ipv4.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ipv4()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Ipv4',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Ipv4.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'addressId', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Lease>(2, _omitFieldNames ? '' : 'dhcp',
        subBuilder: Lease.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ipv4 clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ipv4 copyWith(void Function(Ipv4) updates) =>
      super.copyWith((message) => updates(message as Ipv4)) as Ipv4;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Ipv4() / Ipv4.new instead')
  static Ipv4 create() => Ipv4._();
  static $pb.GeneratedMessage $_createMessage() => Ipv4._();
  @$core.override
  Ipv4 createEmptyInstance() => Ipv4._();
  @$core.pragma('dart2js:noInline')
  static Ipv4 getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Ipv4>(Ipv4.$_createMessage);
  static Ipv4? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get addressId => $_getIZ(0);
  @$pb.TagNumber(1)
  set addressId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAddressId() => $_has(0);
  @$pb.TagNumber(1)
  void clearAddressId() => $_clearField(1);

  @$pb.TagNumber(2)
  Lease get dhcp => $_getN(1);
  @$pb.TagNumber(2)
  set dhcp(Lease value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDhcp() => $_has(1);
  @$pb.TagNumber(2)
  void clearDhcp() => $_clearField(2);
  @$pb.TagNumber(2)
  Lease ensureDhcp() => $_ensure(1);
}

class Lease extends $pb.GeneratedMessage {
  factory Lease({
    $core.String? ip,
    $core.String? gateway,
    $core.String? netmask,
    $core.String? dnsMain,
    $core.String? dnsBackup,
    $core.int? leaseTimeS,
    $core.int? renewTimeS,
    $core.int? rebindTimeS,
    $core.bool? capportOptionPresent,
    $core.bool? capportOptionCaptive,
  }) {
    final result = Lease._();
    if (ip != null) result.ip = ip;
    if (gateway != null) result.gateway = gateway;
    if (netmask != null) result.netmask = netmask;
    if (dnsMain != null) result.dnsMain = dnsMain;
    if (dnsBackup != null) result.dnsBackup = dnsBackup;
    if (leaseTimeS != null) result.leaseTimeS = leaseTimeS;
    if (renewTimeS != null) result.renewTimeS = renewTimeS;
    if (rebindTimeS != null) result.rebindTimeS = rebindTimeS;
    if (capportOptionPresent != null)
      result.capportOptionPresent = capportOptionPresent;
    if (capportOptionCaptive != null)
      result.capportOptionCaptive = capportOptionCaptive;
    return result;
  }

  Lease._();

  factory Lease.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Lease()..mergeFromBuffer(data, registry);
  factory Lease.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Lease()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Lease',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Lease.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'ip')
    ..aOS(2, _omitFieldNames ? '' : 'gateway')
    ..aOS(3, _omitFieldNames ? '' : 'netmask')
    ..aOS(4, _omitFieldNames ? '' : 'dnsMain')
    ..aOS(5, _omitFieldNames ? '' : 'dnsBackup')
    ..aI(6, _omitFieldNames ? '' : 'leaseTimeS', fieldType: $pb.PbFieldType.OU3)
    ..aI(7, _omitFieldNames ? '' : 'renewTimeS', fieldType: $pb.PbFieldType.OU3)
    ..aI(8, _omitFieldNames ? '' : 'rebindTimeS',
        fieldType: $pb.PbFieldType.OU3)
    ..aOB(9, _omitFieldNames ? '' : 'capportOptionPresent')
    ..aOB(10, _omitFieldNames ? '' : 'capportOptionCaptive')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Lease clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Lease copyWith(void Function(Lease) updates) =>
      super.copyWith((message) => updates(message as Lease)) as Lease;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Lease() / Lease.new instead')
  static Lease create() => Lease._();
  static $pb.GeneratedMessage $_createMessage() => Lease._();
  @$core.override
  Lease createEmptyInstance() => Lease._();
  @$core.pragma('dart2js:noInline')
  static Lease getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Lease>(Lease.$_createMessage);
  static Lease? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get ip => $_getSZ(0);
  @$pb.TagNumber(1)
  set ip($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasIp() => $_has(0);
  @$pb.TagNumber(1)
  void clearIp() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get gateway => $_getSZ(1);
  @$pb.TagNumber(2)
  set gateway($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasGateway() => $_has(1);
  @$pb.TagNumber(2)
  void clearGateway() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get netmask => $_getSZ(2);
  @$pb.TagNumber(3)
  set netmask($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasNetmask() => $_has(2);
  @$pb.TagNumber(3)
  void clearNetmask() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get dnsMain => $_getSZ(3);
  @$pb.TagNumber(4)
  set dnsMain($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDnsMain() => $_has(3);
  @$pb.TagNumber(4)
  void clearDnsMain() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get dnsBackup => $_getSZ(4);
  @$pb.TagNumber(5)
  set dnsBackup($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasDnsBackup() => $_has(4);
  @$pb.TagNumber(5)
  void clearDnsBackup() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get leaseTimeS => $_getIZ(5);
  @$pb.TagNumber(6)
  set leaseTimeS($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasLeaseTimeS() => $_has(5);
  @$pb.TagNumber(6)
  void clearLeaseTimeS() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get renewTimeS => $_getIZ(6);
  @$pb.TagNumber(7)
  set renewTimeS($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasRenewTimeS() => $_has(6);
  @$pb.TagNumber(7)
  void clearRenewTimeS() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get rebindTimeS => $_getIZ(7);
  @$pb.TagNumber(8)
  set rebindTimeS($core.int value) => $_setUnsignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRebindTimeS() => $_has(7);
  @$pb.TagNumber(8)
  void clearRebindTimeS() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.bool get capportOptionPresent => $_getBF(8);
  @$pb.TagNumber(9)
  set capportOptionPresent($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasCapportOptionPresent() => $_has(8);
  @$pb.TagNumber(9)
  void clearCapportOptionPresent() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.bool get capportOptionCaptive => $_getBF(9);
  @$pb.TagNumber(10)
  set capportOptionCaptive($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasCapportOptionCaptive() => $_has(9);
  @$pb.TagNumber(10)
  void clearCapportOptionCaptive() => $_clearField(10);
}

class Ipv6 extends $pb.GeneratedMessage {
  factory Ipv6({
    $core.int? addressId,
    $core.String? address,
    $core.int? prefixLength,
    $core.String? linkLocalAddress,
    $core.int? linkLocalPrefixLength,
    $core.bool? raSeen,
    $core.String? router,
    $core.int? routerLifetimeS,
    $core.bool? raManaged,
    $core.bool? raOther,
    $core.bool? dhcp6Enabled,
    $core.String? dnsMain,
    $core.String? dnsBackup,
  }) {
    final result = Ipv6._();
    if (addressId != null) result.addressId = addressId;
    if (address != null) result.address = address;
    if (prefixLength != null) result.prefixLength = prefixLength;
    if (linkLocalAddress != null) result.linkLocalAddress = linkLocalAddress;
    if (linkLocalPrefixLength != null)
      result.linkLocalPrefixLength = linkLocalPrefixLength;
    if (raSeen != null) result.raSeen = raSeen;
    if (router != null) result.router = router;
    if (routerLifetimeS != null) result.routerLifetimeS = routerLifetimeS;
    if (raManaged != null) result.raManaged = raManaged;
    if (raOther != null) result.raOther = raOther;
    if (dhcp6Enabled != null) result.dhcp6Enabled = dhcp6Enabled;
    if (dnsMain != null) result.dnsMain = dnsMain;
    if (dnsBackup != null) result.dnsBackup = dnsBackup;
    return result;
  }

  Ipv6._();

  factory Ipv6.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ipv6()..mergeFromBuffer(data, registry);
  factory Ipv6.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ipv6()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Ipv6',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Ipv6.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'addressId', fieldType: $pb.PbFieldType.OU3)
    ..aOS(2, _omitFieldNames ? '' : 'address')
    ..aI(3, _omitFieldNames ? '' : 'prefixLength',
        fieldType: $pb.PbFieldType.OU3)
    ..aOS(4, _omitFieldNames ? '' : 'linkLocalAddress')
    ..aI(5, _omitFieldNames ? '' : 'linkLocalPrefixLength',
        fieldType: $pb.PbFieldType.OU3)
    ..aOB(6, _omitFieldNames ? '' : 'raSeen')
    ..aOS(7, _omitFieldNames ? '' : 'router')
    ..aI(8, _omitFieldNames ? '' : 'routerLifetimeS',
        fieldType: $pb.PbFieldType.OU3)
    ..aOB(9, _omitFieldNames ? '' : 'raManaged')
    ..aOB(10, _omitFieldNames ? '' : 'raOther')
    ..aOB(11, _omitFieldNames ? '' : 'dhcp6Enabled')
    ..aOS(12, _omitFieldNames ? '' : 'dnsMain')
    ..aOS(13, _omitFieldNames ? '' : 'dnsBackup')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ipv6 clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ipv6 copyWith(void Function(Ipv6) updates) =>
      super.copyWith((message) => updates(message as Ipv6)) as Ipv6;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Ipv6() / Ipv6.new instead')
  static Ipv6 create() => Ipv6._();
  static $pb.GeneratedMessage $_createMessage() => Ipv6._();
  @$core.override
  Ipv6 createEmptyInstance() => Ipv6._();
  @$core.pragma('dart2js:noInline')
  static Ipv6 getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Ipv6>(Ipv6.$_createMessage);
  static Ipv6? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get addressId => $_getIZ(0);
  @$pb.TagNumber(1)
  set addressId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAddressId() => $_has(0);
  @$pb.TagNumber(1)
  void clearAddressId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get address => $_getSZ(1);
  @$pb.TagNumber(2)
  set address($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAddress() => $_has(1);
  @$pb.TagNumber(2)
  void clearAddress() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get prefixLength => $_getIZ(2);
  @$pb.TagNumber(3)
  set prefixLength($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasPrefixLength() => $_has(2);
  @$pb.TagNumber(3)
  void clearPrefixLength() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.String get linkLocalAddress => $_getSZ(3);
  @$pb.TagNumber(4)
  set linkLocalAddress($core.String value) => $_setString(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLinkLocalAddress() => $_has(3);
  @$pb.TagNumber(4)
  void clearLinkLocalAddress() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get linkLocalPrefixLength => $_getIZ(4);
  @$pb.TagNumber(5)
  set linkLocalPrefixLength($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLinkLocalPrefixLength() => $_has(4);
  @$pb.TagNumber(5)
  void clearLinkLocalPrefixLength() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get raSeen => $_getBF(5);
  @$pb.TagNumber(6)
  set raSeen($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasRaSeen() => $_has(5);
  @$pb.TagNumber(6)
  void clearRaSeen() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.String get router => $_getSZ(6);
  @$pb.TagNumber(7)
  set router($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasRouter() => $_has(6);
  @$pb.TagNumber(7)
  void clearRouter() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get routerLifetimeS => $_getIZ(7);
  @$pb.TagNumber(8)
  set routerLifetimeS($core.int value) => $_setUnsignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRouterLifetimeS() => $_has(7);
  @$pb.TagNumber(8)
  void clearRouterLifetimeS() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.bool get raManaged => $_getBF(8);
  @$pb.TagNumber(9)
  set raManaged($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasRaManaged() => $_has(8);
  @$pb.TagNumber(9)
  void clearRaManaged() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.bool get raOther => $_getBF(9);
  @$pb.TagNumber(10)
  set raOther($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasRaOther() => $_has(9);
  @$pb.TagNumber(10)
  void clearRaOther() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.bool get dhcp6Enabled => $_getBF(10);
  @$pb.TagNumber(11)
  set dhcp6Enabled($core.bool value) => $_setBool(10, value);
  @$pb.TagNumber(11)
  $core.bool hasDhcp6Enabled() => $_has(10);
  @$pb.TagNumber(11)
  void clearDhcp6Enabled() => $_clearField(11);

  @$pb.TagNumber(12)
  $core.String get dnsMain => $_getSZ(11);
  @$pb.TagNumber(12)
  set dnsMain($core.String value) => $_setString(11, value);
  @$pb.TagNumber(12)
  $core.bool hasDnsMain() => $_has(11);
  @$pb.TagNumber(12)
  void clearDnsMain() => $_clearField(12);

  @$pb.TagNumber(13)
  $core.String get dnsBackup => $_getSZ(12);
  @$pb.TagNumber(13)
  set dnsBackup($core.String value) => $_setString(12, value);
  @$pb.TagNumber(13)
  $core.bool hasDnsBackup() => $_has(12);
  @$pb.TagNumber(13)
  void clearDnsBackup() => $_clearField(13);
}

class Options extends $pb.GeneratedMessage {
  factory Options({
    $core.int? addressId,
    $core.Iterable<DhcpOption>? rawOptions,
  }) {
    final result = Options._();
    if (addressId != null) result.addressId = addressId;
    if (rawOptions != null) result.rawOptions.addAll(rawOptions);
    return result;
  }

  Options._();

  factory Options.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Options()..mergeFromBuffer(data, registry);
  factory Options.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Options()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Options',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Options.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'addressId', fieldType: $pb.PbFieldType.OU3)
    ..pPM<DhcpOption>(2, _omitFieldNames ? '' : 'rawOptions',
        subBuilder: DhcpOption.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Options clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Options copyWith(void Function(Options) updates) =>
      super.copyWith((message) => updates(message as Options)) as Options;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Options() / Options.new instead')
  static Options create() => Options._();
  static $pb.GeneratedMessage $_createMessage() => Options._();
  @$core.override
  Options createEmptyInstance() => Options._();
  @$core.pragma('dart2js:noInline')
  static Options getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Options>(Options.$_createMessage);
  static Options? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get addressId => $_getIZ(0);
  @$pb.TagNumber(1)
  set addressId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAddressId() => $_has(0);
  @$pb.TagNumber(1)
  void clearAddressId() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<DhcpOption> get rawOptions => $_getList(1);
}

class DhcpOption extends $pb.GeneratedMessage {
  factory DhcpOption({
    $core.int? code,
    $core.int? originalLength,
    $core.List<$core.int>? value,
  }) {
    final result = DhcpOption._();
    if (code != null) result.code = code;
    if (originalLength != null) result.originalLength = originalLength;
    if (value != null) result.value = value;
    return result;
  }

  DhcpOption._();

  factory DhcpOption.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      DhcpOption()..mergeFromBuffer(data, registry);
  factory DhcpOption.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      DhcpOption()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DhcpOption',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: DhcpOption.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'code', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'originalLength',
        fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'value', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DhcpOption clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DhcpOption copyWith(void Function(DhcpOption) updates) =>
      super.copyWith((message) => updates(message as DhcpOption)) as DhcpOption;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use DhcpOption() / DhcpOption.new instead')
  static DhcpOption create() => DhcpOption._();
  static $pb.GeneratedMessage $_createMessage() => DhcpOption._();
  @$core.override
  DhcpOption createEmptyInstance() => DhcpOption._();
  @$core.pragma('dart2js:noInline')
  static DhcpOption getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DhcpOption>(DhcpOption.$_createMessage);
  static DhcpOption? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get code => $_getIZ(0);
  @$pb.TagNumber(1)
  set code($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCode() => $_has(0);
  @$pb.TagNumber(1)
  void clearCode() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get originalLength => $_getIZ(1);
  @$pb.TagNumber(2)
  set originalLength($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasOriginalLength() => $_has(1);
  @$pb.TagNumber(2)
  void clearOriginalLength() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get value => $_getN(2);
  @$pb.TagNumber(3)
  set value($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasValue() => $_has(2);
  @$pb.TagNumber(3)
  void clearValue() => $_clearField(3);
}

class Neighbor extends $pb.GeneratedMessage {
  factory Neighbor({
    $core.int? linkId,
    $core.int? ttlS,
    $core.List<$core.int>? systemName,
    $core.List<$core.int>? systemDescription,
    $core.List<$core.int>? portDescription,
    $core.int? pvid,
    $core.List<$core.int>? vlanName,
  }) {
    final result = Neighbor._();
    if (linkId != null) result.linkId = linkId;
    if (ttlS != null) result.ttlS = ttlS;
    if (systemName != null) result.systemName = systemName;
    if (systemDescription != null) result.systemDescription = systemDescription;
    if (portDescription != null) result.portDescription = portDescription;
    if (pvid != null) result.pvid = pvid;
    if (vlanName != null) result.vlanName = vlanName;
    return result;
  }

  Neighbor._();

  factory Neighbor.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Neighbor()..mergeFromBuffer(data, registry);
  factory Neighbor.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Neighbor()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Neighbor',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Neighbor.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'linkId', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'ttlS', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'systemName', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'systemDescription', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        5, _omitFieldNames ? '' : 'portDescription', $pb.PbFieldType.OY)
    ..aI(6, _omitFieldNames ? '' : 'pvid', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        7, _omitFieldNames ? '' : 'vlanName', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Neighbor clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Neighbor copyWith(void Function(Neighbor) updates) =>
      super.copyWith((message) => updates(message as Neighbor)) as Neighbor;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Neighbor() / Neighbor.new instead')
  static Neighbor create() => Neighbor._();
  static $pb.GeneratedMessage $_createMessage() => Neighbor._();
  @$core.override
  Neighbor createEmptyInstance() => Neighbor._();
  @$core.pragma('dart2js:noInline')
  static Neighbor getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Neighbor>(Neighbor.$_createMessage);
  static Neighbor? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get linkId => $_getIZ(0);
  @$pb.TagNumber(1)
  set linkId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLinkId() => $_has(0);
  @$pb.TagNumber(1)
  void clearLinkId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get ttlS => $_getIZ(1);
  @$pb.TagNumber(2)
  set ttlS($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTtlS() => $_has(1);
  @$pb.TagNumber(2)
  void clearTtlS() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get systemName => $_getN(2);
  @$pb.TagNumber(3)
  set systemName($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSystemName() => $_has(2);
  @$pb.TagNumber(3)
  void clearSystemName() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.List<$core.int> get systemDescription => $_getN(3);
  @$pb.TagNumber(4)
  set systemDescription($core.List<$core.int> value) => $_setBytes(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSystemDescription() => $_has(3);
  @$pb.TagNumber(4)
  void clearSystemDescription() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.List<$core.int> get portDescription => $_getN(4);
  @$pb.TagNumber(5)
  set portDescription($core.List<$core.int> value) => $_setBytes(4, value);
  @$pb.TagNumber(5)
  $core.bool hasPortDescription() => $_has(4);
  @$pb.TagNumber(5)
  void clearPortDescription() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get pvid => $_getIZ(5);
  @$pb.TagNumber(6)
  set pvid($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasPvid() => $_has(5);
  @$pb.TagNumber(6)
  void clearPvid() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.List<$core.int> get vlanName => $_getN(6);
  @$pb.TagNumber(7)
  set vlanName($core.List<$core.int> value) => $_setBytes(6, value);
  @$pb.TagNumber(7)
  $core.bool hasVlanName() => $_has(6);
  @$pb.TagNumber(7)
  void clearVlanName() => $_clearField(7);
}

class Family extends $pb.GeneratedMessage {
  factory Family({
    Family_State? state,
    $core.int? addressId,
    $core.int? runId,
    $fixnum.Int64? startedMs,
    Probes? pingGateway,
    Probes? ping1111,
    Probes? pingGoogle,
    Tcp? tcpGoogle80,
    ExternalIp? externalIp,
    PathMtu? pmtud,
    Portal? captivePortal,
    Probes? stun,
    $core.String? pingTarget,
    $core.String? dnsTcpHost,
  }) {
    final result = Family._();
    if (state != null) result.state = state;
    if (addressId != null) result.addressId = addressId;
    if (runId != null) result.runId = runId;
    if (startedMs != null) result.startedMs = startedMs;
    if (pingGateway != null) result.pingGateway = pingGateway;
    if (ping1111 != null) result.ping1111 = ping1111;
    if (pingGoogle != null) result.pingGoogle = pingGoogle;
    if (tcpGoogle80 != null) result.tcpGoogle80 = tcpGoogle80;
    if (externalIp != null) result.externalIp = externalIp;
    if (pmtud != null) result.pmtud = pmtud;
    if (captivePortal != null) result.captivePortal = captivePortal;
    if (stun != null) result.stun = stun;
    if (pingTarget != null) result.pingTarget = pingTarget;
    if (dnsTcpHost != null) result.dnsTcpHost = dnsTcpHost;
    return result;
  }

  Family._();

  factory Family.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Family()..mergeFromBuffer(data, registry);
  factory Family.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Family()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Family',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Family.$_createMessage)
    ..aE<Family_State>(1, _omitFieldNames ? '' : 'state',
        enumValues: Family_State.values)
    ..aI(2, _omitFieldNames ? '' : 'addressId', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'runId', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(
        4, _omitFieldNames ? '' : 'startedMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aOM<Probes>(5, _omitFieldNames ? '' : 'pingGateway',
        subBuilder: Probes.$_createMessage)
    ..aOM<Probes>(6, _omitFieldNames ? '' : 'ping1111',
        subBuilder: Probes.$_createMessage)
    ..aOM<Probes>(7, _omitFieldNames ? '' : 'pingGoogle',
        subBuilder: Probes.$_createMessage)
    ..aOM<Tcp>(8, _omitFieldNames ? '' : 'tcpGoogle80',
        subBuilder: Tcp.$_createMessage)
    ..aOM<ExternalIp>(9, _omitFieldNames ? '' : 'externalIp',
        subBuilder: ExternalIp.$_createMessage)
    ..aOM<PathMtu>(10, _omitFieldNames ? '' : 'pmtud',
        subBuilder: PathMtu.$_createMessage)
    ..aOM<Portal>(11, _omitFieldNames ? '' : 'captivePortal',
        subBuilder: Portal.$_createMessage)
    ..aOM<Probes>(12, _omitFieldNames ? '' : 'stun',
        subBuilder: Probes.$_createMessage)
    ..aOS(13, _omitFieldNames ? '' : 'pingTarget')
    ..aOS(14, _omitFieldNames ? '' : 'dnsTcpHost')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Family clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Family copyWith(void Function(Family) updates) =>
      super.copyWith((message) => updates(message as Family)) as Family;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Family() / Family.new instead')
  static Family create() => Family._();
  static $pb.GeneratedMessage $_createMessage() => Family._();
  @$core.override
  Family createEmptyInstance() => Family._();
  @$core.pragma('dart2js:noInline')
  static Family getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Family>(Family.$_createMessage);
  static Family? _defaultInstance;

  @$pb.TagNumber(1)
  Family_State get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(Family_State value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get addressId => $_getIZ(1);
  @$pb.TagNumber(2)
  set addressId($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAddressId() => $_has(1);
  @$pb.TagNumber(2)
  void clearAddressId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get runId => $_getIZ(2);
  @$pb.TagNumber(3)
  set runId($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasRunId() => $_has(2);
  @$pb.TagNumber(3)
  void clearRunId() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get startedMs => $_getI64(3);
  @$pb.TagNumber(4)
  set startedMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasStartedMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearStartedMs() => $_clearField(4);

  @$pb.TagNumber(5)
  Probes get pingGateway => $_getN(4);
  @$pb.TagNumber(5)
  set pingGateway(Probes value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasPingGateway() => $_has(4);
  @$pb.TagNumber(5)
  void clearPingGateway() => $_clearField(5);
  @$pb.TagNumber(5)
  Probes ensurePingGateway() => $_ensure(4);

  @$pb.TagNumber(6)
  Probes get ping1111 => $_getN(5);
  @$pb.TagNumber(6)
  set ping1111(Probes value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasPing1111() => $_has(5);
  @$pb.TagNumber(6)
  void clearPing1111() => $_clearField(6);
  @$pb.TagNumber(6)
  Probes ensurePing1111() => $_ensure(5);

  @$pb.TagNumber(7)
  Probes get pingGoogle => $_getN(6);
  @$pb.TagNumber(7)
  set pingGoogle(Probes value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasPingGoogle() => $_has(6);
  @$pb.TagNumber(7)
  void clearPingGoogle() => $_clearField(7);
  @$pb.TagNumber(7)
  Probes ensurePingGoogle() => $_ensure(6);

  @$pb.TagNumber(8)
  Tcp get tcpGoogle80 => $_getN(7);
  @$pb.TagNumber(8)
  set tcpGoogle80(Tcp value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasTcpGoogle80() => $_has(7);
  @$pb.TagNumber(8)
  void clearTcpGoogle80() => $_clearField(8);
  @$pb.TagNumber(8)
  Tcp ensureTcpGoogle80() => $_ensure(7);

  @$pb.TagNumber(9)
  ExternalIp get externalIp => $_getN(8);
  @$pb.TagNumber(9)
  set externalIp(ExternalIp value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasExternalIp() => $_has(8);
  @$pb.TagNumber(9)
  void clearExternalIp() => $_clearField(9);
  @$pb.TagNumber(9)
  ExternalIp ensureExternalIp() => $_ensure(8);

  @$pb.TagNumber(10)
  PathMtu get pmtud => $_getN(9);
  @$pb.TagNumber(10)
  set pmtud(PathMtu value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasPmtud() => $_has(9);
  @$pb.TagNumber(10)
  void clearPmtud() => $_clearField(10);
  @$pb.TagNumber(10)
  PathMtu ensurePmtud() => $_ensure(9);

  @$pb.TagNumber(11)
  Portal get captivePortal => $_getN(10);
  @$pb.TagNumber(11)
  set captivePortal(Portal value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasCaptivePortal() => $_has(10);
  @$pb.TagNumber(11)
  void clearCaptivePortal() => $_clearField(11);
  @$pb.TagNumber(11)
  Portal ensureCaptivePortal() => $_ensure(10);

  @$pb.TagNumber(12)
  Probes get stun => $_getN(11);
  @$pb.TagNumber(12)
  set stun(Probes value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasStun() => $_has(11);
  @$pb.TagNumber(12)
  void clearStun() => $_clearField(12);
  @$pb.TagNumber(12)
  Probes ensureStun() => $_ensure(11);

  @$pb.TagNumber(13)
  $core.String get pingTarget => $_getSZ(12);
  @$pb.TagNumber(13)
  set pingTarget($core.String value) => $_setString(12, value);
  @$pb.TagNumber(13)
  $core.bool hasPingTarget() => $_has(12);
  @$pb.TagNumber(13)
  void clearPingTarget() => $_clearField(13);

  @$pb.TagNumber(14)
  $core.String get dnsTcpHost => $_getSZ(13);
  @$pb.TagNumber(14)
  set dnsTcpHost($core.String value) => $_setString(13, value);
  @$pb.TagNumber(14)
  $core.bool hasDnsTcpHost() => $_has(13);
  @$pb.TagNumber(14)
  void clearDnsTcpHost() => $_clearField(14);
}

/// Measurements apply only when DONE. STUN also reports reordering.
class Probes extends $pb.GeneratedMessage {
  factory Probes({
    TestState? state,
    Reason? reason,
    $core.int? sent,
    $core.int? received,
    $core.double? lossPct,
    $core.double? rttMinMs,
    $core.double? rttAvgMs,
    $core.double? rttMaxMs,
    $core.double? jitterMs,
    $core.int? outOfOrder,
    $core.double? outOfOrderPct,
  }) {
    final result = Probes._();
    if (state != null) result.state = state;
    if (reason != null) result.reason = reason;
    if (sent != null) result.sent = sent;
    if (received != null) result.received = received;
    if (lossPct != null) result.lossPct = lossPct;
    if (rttMinMs != null) result.rttMinMs = rttMinMs;
    if (rttAvgMs != null) result.rttAvgMs = rttAvgMs;
    if (rttMaxMs != null) result.rttMaxMs = rttMaxMs;
    if (jitterMs != null) result.jitterMs = jitterMs;
    if (outOfOrder != null) result.outOfOrder = outOfOrder;
    if (outOfOrderPct != null) result.outOfOrderPct = outOfOrderPct;
    return result;
  }

  Probes._();

  factory Probes.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Probes()..mergeFromBuffer(data, registry);
  factory Probes.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Probes()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Probes',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Probes.$_createMessage)
    ..aE<TestState>(1, _omitFieldNames ? '' : 'state',
        enumValues: TestState.values)
    ..aE<Reason>(2, _omitFieldNames ? '' : 'reason', enumValues: Reason.values)
    ..aI(3, _omitFieldNames ? '' : 'sent', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'received', fieldType: $pb.PbFieldType.OU3)
    ..aD(5, _omitFieldNames ? '' : 'lossPct', fieldType: $pb.PbFieldType.OF)
    ..aD(6, _omitFieldNames ? '' : 'rttMinMs', fieldType: $pb.PbFieldType.OF)
    ..aD(7, _omitFieldNames ? '' : 'rttAvgMs', fieldType: $pb.PbFieldType.OF)
    ..aD(8, _omitFieldNames ? '' : 'rttMaxMs', fieldType: $pb.PbFieldType.OF)
    ..aD(9, _omitFieldNames ? '' : 'jitterMs', fieldType: $pb.PbFieldType.OF)
    ..aI(10, _omitFieldNames ? '' : 'outOfOrder',
        fieldType: $pb.PbFieldType.OU3)
    ..aD(11, _omitFieldNames ? '' : 'outOfOrderPct',
        fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Probes clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Probes copyWith(void Function(Probes) updates) =>
      super.copyWith((message) => updates(message as Probes)) as Probes;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Probes() / Probes.new instead')
  static Probes create() => Probes._();
  static $pb.GeneratedMessage $_createMessage() => Probes._();
  @$core.override
  Probes createEmptyInstance() => Probes._();
  @$core.pragma('dart2js:noInline')
  static Probes getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Probes>(Probes.$_createMessage);
  static Probes? _defaultInstance;

  @$pb.TagNumber(1)
  TestState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(TestState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  Reason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(Reason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get sent => $_getIZ(2);
  @$pb.TagNumber(3)
  set sent($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSent() => $_has(2);
  @$pb.TagNumber(3)
  void clearSent() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get received => $_getIZ(3);
  @$pb.TagNumber(4)
  set received($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasReceived() => $_has(3);
  @$pb.TagNumber(4)
  void clearReceived() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get lossPct => $_getN(4);
  @$pb.TagNumber(5)
  set lossPct($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLossPct() => $_has(4);
  @$pb.TagNumber(5)
  void clearLossPct() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get rttMinMs => $_getN(5);
  @$pb.TagNumber(6)
  set rttMinMs($core.double value) => $_setFloat(5, value);
  @$pb.TagNumber(6)
  $core.bool hasRttMinMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearRttMinMs() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.double get rttAvgMs => $_getN(6);
  @$pb.TagNumber(7)
  set rttAvgMs($core.double value) => $_setFloat(6, value);
  @$pb.TagNumber(7)
  $core.bool hasRttAvgMs() => $_has(6);
  @$pb.TagNumber(7)
  void clearRttAvgMs() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.double get rttMaxMs => $_getN(7);
  @$pb.TagNumber(8)
  set rttMaxMs($core.double value) => $_setFloat(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRttMaxMs() => $_has(7);
  @$pb.TagNumber(8)
  void clearRttMaxMs() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.double get jitterMs => $_getN(8);
  @$pb.TagNumber(9)
  set jitterMs($core.double value) => $_setFloat(8, value);
  @$pb.TagNumber(9)
  $core.bool hasJitterMs() => $_has(8);
  @$pb.TagNumber(9)
  void clearJitterMs() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get outOfOrder => $_getIZ(9);
  @$pb.TagNumber(10)
  set outOfOrder($core.int value) => $_setUnsignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasOutOfOrder() => $_has(9);
  @$pb.TagNumber(10)
  void clearOutOfOrder() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.double get outOfOrderPct => $_getN(10);
  @$pb.TagNumber(11)
  set outOfOrderPct($core.double value) => $_setFloat(10, value);
  @$pb.TagNumber(11)
  $core.bool hasOutOfOrderPct() => $_has(10);
  @$pb.TagNumber(11)
  void clearOutOfOrderPct() => $_clearField(11);
}

class Tcp extends $pb.GeneratedMessage {
  factory Tcp({
    TestState? state,
    Reason? reason,
    $core.bool? ok,
    $core.int? port,
    $core.double? connectMs,
  }) {
    final result = Tcp._();
    if (state != null) result.state = state;
    if (reason != null) result.reason = reason;
    if (ok != null) result.ok = ok;
    if (port != null) result.port = port;
    if (connectMs != null) result.connectMs = connectMs;
    return result;
  }

  Tcp._();

  factory Tcp.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Tcp()..mergeFromBuffer(data, registry);
  factory Tcp.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Tcp()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Tcp',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Tcp.$_createMessage)
    ..aE<TestState>(1, _omitFieldNames ? '' : 'state',
        enumValues: TestState.values)
    ..aE<Reason>(2, _omitFieldNames ? '' : 'reason', enumValues: Reason.values)
    ..aOB(3, _omitFieldNames ? '' : 'ok')
    ..aI(4, _omitFieldNames ? '' : 'port', fieldType: $pb.PbFieldType.OU3)
    ..aD(5, _omitFieldNames ? '' : 'connectMs', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Tcp clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Tcp copyWith(void Function(Tcp) updates) =>
      super.copyWith((message) => updates(message as Tcp)) as Tcp;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Tcp() / Tcp.new instead')
  static Tcp create() => Tcp._();
  static $pb.GeneratedMessage $_createMessage() => Tcp._();
  @$core.override
  Tcp createEmptyInstance() => Tcp._();
  @$core.pragma('dart2js:noInline')
  static Tcp getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Tcp>(Tcp.$_createMessage);
  static Tcp? _defaultInstance;

  @$pb.TagNumber(1)
  TestState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(TestState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  Reason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(Reason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get ok => $_getBF(2);
  @$pb.TagNumber(3)
  set ok($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasOk() => $_has(2);
  @$pb.TagNumber(3)
  void clearOk() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get port => $_getIZ(3);
  @$pb.TagNumber(4)
  set port($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasPort() => $_has(3);
  @$pb.TagNumber(4)
  void clearPort() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get connectMs => $_getN(4);
  @$pb.TagNumber(5)
  set connectMs($core.double value) => $_setFloat(4, value);
  @$pb.TagNumber(5)
  $core.bool hasConnectMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearConnectMs() => $_clearField(5);
}

class ExternalIp extends $pb.GeneratedMessage {
  factory ExternalIp({
    TestState? state,
    Reason? reason,
    $core.List<$core.int>? address,
  }) {
    final result = ExternalIp._();
    if (state != null) result.state = state;
    if (reason != null) result.reason = reason;
    if (address != null) result.address = address;
    return result;
  }

  ExternalIp._();

  factory ExternalIp.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ExternalIp()..mergeFromBuffer(data, registry);
  factory ExternalIp.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ExternalIp()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ExternalIp',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: ExternalIp.$_createMessage)
    ..aE<TestState>(1, _omitFieldNames ? '' : 'state',
        enumValues: TestState.values)
    ..aE<Reason>(2, _omitFieldNames ? '' : 'reason', enumValues: Reason.values)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'address', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExternalIp clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ExternalIp copyWith(void Function(ExternalIp) updates) =>
      super.copyWith((message) => updates(message as ExternalIp)) as ExternalIp;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ExternalIp() / ExternalIp.new instead')
  static ExternalIp create() => ExternalIp._();
  static $pb.GeneratedMessage $_createMessage() => ExternalIp._();
  @$core.override
  ExternalIp createEmptyInstance() => ExternalIp._();
  @$core.pragma('dart2js:noInline')
  static ExternalIp getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ExternalIp>(ExternalIp.$_createMessage);
  static ExternalIp? _defaultInstance;

  @$pb.TagNumber(1)
  TestState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(TestState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  Reason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(Reason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get address => $_getN(2);
  @$pb.TagNumber(3)
  set address($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAddress() => $_has(2);
  @$pb.TagNumber(3)
  void clearAddress() => $_clearField(3);
}

class PathMtu extends $pb.GeneratedMessage {
  factory PathMtu({
    TestState? state,
    Reason? reason,
    $core.int? pmtu,
    $core.int? error,
  }) {
    final result = PathMtu._();
    if (state != null) result.state = state;
    if (reason != null) result.reason = reason;
    if (pmtu != null) result.pmtu = pmtu;
    if (error != null) result.error = error;
    return result;
  }

  PathMtu._();

  factory PathMtu.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PathMtu()..mergeFromBuffer(data, registry);
  factory PathMtu.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PathMtu()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PathMtu',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: PathMtu.$_createMessage)
    ..aE<TestState>(1, _omitFieldNames ? '' : 'state',
        enumValues: TestState.values)
    ..aE<Reason>(2, _omitFieldNames ? '' : 'reason', enumValues: Reason.values)
    ..aI(3, _omitFieldNames ? '' : 'pmtu', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'error', fieldType: $pb.PbFieldType.OS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PathMtu clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PathMtu copyWith(void Function(PathMtu) updates) =>
      super.copyWith((message) => updates(message as PathMtu)) as PathMtu;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PathMtu() / PathMtu.new instead')
  static PathMtu create() => PathMtu._();
  static $pb.GeneratedMessage $_createMessage() => PathMtu._();
  @$core.override
  PathMtu createEmptyInstance() => PathMtu._();
  @$core.pragma('dart2js:noInline')
  static PathMtu getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PathMtu>(PathMtu.$_createMessage);
  static PathMtu? _defaultInstance;

  @$pb.TagNumber(1)
  TestState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(TestState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  Reason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(Reason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get pmtu => $_getIZ(2);
  @$pb.TagNumber(3)
  set pmtu($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasPmtu() => $_has(2);
  @$pb.TagNumber(3)
  void clearPmtu() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get error => $_getIZ(3);
  @$pb.TagNumber(4)
  set error($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasError() => $_has(3);
  @$pb.TagNumber(4)
  void clearError() => $_clearField(4);
}

class Portal extends $pb.GeneratedMessage {
  factory Portal({
    TestState? state,
    Reason? reason,
    Portal_Verdict? verdict,
  }) {
    final result = Portal._();
    if (state != null) result.state = state;
    if (reason != null) result.reason = reason;
    if (verdict != null) result.verdict = verdict;
    return result;
  }

  Portal._();

  factory Portal.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Portal()..mergeFromBuffer(data, registry);
  factory Portal.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Portal()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Portal',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Portal.$_createMessage)
    ..aE<TestState>(1, _omitFieldNames ? '' : 'state',
        enumValues: TestState.values)
    ..aE<Reason>(2, _omitFieldNames ? '' : 'reason', enumValues: Reason.values)
    ..aE<Portal_Verdict>(3, _omitFieldNames ? '' : 'verdict',
        enumValues: Portal_Verdict.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Portal clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Portal copyWith(void Function(Portal) updates) =>
      super.copyWith((message) => updates(message as Portal)) as Portal;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Portal() / Portal.new instead')
  static Portal create() => Portal._();
  static $pb.GeneratedMessage $_createMessage() => Portal._();
  @$core.override
  Portal createEmptyInstance() => Portal._();
  @$core.pragma('dart2js:noInline')
  static Portal getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Portal>(Portal.$_createMessage);
  static Portal? _defaultInstance;

  @$pb.TagNumber(1)
  TestState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(TestState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  Reason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(Reason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);

  @$pb.TagNumber(3)
  Portal_Verdict get verdict => $_getN(2);
  @$pb.TagNumber(3)
  set verdict(Portal_Verdict value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasVerdict() => $_has(2);
  @$pb.TagNumber(3)
  void clearVerdict() => $_clearField(3);
}

class Route extends $pb.GeneratedMessage {
  factory Route({
    $core.int? linkId,
    $core.int? runId,
    Route_Mode? mode,
    $core.List<$core.int>? target,
    Route_AddressFamily? family,
    $core.bool? active,
    $core.int? round,
    $core.int? errorCode,
    $core.Iterable<Hop>? hops,
  }) {
    final result = Route._();
    if (linkId != null) result.linkId = linkId;
    if (runId != null) result.runId = runId;
    if (mode != null) result.mode = mode;
    if (target != null) result.target = target;
    if (family != null) result.family = family;
    if (active != null) result.active = active;
    if (round != null) result.round = round;
    if (errorCode != null) result.errorCode = errorCode;
    if (hops != null) result.hops.addAll(hops);
    return result;
  }

  Route._();

  factory Route.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Route()..mergeFromBuffer(data, registry);
  factory Route.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Route()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Route',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Route.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'linkId', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'runId', fieldType: $pb.PbFieldType.OU3)
    ..aE<Route_Mode>(3, _omitFieldNames ? '' : 'mode',
        enumValues: Route_Mode.values)
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'target', $pb.PbFieldType.OY)
    ..aE<Route_AddressFamily>(5, _omitFieldNames ? '' : 'family',
        enumValues: Route_AddressFamily.values)
    ..aOB(6, _omitFieldNames ? '' : 'active')
    ..aI(7, _omitFieldNames ? '' : 'round', fieldType: $pb.PbFieldType.OU3)
    ..aI(8, _omitFieldNames ? '' : 'errorCode', fieldType: $pb.PbFieldType.OS3)
    ..pPM<Hop>(9, _omitFieldNames ? '' : 'hops',
        subBuilder: Hop.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Route clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Route copyWith(void Function(Route) updates) =>
      super.copyWith((message) => updates(message as Route)) as Route;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Route() / Route.new instead')
  static Route create() => Route._();
  static $pb.GeneratedMessage $_createMessage() => Route._();
  @$core.override
  Route createEmptyInstance() => Route._();
  @$core.pragma('dart2js:noInline')
  static Route getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Route>(Route.$_createMessage);
  static Route? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get linkId => $_getIZ(0);
  @$pb.TagNumber(1)
  set linkId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLinkId() => $_has(0);
  @$pb.TagNumber(1)
  void clearLinkId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get runId => $_getIZ(1);
  @$pb.TagNumber(2)
  set runId($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRunId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRunId() => $_clearField(2);

  @$pb.TagNumber(3)
  Route_Mode get mode => $_getN(2);
  @$pb.TagNumber(3)
  set mode(Route_Mode value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasMode() => $_has(2);
  @$pb.TagNumber(3)
  void clearMode() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.List<$core.int> get target => $_getN(3);
  @$pb.TagNumber(4)
  set target($core.List<$core.int> value) => $_setBytes(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTarget() => $_has(3);
  @$pb.TagNumber(4)
  void clearTarget() => $_clearField(4);

  @$pb.TagNumber(5)
  Route_AddressFamily get family => $_getN(4);
  @$pb.TagNumber(5)
  set family(Route_AddressFamily value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasFamily() => $_has(4);
  @$pb.TagNumber(5)
  void clearFamily() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get active => $_getBF(5);
  @$pb.TagNumber(6)
  set active($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasActive() => $_has(5);
  @$pb.TagNumber(6)
  void clearActive() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get round => $_getIZ(6);
  @$pb.TagNumber(7)
  set round($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasRound() => $_has(6);
  @$pb.TagNumber(7)
  void clearRound() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get errorCode => $_getIZ(7);
  @$pb.TagNumber(8)
  set errorCode($core.int value) => $_setSignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasErrorCode() => $_has(7);
  @$pb.TagNumber(8)
  void clearErrorCode() => $_clearField(8);

  @$pb.TagNumber(9)
  $pb.PbList<Hop> get hops => $_getList(8);
}

class Hop extends $pb.GeneratedMessage {
  factory Hop({
    $core.int? ttl,
    Hop_Status? status,
    $core.String? responder,
    $core.double? rttMs,
    $core.int? errorCode,
  }) {
    final result = Hop._();
    if (ttl != null) result.ttl = ttl;
    if (status != null) result.status = status;
    if (responder != null) result.responder = responder;
    if (rttMs != null) result.rttMs = rttMs;
    if (errorCode != null) result.errorCode = errorCode;
    return result;
  }

  Hop._();

  factory Hop.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Hop()..mergeFromBuffer(data, registry);
  factory Hop.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Hop()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Hop',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Hop.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'ttl', fieldType: $pb.PbFieldType.OU3)
    ..aE<Hop_Status>(2, _omitFieldNames ? '' : 'status',
        enumValues: Hop_Status.values)
    ..aOS(3, _omitFieldNames ? '' : 'responder')
    ..aD(4, _omitFieldNames ? '' : 'rttMs', fieldType: $pb.PbFieldType.OF)
    ..aI(5, _omitFieldNames ? '' : 'errorCode', fieldType: $pb.PbFieldType.OS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Hop clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Hop copyWith(void Function(Hop) updates) =>
      super.copyWith((message) => updates(message as Hop)) as Hop;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Hop() / Hop.new instead')
  static Hop create() => Hop._();
  static $pb.GeneratedMessage $_createMessage() => Hop._();
  @$core.override
  Hop createEmptyInstance() => Hop._();
  @$core.pragma('dart2js:noInline')
  static Hop getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Hop>(Hop.$_createMessage);
  static Hop? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get ttl => $_getIZ(0);
  @$pb.TagNumber(1)
  set ttl($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTtl() => $_has(0);
  @$pb.TagNumber(1)
  void clearTtl() => $_clearField(1);

  @$pb.TagNumber(2)
  Hop_Status get status => $_getN(1);
  @$pb.TagNumber(2)
  set status(Hop_Status value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasStatus() => $_has(1);
  @$pb.TagNumber(2)
  void clearStatus() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get responder => $_getSZ(2);
  @$pb.TagNumber(3)
  set responder($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasResponder() => $_has(2);
  @$pb.TagNumber(3)
  void clearResponder() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get rttMs => $_getN(3);
  @$pb.TagNumber(4)
  set rttMs($core.double value) => $_setFloat(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRttMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearRttMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get errorCode => $_getIZ(4);
  @$pb.TagNumber(5)
  set errorCode($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasErrorCode() => $_has(4);
  @$pb.TagNumber(5)
  void clearErrorCode() => $_clearField(5);
}

class Ptp extends $pb.GeneratedMessage {
  factory Ptp({
    $core.int? addressId,
    Ptp_State? state,
    $core.int? statusCode,
    $core.bool? detected,
    $core.bool? sampleValid,
    $core.List<$core.int>? localId,
    $core.List<$core.int>? masterId,
    $core.List<$core.int>? gmId,
    $core.bool? observedBest,
    $core.int? masterPortNumber,
    $core.int? domain,
    $core.int? transportSpecific,
    $core.int? lastRxAgeMs,
    $fixnum.Int64? offsetNs,
    $fixnum.Int64? pathDelayNs,
    $core.int? ratePpb,
    $fixnum.Int64? localPtpTimeNs,
    $core.int? syncCount,
    $core.int? followUpCount,
    $core.int? delayReqCount,
    $core.int? delayRespCount,
    $core.int? announceCount,
    $core.String? timestampMode,
    Announce? announce,
    $core.int? linkId,
  }) {
    final result = Ptp._();
    if (addressId != null) result.addressId = addressId;
    if (state != null) result.state = state;
    if (statusCode != null) result.statusCode = statusCode;
    if (detected != null) result.detected = detected;
    if (sampleValid != null) result.sampleValid = sampleValid;
    if (localId != null) result.localId = localId;
    if (masterId != null) result.masterId = masterId;
    if (gmId != null) result.gmId = gmId;
    if (observedBest != null) result.observedBest = observedBest;
    if (masterPortNumber != null) result.masterPortNumber = masterPortNumber;
    if (domain != null) result.domain = domain;
    if (transportSpecific != null) result.transportSpecific = transportSpecific;
    if (lastRxAgeMs != null) result.lastRxAgeMs = lastRxAgeMs;
    if (offsetNs != null) result.offsetNs = offsetNs;
    if (pathDelayNs != null) result.pathDelayNs = pathDelayNs;
    if (ratePpb != null) result.ratePpb = ratePpb;
    if (localPtpTimeNs != null) result.localPtpTimeNs = localPtpTimeNs;
    if (syncCount != null) result.syncCount = syncCount;
    if (followUpCount != null) result.followUpCount = followUpCount;
    if (delayReqCount != null) result.delayReqCount = delayReqCount;
    if (delayRespCount != null) result.delayRespCount = delayRespCount;
    if (announceCount != null) result.announceCount = announceCount;
    if (timestampMode != null) result.timestampMode = timestampMode;
    if (announce != null) result.announce = announce;
    if (linkId != null) result.linkId = linkId;
    return result;
  }

  Ptp._();

  factory Ptp.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ptp()..mergeFromBuffer(data, registry);
  factory Ptp.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ptp()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Ptp',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Ptp.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'addressId', fieldType: $pb.PbFieldType.OU3)
    ..aE<Ptp_State>(2, _omitFieldNames ? '' : 'state',
        enumValues: Ptp_State.values)
    ..aI(3, _omitFieldNames ? '' : 'statusCode', fieldType: $pb.PbFieldType.OS3)
    ..aOB(4, _omitFieldNames ? '' : 'detected')
    ..aOB(5, _omitFieldNames ? '' : 'sampleValid')
    ..a<$core.List<$core.int>>(
        6, _omitFieldNames ? '' : 'localId', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        7, _omitFieldNames ? '' : 'masterId', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        8, _omitFieldNames ? '' : 'gmId', $pb.PbFieldType.OY)
    ..aOB(9, _omitFieldNames ? '' : 'observedBest')
    ..aI(10, _omitFieldNames ? '' : 'masterPortNumber',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(11, _omitFieldNames ? '' : 'domain', fieldType: $pb.PbFieldType.OU3)
    ..aI(12, _omitFieldNames ? '' : 'transportSpecific',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(13, _omitFieldNames ? '' : 'lastRxAgeMs',
        fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(
        14, _omitFieldNames ? '' : 'offsetNs', $pb.PbFieldType.OS6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..a<$fixnum.Int64>(
        15, _omitFieldNames ? '' : 'pathDelayNs', $pb.PbFieldType.OS6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aI(16, _omitFieldNames ? '' : 'ratePpb', fieldType: $pb.PbFieldType.OS3)
    ..aInt64(17, _omitFieldNames ? '' : 'localPtpTimeNs')
    ..aI(18, _omitFieldNames ? '' : 'syncCount', fieldType: $pb.PbFieldType.OU3)
    ..aI(19, _omitFieldNames ? '' : 'followUpCount',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(20, _omitFieldNames ? '' : 'delayReqCount',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(21, _omitFieldNames ? '' : 'delayRespCount',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(22, _omitFieldNames ? '' : 'announceCount',
        fieldType: $pb.PbFieldType.OU3)
    ..aOS(23, _omitFieldNames ? '' : 'timestampMode')
    ..aOM<Announce>(24, _omitFieldNames ? '' : 'announce',
        subBuilder: Announce.$_createMessage)
    ..aI(25, _omitFieldNames ? '' : 'linkId', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ptp clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ptp copyWith(void Function(Ptp) updates) =>
      super.copyWith((message) => updates(message as Ptp)) as Ptp;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Ptp() / Ptp.new instead')
  static Ptp create() => Ptp._();
  static $pb.GeneratedMessage $_createMessage() => Ptp._();
  @$core.override
  Ptp createEmptyInstance() => Ptp._();
  @$core.pragma('dart2js:noInline')
  static Ptp getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Ptp>(Ptp.$_createMessage);
  static Ptp? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get addressId => $_getIZ(0);
  @$pb.TagNumber(1)
  set addressId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAddressId() => $_has(0);
  @$pb.TagNumber(1)
  void clearAddressId() => $_clearField(1);

  @$pb.TagNumber(2)
  Ptp_State get state => $_getN(1);
  @$pb.TagNumber(2)
  set state(Ptp_State value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasState() => $_has(1);
  @$pb.TagNumber(2)
  void clearState() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get statusCode => $_getIZ(2);
  @$pb.TagNumber(3)
  set statusCode($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStatusCode() => $_has(2);
  @$pb.TagNumber(3)
  void clearStatusCode() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.bool get detected => $_getBF(3);
  @$pb.TagNumber(4)
  set detected($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDetected() => $_has(3);
  @$pb.TagNumber(4)
  void clearDetected() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get sampleValid => $_getBF(4);
  @$pb.TagNumber(5)
  set sampleValid($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSampleValid() => $_has(4);
  @$pb.TagNumber(5)
  void clearSampleValid() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.List<$core.int> get localId => $_getN(5);
  @$pb.TagNumber(6)
  set localId($core.List<$core.int> value) => $_setBytes(5, value);
  @$pb.TagNumber(6)
  $core.bool hasLocalId() => $_has(5);
  @$pb.TagNumber(6)
  void clearLocalId() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.List<$core.int> get masterId => $_getN(6);
  @$pb.TagNumber(7)
  set masterId($core.List<$core.int> value) => $_setBytes(6, value);
  @$pb.TagNumber(7)
  $core.bool hasMasterId() => $_has(6);
  @$pb.TagNumber(7)
  void clearMasterId() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.List<$core.int> get gmId => $_getN(7);
  @$pb.TagNumber(8)
  set gmId($core.List<$core.int> value) => $_setBytes(7, value);
  @$pb.TagNumber(8)
  $core.bool hasGmId() => $_has(7);
  @$pb.TagNumber(8)
  void clearGmId() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.bool get observedBest => $_getBF(8);
  @$pb.TagNumber(9)
  set observedBest($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasObservedBest() => $_has(8);
  @$pb.TagNumber(9)
  void clearObservedBest() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get masterPortNumber => $_getIZ(9);
  @$pb.TagNumber(10)
  set masterPortNumber($core.int value) => $_setUnsignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasMasterPortNumber() => $_has(9);
  @$pb.TagNumber(10)
  void clearMasterPortNumber() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.int get domain => $_getIZ(10);
  @$pb.TagNumber(11)
  set domain($core.int value) => $_setUnsignedInt32(10, value);
  @$pb.TagNumber(11)
  $core.bool hasDomain() => $_has(10);
  @$pb.TagNumber(11)
  void clearDomain() => $_clearField(11);

  @$pb.TagNumber(12)
  $core.int get transportSpecific => $_getIZ(11);
  @$pb.TagNumber(12)
  set transportSpecific($core.int value) => $_setUnsignedInt32(11, value);
  @$pb.TagNumber(12)
  $core.bool hasTransportSpecific() => $_has(11);
  @$pb.TagNumber(12)
  void clearTransportSpecific() => $_clearField(12);

  @$pb.TagNumber(13)
  $core.int get lastRxAgeMs => $_getIZ(12);
  @$pb.TagNumber(13)
  set lastRxAgeMs($core.int value) => $_setUnsignedInt32(12, value);
  @$pb.TagNumber(13)
  $core.bool hasLastRxAgeMs() => $_has(12);
  @$pb.TagNumber(13)
  void clearLastRxAgeMs() => $_clearField(13);

  @$pb.TagNumber(14)
  $fixnum.Int64 get offsetNs => $_getI64(13);
  @$pb.TagNumber(14)
  set offsetNs($fixnum.Int64 value) => $_setInt64(13, value);
  @$pb.TagNumber(14)
  $core.bool hasOffsetNs() => $_has(13);
  @$pb.TagNumber(14)
  void clearOffsetNs() => $_clearField(14);

  @$pb.TagNumber(15)
  $fixnum.Int64 get pathDelayNs => $_getI64(14);
  @$pb.TagNumber(15)
  set pathDelayNs($fixnum.Int64 value) => $_setInt64(14, value);
  @$pb.TagNumber(15)
  $core.bool hasPathDelayNs() => $_has(14);
  @$pb.TagNumber(15)
  void clearPathDelayNs() => $_clearField(15);

  @$pb.TagNumber(16)
  $core.int get ratePpb => $_getIZ(15);
  @$pb.TagNumber(16)
  set ratePpb($core.int value) => $_setSignedInt32(15, value);
  @$pb.TagNumber(16)
  $core.bool hasRatePpb() => $_has(15);
  @$pb.TagNumber(16)
  void clearRatePpb() => $_clearField(16);

  @$pb.TagNumber(17)
  $fixnum.Int64 get localPtpTimeNs => $_getI64(16);
  @$pb.TagNumber(17)
  set localPtpTimeNs($fixnum.Int64 value) => $_setInt64(16, value);
  @$pb.TagNumber(17)
  $core.bool hasLocalPtpTimeNs() => $_has(16);
  @$pb.TagNumber(17)
  void clearLocalPtpTimeNs() => $_clearField(17);

  @$pb.TagNumber(18)
  $core.int get syncCount => $_getIZ(17);
  @$pb.TagNumber(18)
  set syncCount($core.int value) => $_setUnsignedInt32(17, value);
  @$pb.TagNumber(18)
  $core.bool hasSyncCount() => $_has(17);
  @$pb.TagNumber(18)
  void clearSyncCount() => $_clearField(18);

  @$pb.TagNumber(19)
  $core.int get followUpCount => $_getIZ(18);
  @$pb.TagNumber(19)
  set followUpCount($core.int value) => $_setUnsignedInt32(18, value);
  @$pb.TagNumber(19)
  $core.bool hasFollowUpCount() => $_has(18);
  @$pb.TagNumber(19)
  void clearFollowUpCount() => $_clearField(19);

  @$pb.TagNumber(20)
  $core.int get delayReqCount => $_getIZ(19);
  @$pb.TagNumber(20)
  set delayReqCount($core.int value) => $_setUnsignedInt32(19, value);
  @$pb.TagNumber(20)
  $core.bool hasDelayReqCount() => $_has(19);
  @$pb.TagNumber(20)
  void clearDelayReqCount() => $_clearField(20);

  @$pb.TagNumber(21)
  $core.int get delayRespCount => $_getIZ(20);
  @$pb.TagNumber(21)
  set delayRespCount($core.int value) => $_setUnsignedInt32(20, value);
  @$pb.TagNumber(21)
  $core.bool hasDelayRespCount() => $_has(20);
  @$pb.TagNumber(21)
  void clearDelayRespCount() => $_clearField(21);

  @$pb.TagNumber(22)
  $core.int get announceCount => $_getIZ(21);
  @$pb.TagNumber(22)
  set announceCount($core.int value) => $_setUnsignedInt32(21, value);
  @$pb.TagNumber(22)
  $core.bool hasAnnounceCount() => $_has(21);
  @$pb.TagNumber(22)
  void clearAnnounceCount() => $_clearField(22);

  @$pb.TagNumber(23)
  $core.String get timestampMode => $_getSZ(22);
  @$pb.TagNumber(23)
  set timestampMode($core.String value) => $_setString(22, value);
  @$pb.TagNumber(23)
  $core.bool hasTimestampMode() => $_has(22);
  @$pb.TagNumber(23)
  void clearTimestampMode() => $_clearField(23);

  @$pb.TagNumber(24)
  Announce get announce => $_getN(23);
  @$pb.TagNumber(24)
  set announce(Announce value) => $_setField(24, value);
  @$pb.TagNumber(24)
  $core.bool hasAnnounce() => $_has(23);
  @$pb.TagNumber(24)
  void clearAnnounce() => $_clearField(24);
  @$pb.TagNumber(24)
  Announce ensureAnnounce() => $_ensure(23);

  @$pb.TagNumber(25)
  $core.int get linkId => $_getIZ(24);
  @$pb.TagNumber(25)
  set linkId($core.int value) => $_setUnsignedInt32(24, value);
  @$pb.TagNumber(25)
  $core.bool hasLinkId() => $_has(24);
  @$pb.TagNumber(25)
  void clearLinkId() => $_clearField(25);
}

class Announce extends $pb.GeneratedMessage {
  factory Announce({
    $core.int? priority1,
    $core.int? priority2,
    $core.int? clockClass,
    $core.int? clockAccuracy,
    $core.int? offsetScaledLogVariance,
    $core.int? stepsRemoved,
    $core.int? utcOffset,
    $core.bool? timeTraceable,
    $core.bool? frequencyTraceable,
    $core.bool? ptpTimescale,
  }) {
    final result = Announce._();
    if (priority1 != null) result.priority1 = priority1;
    if (priority2 != null) result.priority2 = priority2;
    if (clockClass != null) result.clockClass = clockClass;
    if (clockAccuracy != null) result.clockAccuracy = clockAccuracy;
    if (offsetScaledLogVariance != null)
      result.offsetScaledLogVariance = offsetScaledLogVariance;
    if (stepsRemoved != null) result.stepsRemoved = stepsRemoved;
    if (utcOffset != null) result.utcOffset = utcOffset;
    if (timeTraceable != null) result.timeTraceable = timeTraceable;
    if (frequencyTraceable != null)
      result.frequencyTraceable = frequencyTraceable;
    if (ptpTimescale != null) result.ptpTimescale = ptpTimescale;
    return result;
  }

  Announce._();

  factory Announce.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Announce()..mergeFromBuffer(data, registry);
  factory Announce.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Announce()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Announce',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'eg'),
      createEmptyInstance: Announce.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'priority1', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'priority2', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'clockClass', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'clockAccuracy',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'offsetScaledLogVariance',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(6, _omitFieldNames ? '' : 'stepsRemoved',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(7, _omitFieldNames ? '' : 'utcOffset', fieldType: $pb.PbFieldType.OS3)
    ..aOB(8, _omitFieldNames ? '' : 'timeTraceable')
    ..aOB(9, _omitFieldNames ? '' : 'frequencyTraceable')
    ..aOB(10, _omitFieldNames ? '' : 'ptpTimescale')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Announce clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Announce copyWith(void Function(Announce) updates) =>
      super.copyWith((message) => updates(message as Announce)) as Announce;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Announce() / Announce.new instead')
  static Announce create() => Announce._();
  static $pb.GeneratedMessage $_createMessage() => Announce._();
  @$core.override
  Announce createEmptyInstance() => Announce._();
  @$core.pragma('dart2js:noInline')
  static Announce getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Announce>(Announce.$_createMessage);
  static Announce? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get priority1 => $_getIZ(0);
  @$pb.TagNumber(1)
  set priority1($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPriority1() => $_has(0);
  @$pb.TagNumber(1)
  void clearPriority1() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get priority2 => $_getIZ(1);
  @$pb.TagNumber(2)
  set priority2($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPriority2() => $_has(1);
  @$pb.TagNumber(2)
  void clearPriority2() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get clockClass => $_getIZ(2);
  @$pb.TagNumber(3)
  set clockClass($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasClockClass() => $_has(2);
  @$pb.TagNumber(3)
  void clearClockClass() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get clockAccuracy => $_getIZ(3);
  @$pb.TagNumber(4)
  set clockAccuracy($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasClockAccuracy() => $_has(3);
  @$pb.TagNumber(4)
  void clearClockAccuracy() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get offsetScaledLogVariance => $_getIZ(4);
  @$pb.TagNumber(5)
  set offsetScaledLogVariance($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasOffsetScaledLogVariance() => $_has(4);
  @$pb.TagNumber(5)
  void clearOffsetScaledLogVariance() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get stepsRemoved => $_getIZ(5);
  @$pb.TagNumber(6)
  set stepsRemoved($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasStepsRemoved() => $_has(5);
  @$pb.TagNumber(6)
  void clearStepsRemoved() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get utcOffset => $_getIZ(6);
  @$pb.TagNumber(7)
  set utcOffset($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasUtcOffset() => $_has(6);
  @$pb.TagNumber(7)
  void clearUtcOffset() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.bool get timeTraceable => $_getBF(7);
  @$pb.TagNumber(8)
  set timeTraceable($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasTimeTraceable() => $_has(7);
  @$pb.TagNumber(8)
  void clearTimeTraceable() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.bool get frequencyTraceable => $_getBF(8);
  @$pb.TagNumber(9)
  set frequencyTraceable($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasFrequencyTraceable() => $_has(8);
  @$pb.TagNumber(9)
  void clearFrequencyTraceable() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.bool get ptpTimescale => $_getBF(9);
  @$pb.TagNumber(10)
  set ptpTimescale($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasPtpTimescale() => $_has(9);
  @$pb.TagNumber(10)
  void clearPtpTimescale() => $_clearField(10);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
