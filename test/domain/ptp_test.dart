import 'package:ethergallop/domain/ptp.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clock IDs preserve leading zero bytes and reject invalid lengths', () {
    expect(
      clockId([0, 17, 34, 255, 254, 51, 68, 85]),
      '00:11:22:ff:fe:33:44:55',
    );
    expect(clockId([0]), '—');
    expect(clockId([]), '—');
  });
  test('PTP preserves signed offset and exact anchor only while current', () {
    const raw = '1790000000123456789';
    final sample = Ptp(
      state: Ptp_State.ESTIMATING,
      sampleValid: true,
      offsetNs: Int64(-5),
    );
    expect(sample.anchor, isNull);
    sample.localPtpTimeNs = Int64.parseInt(raw);
    final decoded = Ptp.fromBuffer(sample.writeToBuffer());
    expect(decoded.anchor, BigInt.parse(raw));
    expect(decoded.offsetNs.toInt(), -5);
    decoded.sampleValid = false;
    expect(decoded.anchor, isNull);
    decoded
      ..sampleValid = true
      ..state = Ptp_State.STALE;
    expect(decoded.anchor, isNull);
  });
}
