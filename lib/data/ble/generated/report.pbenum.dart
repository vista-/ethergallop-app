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

import 'package:protobuf/protobuf.dart' as $pb;

class TestState extends $pb.ProtobufEnum {
  static const TestState TEST_UNSPECIFIED =
      TestState._(0, _omitEnumNames ? '' : 'TEST_UNSPECIFIED');
  static const TestState WAITING =
      TestState._(1, _omitEnumNames ? '' : 'WAITING');
  static const TestState RUNNING =
      TestState._(2, _omitEnumNames ? '' : 'RUNNING');
  static const TestState DONE = TestState._(3, _omitEnumNames ? '' : 'DONE');
  static const TestState FAILED =
      TestState._(4, _omitEnumNames ? '' : 'FAILED');
  static const TestState SKIPPED =
      TestState._(5, _omitEnumNames ? '' : 'SKIPPED');

  static const $core.List<TestState> values = <TestState>[
    TEST_UNSPECIFIED,
    WAITING,
    RUNNING,
    DONE,
    FAILED,
    SKIPPED,
  ];

  static final $core.List<TestState?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 5);
  static TestState? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const TestState._(super.value, super.name);
}

class Reason extends $pb.ProtobufEnum {
  static const Reason REASON_UNSPECIFIED =
      Reason._(0, _omitEnumNames ? '' : 'REASON_UNSPECIFIED');
  static const Reason DNS = Reason._(1, _omitEnumNames ? '' : 'DNS');
  static const Reason SETUP = Reason._(2, _omitEnumNames ? '' : 'SETUP');
  static const Reason TIMEOUT = Reason._(3, _omitEnumNames ? '' : 'TIMEOUT');
  static const Reason IO = Reason._(4, _omitEnumNames ? '' : 'IO');
  static const Reason NO_GATEWAY =
      Reason._(5, _omitEnumNames ? '' : 'NO_GATEWAY');
  static const Reason CAPTIVE_PORTAL =
      Reason._(6, _omitEnumNames ? '' : 'CAPTIVE_PORTAL');

  static const $core.List<Reason> values = <Reason>[
    REASON_UNSPECIFIED,
    DNS,
    SETUP,
    TIMEOUT,
    IO,
    NO_GATEWAY,
    CAPTIVE_PORTAL,
  ];

  static final $core.List<Reason?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static Reason? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Reason._(super.value, super.name);
}

class Family_State extends $pb.ProtobufEnum {
  static const Family_State UNSPECIFIED =
      Family_State._(0, _omitEnumNames ? '' : 'UNSPECIFIED');
  static const Family_State PENDING =
      Family_State._(1, _omitEnumNames ? '' : 'PENDING');
  static const Family_State COMPLETE =
      Family_State._(2, _omitEnumNames ? '' : 'COMPLETE');
  static const Family_State NOT_APPLICABLE =
      Family_State._(3, _omitEnumNames ? '' : 'NOT_APPLICABLE');

  static const $core.List<Family_State> values = <Family_State>[
    UNSPECIFIED,
    PENDING,
    COMPLETE,
    NOT_APPLICABLE,
  ];

  static final $core.List<Family_State?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static Family_State? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Family_State._(super.value, super.name);
}

class Portal_Verdict extends $pb.ProtobufEnum {
  static const Portal_Verdict UNKNOWN =
      Portal_Verdict._(0, _omitEnumNames ? '' : 'UNKNOWN');
  static const Portal_Verdict DETECTED =
      Portal_Verdict._(1, _omitEnumNames ? '' : 'DETECTED');
  static const Portal_Verdict NOT_DETECTED =
      Portal_Verdict._(2, _omitEnumNames ? '' : 'NOT_DETECTED');

  static const $core.List<Portal_Verdict> values = <Portal_Verdict>[
    UNKNOWN,
    DETECTED,
    NOT_DETECTED,
  ];

  static final $core.List<Portal_Verdict?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static Portal_Verdict? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Portal_Verdict._(super.value, super.name);
}

class Route_Mode extends $pb.ProtobufEnum {
  static const Route_Mode UNSPECIFIED =
      Route_Mode._(0, _omitEnumNames ? '' : 'UNSPECIFIED');
  static const Route_Mode PING = Route_Mode._(1, _omitEnumNames ? '' : 'PING');
  static const Route_Mode TRACEROUTE =
      Route_Mode._(2, _omitEnumNames ? '' : 'TRACEROUTE');
  static const Route_Mode MTR = Route_Mode._(3, _omitEnumNames ? '' : 'MTR');

