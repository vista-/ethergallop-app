import '../data/ble/generated/report.pb.dart';
export '../data/ble/generated/report.pb.dart' show Ptp, Ptp_State;

String clockId(List<int> bytes) => bytes.length != 8
    ? '—'
    : bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(':');

extension PtpObservation on Ptp {
  String get contextLabel => linkId != 0 ? 'Ethernet (L2)' : 'IPv4';
  String get profile => transportSpecific == 0 ? 'default' : 'unsupported';
  bool get current =>
      sampleValid &&
      state != Ptp_State.ERROR &&
      state != Ptp_State.STALE &&
      state != Ptp_State.UNSPECIFIED;
  BigInt? get anchor => current && hasLocalPtpTimeNs()
      ? BigInt.from(localPtpTimeNs.toInt())
      : null;
}

/// Formats an estimated PTP time as a time of day with tenths of a second.
///
/// Add [elapsed] to the snapshot anchor. The result stays on the PTP
/// timescale and does not apply a UTC offset.
String formatPtpClock(BigInt? anchorNs, Duration elapsed) {
  if (anchorNs == null) return '—';
  final nowNs = anchorNs + BigInt.from(elapsed.inMicroseconds * 1000);
  final tenths = nowNs ~/ BigInt.from(100000000);
  final secondOfDay = ((tenths ~/ BigInt.from(10)) % BigInt.from(86400))
      .toInt();
  final hours = (secondOfDay ~/ 3600).toString().padLeft(2, '0');
  final minutes = ((secondOfDay % 3600) ~/ 60).toString().padLeft(2, '0');
  final seconds = (secondOfDay % 60).toString().padLeft(2, '0');
  final fraction = (tenths % BigInt.from(10)).toString();
  return '$hours:$minutes:$seconds.$fraction';
}
