import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/live_status/live_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/reports.dart';

void main() {
  pb.Connection connection() => pb.Connection(
    enabled: true,
    linkUp: true,
    linkId: 1,
    ipv4: pb.Ipv4(addressId: 1, dhcp: pb.Lease(ip: '192.0.2.10')),
    ipv6: pb.Ipv6(addressId: 2, address: '2001:0db8:0:0:0:0:0:1'),
  );
  final link = connection();
  final v4 = completeFamily(1, 1);
  final v6 = completeFamily(2, 1, ipv6: true);

  Map<String, String> status({
    bool timeout = false,
    Set<int> unavailable = const {},
  }) => liveStatus(
    EtherGallopReport(
      connection: link,
      ipv4: v4,
      ipv6: v6,
      unavailable: unavailable,
    ),
    offlineUntil: null,
    dhcpTimedOut: timeout,
  );

  test('live addresses include only known CIDR prefixes', () {
    final c = connection()..ipv6.prefixLength = 0;
    for (final (mask, suffix) in [
      ('255.255.254.0', '/23'),
      ('255.255.255.255', '/32'),
      ('0.0.0.0', '/0'),
      ('255.0.255.0', ''),
      ('invalid', ''),
    ]) {
      c.ipv4.dhcp.netmask = mask;
      final snapshot = liveStatus(
        EtherGallopReport(connection: c),
        offlineUntil: null,
        dhcpTimedOut: false,
      );
      expect(snapshot['ipv4'], '192.0.2.10$suffix');
      expect(snapshot['ipv6'], '2001:db8::1/0');
    }
  });

  test('IPv4 replies decide overall light and never inherit previous address results', () {
    v4.pingGateway = pb.Probes(state: pb.TestState.FAILED);
    v6.pingGateway = pb.Probes(state: pb.TestState.DONE, sent: 1, received: 1);
    v4.ping1111 = pb.Probes(state: pb.TestState.DONE, sent: 4, received: 1);
    v6.ping1111 = pb.Probes(state: pb.TestState.FAILED);
    expect(status()['light'], 'ok');
    expect(status()['ipv4'], '192.0.2.10');
    expect(status()['ipv6'], '2001:db8::1');
    expect(status()['ping'], 'OK');
    expect(status()['ping6'], 'Failed');
    expect(status()['light6'], 'failed');
    expect(status(unavailable: {3})['light'], 'failed');
    v4.ping1111.received = 0;
    expect(status()['light'], 'failed');
    v4.ping1111.state = pb.TestState.SKIPPED;
    expect(status()['ping'], 'Skipped');
    v4.ping1111.state = pb.TestState.RUNNING;
    expect(status()['light'], 'waiting');
    v4.ping1111.state = pb.TestState.FAILED;
    expect(status()['light'], 'failed');
    link.ipv4.addressId++;
    expect(status()['ping'], 'Waiting');
    link.ipv4.dhcp.ip = '192.0.2.10\nInjected text';
    expect(status()['ipv4'], isEmpty);
    expect(status()['ping'], '—');
    expect(status()['dhcp'], 'Invalid');
    expect(status()['light'], 'failed');
  });

  test('each absent address hides only its own Internet ping', () {
    final c = connection()..clearIpv4();
    final ipv6 = completeFamily(2, 1, ipv6: true)
      ..ping1111 = pb.Probes(state: pb.TestState.DONE, sent: 2, received: 1);
    Map<String, String> snapshot() => liveStatus(
      EtherGallopReport(connection: c, ipv6: ipv6),
      offlineUntil: null,
      dhcpTimedOut: true,
    );
    expect(snapshot()['ping'], '—');
    expect(snapshot()['ping6'], 'OK');
    expect(snapshot()['light'], 'failed');
    c.ipv4 = connection().ipv4;
    c.clearIpv6();
    expect(snapshot()['ping'], 'Waiting');
    expect(snapshot()['ipv6'], isEmpty);
    expect(snapshot()['ping6'], '—');
  });

  test(
    'IPv6 does not stop DHCP timeout, late lease and link loss clear it',
    () {
      final c = connection()..clearIpv4();
      Map<String, String> snapshot(bool timeout) => liveStatus(
        EtherGallopReport(
          connection: c,
          ipv6: completeFamily(2, 1, ipv6: true),
        ),
        offlineUntil: null,
        dhcpTimedOut: timeout,
      );
      expect(snapshot(false)['dhcp'], 'Acquiring');
      expect(snapshot(true)['light'], 'failed');
      expect(snapshot(true)['dhcp'], 'Timed out');
      c.ipv4 = connection().ipv4;
      expect(snapshot(true)['dhcp'], 'OK');
      c.linkUp = false;
      expect(snapshot(false)['link'], 'Down');
      expect(snapshot(false)['ipv6'], isEmpty);
      c.enabled = false;
      expect(snapshot(false)['light'], 'idle');
    },
  );

  test(
    'unavailable report differs from connection setup and tester offline',
    () {
      expect(
        liveStatus(null, offlineUntil: null, dhcpTimedOut: false)['link'],
        'Checking',
      );
      expect(
        liveStatus(
          const EtherGallopReport(unavailable: {1}),
          offlineUntil: null,
          dhcpTimedOut: false,
        )['light'],
        'failed',
      );
      final offline = liveStatus(
        null,
        offlineUntil: DateTime.fromMillisecondsSinceEpoch(100),
        dhcpTimedOut: false,
      );
      expect(offline['until'], '100');
      expect(offline['link'], 'Offline');
      expect(offline['light'], 'waiting');
    },
  );
}