  static const $core.List<Route_Mode> values = <Route_Mode>[
    UNSPECIFIED,
    PING,
    TRACEROUTE,
    MTR,
  ];

  static final $core.List<Route_Mode?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static Route_Mode? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Route_Mode._(super.value, super.name);
}

class Route_AddressFamily extends $pb.ProtobufEnum {
  static const Route_AddressFamily UNKNOWN =
      Route_AddressFamily._(0, _omitEnumNames ? '' : 'UNKNOWN');
  static const Route_AddressFamily IPV4 =
      Route_AddressFamily._(1, _omitEnumNames ? '' : 'IPV4');
  static const Route_AddressFamily IPV6 =
      Route_AddressFamily._(2, _omitEnumNames ? '' : 'IPV6');

  static const $core.List<Route_AddressFamily> values = <Route_AddressFamily>[
    UNKNOWN,
    IPV4,
    IPV6,
  ];

  static final $core.List<Route_AddressFamily?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static Route_AddressFamily? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Route_AddressFamily._(super.value, super.name);
}

class Hop_Status extends $pb.ProtobufEnum {
  static const Hop_Status UNSPECIFIED =
      Hop_Status._(0, _omitEnumNames ? '' : 'UNSPECIFIED');
  static const Hop_Status ECHO_REPLY =
      Hop_Status._(1, _omitEnumNames ? '' : 'ECHO_REPLY');
  static const Hop_Status TTL_EXCEEDED =
      Hop_Status._(2, _omitEnumNames ? '' : 'TTL_EXCEEDED');
  static const Hop_Status DESTINATION_UNREACHABLE =
      Hop_Status._(3, _omitEnumNames ? '' : 'DESTINATION_UNREACHABLE');
  static const Hop_Status ICMP_ERROR =
      Hop_Status._(4, _omitEnumNames ? '' : 'ICMP_ERROR');
  static const Hop_Status TIMEOUT =
      Hop_Status._(5, _omitEnumNames ? '' : 'TIMEOUT');
  static const Hop_Status SEND_ERROR =
      Hop_Status._(6, _omitEnumNames ? '' : 'SEND_ERROR');
  static const Hop_Status RESOLVE_ERROR =
      Hop_Status._(7, _omitEnumNames ? '' : 'RESOLVE_ERROR');

  static const $core.List<Hop_Status> values = <Hop_Status>[
    UNSPECIFIED,
    ECHO_REPLY,
    TTL_EXCEEDED,
    DESTINATION_UNREACHABLE,
    ICMP_ERROR,
    TIMEOUT,
    SEND_ERROR,
    RESOLVE_ERROR,
  ];

  static final $core.List<Hop_Status?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 7);
  static Hop_Status? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Hop_Status._(super.value, super.name);
}

class Ptp_State extends $pb.ProtobufEnum {
  static const Ptp_State UNSPECIFIED =
      Ptp_State._(0, _omitEnumNames ? '' : 'UNSPECIFIED');
  static const Ptp_State LISTENING =
      Ptp_State._(1, _omitEnumNames ? '' : 'LISTENING');
  static const Ptp_State MASTER_OBSERVED =
      Ptp_State._(2, _omitEnumNames ? '' : 'MASTER_OBSERVED');
  static const Ptp_State SYNC_SEEN =
      Ptp_State._(3, _omitEnumNames ? '' : 'SYNC_SEEN');
  static const Ptp_State ESTIMATING =
      Ptp_State._(4, _omitEnumNames ? '' : 'ESTIMATING');
  static const Ptp_State STALE = Ptp_State._(5, _omitEnumNames ? '' : 'STALE');
  static const Ptp_State ERROR = Ptp_State._(6, _omitEnumNames ? '' : 'ERROR');

  static const $core.List<Ptp_State> values = <Ptp_State>[
    UNSPECIFIED,
    LISTENING,
    MASTER_OBSERVED,
    SYNC_SEEN,
    ESTIMATING,
    STALE,
    ERROR,
  ];

  static final $core.List<Ptp_State?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static Ptp_State? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Ptp_State._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
