import 'package:flutter_test/flutter_test.dart';

import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/domain/ptp.dart';

void main() {
  test('parses PTP time as BigInt and honors each validity flag', () {
    final snapshot = PtpSnapshot.fromReport(
      EtherGallopReport(revision: 1, data: {'ptp': _sample()}),
    )!;

    expect(snapshot.localPtpTimeNs, BigInt.parse('1790000000123456789'));
    expect(snapshot.masterId, 'aabbccfffe667788');
    expect(snapshot.gmId, 'aabbccfffe667788');
    expect(snapshot.offsetNs, 2300);
    expect(snapshot.pathDelayNs, 84000);
    expect(snapshot.ratePpb, isNull);
    expect(snapshot.announce?.ptpTimescale, isTrue);
  });

  test('hides fields when their validity flag is false', () {
    final raw = _sample()
      ..['masterValid'] = false
      ..['gmValid'] = false
      ..['offsetValid'] = false
      ..['delayValid'] = false
      ..['ptpTimeValid'] = false
      ..['announceValid'] = false;
    final snapshot = PtpSnapshot.fromMap(raw);

    expect(snapshot.masterId, isNull);
    expect(snapshot.gmId, isNull);
    expect(snapshot.offsetNs, isNull);
    expect(snapshot.pathDelayNs, isNull);
    expect(snapshot.localPtpTimeNs, isNull);
    expect(snapshot.announce, isNull);
  });

  test('rejects malformed decimal time and invalid identities', () {
    final raw = _sample()
      ..['localPtpTimeNs'] = '1790000000.1'
      ..['masterId'] = 'AABBCCFFFE667788';
    final snapshot = PtpSnapshot.fromMap(raw);
    expect(snapshot.localPtpTimeNs, isNull);
    expect(snapshot.masterId, isNull);
  });

  test('distinguishes a missing PTP section from an empty snapshot', () {
    expect(
      PtpSnapshot.fromReport(EtherGallopReport(revision: 1, data: {})),
      isNull,
    );
    expect(PtpSnapshot.fromMap({}).state, isNull);
  });
}

Map<String, dynamic> _sample() => {
  'state': 'estimating',
  'statusCode': 0,
  'detected': true,
  'sampleValid': true,
  'masterValid': true,
  'gmValid': true,
  'observedBest': true,
  'offsetValid': true,
  'delayValid': true,
  'rateValid': false,
  'ptpTimeValid': true,
  'announceValid': true,
  'localId': '001122fffe334455',
  'masterId': 'aabbccfffe667788',
  'gmId': 'aabbccfffe667788',
  'masterPortNumber': 1,
  'domain': 0,
  'transportSpecific': 0,
  'profile': 'default',
  'lastRxAgeMs': 120,
  'offsetNs': 2300,
  'pathDelayNs': 84000,
  'ratePpb': null,
  'localPtpTimeNs': '1790000000123456789',
  'syncCount': 40,
  'followUpCount': 40,
  'delayReqCount': 8,
  'delayRespCount': 8,
  'announceCount': 3,
  'announce': {
    'priority1': 128,
    'priority2': 128,
    'clockClass': 248,
    'clockAccuracy': 254,
    'offsetScaledLogVariance': 65535,
    'stepsRemoved': 0,
    'utcOffset': 37,
    'timeTraceable': false,
    'frequencyTraceable': false,
    'ptpTimescale': true,
  },
  'timestampMode': 'software/receive-task',
};
