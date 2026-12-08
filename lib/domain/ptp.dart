import 'package:ethergallop/domain/ethergallop_report.dart';

/// Stores one PTP observation from a tester report.
///
/// The parser accepts values only when they have the expected JSON type.
/// Show a measurement only when its validity flag is true.
class PtpSnapshot {
  const PtpSnapshot({
    required this.state,
    required this.statusCode,
    required this.detected,
    required this.sampleValid,
    required this.masterValid,
    required this.gmValid,
    required this.observedBest,
    required this.offsetValid,
    required this.delayValid,
    required this.rateValid,
    required this.ptpTimeValid,
    required this.announceValid,
    required this.localId,
    required this.masterId,
    required this.gmId,
    required this.masterPortNumber,
    required this.domain,
    required this.transportSpecific,
    required this.profile,
    required this.lastRxAgeMs,
    required this.offsetNs,
    required this.pathDelayNs,
    required this.ratePpb,
    required this.localPtpTimeNs,
    required this.syncCount,
    required this.followUpCount,
    required this.delayReqCount,
    required this.delayRespCount,
    required this.announceCount,
    required this.announce,
    required this.timestampMode,
  });

  final String? state;
  final int? statusCode;
  final bool? detected;
  final bool? sampleValid;
  final bool? masterValid;
  final bool? gmValid;
  final bool? observedBest;
  final bool? offsetValid;
  final bool? delayValid;
  final bool? rateValid;
  final bool? ptpTimeValid;
  final bool? announceValid;
  final String? localId;
  final String? masterId;
  final String? gmId;
  final int? masterPortNumber;
  final int? domain;
  final int? transportSpecific;
  final String? profile;
  final int? lastRxAgeMs;
  final num? offsetNs;
  final num? pathDelayNs;
  final num? ratePpb;
  final BigInt? localPtpTimeNs;
  final int? syncCount;
  final int? followUpCount;
  final int? delayReqCount;
  final int? delayRespCount;
  final int? announceCount;
  final PtpAnnounce? announce;
  final String? timestampMode;

  /// Reads `data.ptp`. Returns null when the report has no PTP snapshot.
  static PtpSnapshot? fromReport(EtherGallopReport? report) {
    final raw = report?.section('ptp');
    if (raw == null) return null;
    return PtpSnapshot.fromMap(raw);
  }

  /// Reads a PTP object. Invalid or missing fields stay unavailable.
  factory PtpSnapshot.fromMap(Map<String, dynamic> raw) {
    final announceValid = _boolean(raw['announceValid']);
    final masterValid = _boolean(raw['masterValid']);
    final gmValid = _boolean(raw['gmValid']);
    final offsetValid = _boolean(raw['offsetValid']);
    final delayValid = _boolean(raw['delayValid']);
    final rateValid = _boolean(raw['rateValid']);
    final ptpTimeValid = _boolean(raw['ptpTimeValid']);
    final announceRaw = raw['announce'];
    return PtpSnapshot(
      state: _string(raw['state']),
      statusCode: _integer(raw['statusCode']),
      detected: _boolean(raw['detected']),
      sampleValid: _boolean(raw['sampleValid']),
      masterValid: masterValid,
      gmValid: gmValid,
      observedBest: _boolean(raw['observedBest']),
      offsetValid: offsetValid,
      delayValid: delayValid,
      rateValid: rateValid,
      ptpTimeValid: ptpTimeValid,
      announceValid: announceValid,
      localId: _id(raw['localId']),
      masterId: masterValid == true ? _id(raw['masterId']) : null,
      gmId: gmValid == true ? _id(raw['gmId']) : null,
      masterPortNumber: _integer(raw['masterPortNumber']),
      domain: _integer(raw['domain']),
      transportSpecific: _integer(raw['transportSpecific']),
      profile: _string(raw['profile']),
      lastRxAgeMs: _integer(raw['lastRxAgeMs']),
      offsetNs: offsetValid == true ? _number(raw['offsetNs']) : null,
      pathDelayNs: delayValid == true ? _number(raw['pathDelayNs']) : null,
      ratePpb: rateValid == true ? _number(raw['ratePpb']) : null,
      localPtpTimeNs: ptpTimeValid == true
          ? _decimalBigInt(raw['localPtpTimeNs'])
          : null,
      syncCount: _integer(raw['syncCount']),
      followUpCount: _integer(raw['followUpCount']),
      delayReqCount: _integer(raw['delayReqCount']),
      delayRespCount: _integer(raw['delayRespCount']),
      announceCount: _integer(raw['announceCount']),
      announce: announceValid == true && announceRaw is Map<String, dynamic>
          ? PtpAnnounce.fromMap(announceRaw)
          : null,
      timestampMode: _string(raw['timestampMode']),
    );
  }

  static String? _string(dynamic value) => value is String ? value : null;
  static bool? _boolean(dynamic value) => value is bool ? value : null;
  static int? _integer(dynamic value) => value is int ? value : null;
  static num? _number(dynamic value) => value is num ? value : null;
  static BigInt? _decimalBigInt(dynamic value) {
    if (value is! String || !RegExp(r'^-?[0-9]+$').hasMatch(value)) return null;
    return BigInt.tryParse(value);
  }

  static String? _id(dynamic value) =>
      value is String && RegExp(r'^[0-9a-f]{16}$').hasMatch(value)
      ? value
      : null;
}

/// Holds the Announce dataset selected by the device.
class PtpAnnounce {
  const PtpAnnounce({
    required this.priority1,
    required this.priority2,
    required this.clockClass,
    required this.clockAccuracy,
    required this.offsetScaledLogVariance,
    required this.stepsRemoved,
    required this.utcOffset,
    required this.timeTraceable,
    required this.frequencyTraceable,
    required this.ptpTimescale,
  });

  final int? priority1;
  final int? priority2;
  final int? clockClass;
  final int? clockAccuracy;
  final int? offsetScaledLogVariance;
  final int? stepsRemoved;
  final int? utcOffset;
  final bool? timeTraceable;
  final bool? frequencyTraceable;
  final bool? ptpTimescale;

  factory PtpAnnounce.fromMap(Map<String, dynamic> raw) => PtpAnnounce(
    priority1: _integer(raw['priority1']),
    priority2: _integer(raw['priority2']),
    clockClass: _integer(raw['clockClass']),
    clockAccuracy: _integer(raw['clockAccuracy']),
    offsetScaledLogVariance: _integer(raw['offsetScaledLogVariance']),
    stepsRemoved: _integer(raw['stepsRemoved']),
    utcOffset: _integer(raw['utcOffset']),
    timeTraceable: _bool(raw['timeTraceable']),
    frequencyTraceable: _bool(raw['frequencyTraceable']),
    ptpTimescale: _bool(raw['ptpTimescale']),
  );

  static int? _integer(dynamic value) => value is int ? value : null;
  static bool? _bool(dynamic value) => value is bool ? value : null;
}
