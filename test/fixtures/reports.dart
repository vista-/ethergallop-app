import 'package:ethergallop/data/ble/generated/report.pb.dart';
import 'package:fixnum/fixnum.dart';

Family completeFamily(int address, int run, {bool ipv6 = false}) {
  Probes ping() => Probes(
    state: TestState.DONE,
    sent: 3,
    received: 3,
    rttAvgMs: 5,
    rttMinMs: 4,
    rttMaxMs: 6,
    jitterMs: 1,
  );
  return Family(
    addressId: address,
    runId: run,
    startedMs: Int64(100),
    state: Family_State.COMPLETE,
    pingGateway: ping(),
    ping1111: ping(),
    pingGoogle: ping(),
    tcpGoogle80: Tcp(state: TestState.DONE, ok: true, port: 80, connectMs: 12),
    externalIp: ExternalIp(
      state: TestState.DONE,
      address: (ipv6 ? '2001:db8::1' : '192.0.2.1').codeUnits,
    ),
    pmtud: PathMtu(state: TestState.DONE, pmtu: 1500),
    stun: ipv6 ? null : ping(),
    captivePortal: ipv6
        ? null
        : Portal(state: TestState.DONE, verdict: Portal_Verdict.NOT_DETECTED),
  );
}
