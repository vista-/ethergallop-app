import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/dashboard_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client extends EtherGallopClient {
  DeviceStatus currentStatus = DeviceStatus.connected;
  EtherGallopReport? reportValue;
  bool acceptsLinkCommand = true;

  @override
  bool get connectivityActionBusy => false;
  @override
  bool get diagnosticsRequested => false;

  @override
  Future<bool> setLinkEnabled(bool enabled) async => acceptsLinkCommand;

  @override
  DeviceStatus get status => currentStatus;

  @override
  String? get errorMessage => null;

  @override
  EtherGallopReport? get report => reportValue;

  void publish(EtherGallopReport? report) {
    reportValue = report;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('capture notifications and route changes do not rebuild Status', (
    tester,
  ) async {
    final client = _Client();
    final controller = DashboardController(client);
    addTearDown(controller.dispose);
    var updates = 0;
    controller.addListener(() => updates++);
    client.notifyListeners();
    client.publish(EtherGallopReport(route: pb.Route(runId: 1)));
    expect(updates, 0);
    client.publish(EtherGallopReport(connection: pb.Connection(enabled: true)));
    expect(updates, 1);
  });

  testWidgets('link enable clears progress on rejection or no carrier', (
    tester,
  ) async {
    final client = _Client()
      ..reportValue = EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
      );
    final controller = DashboardController(client);
    addTearDown(controller.dispose);

    client.acceptsLinkCommand = false;
    await controller.setLinkEnabled(true);
    expect(controller.pending, isFalse);

    client.acceptsLinkCommand = true;
    await controller.setLinkEnabled(true);
    expect(controller.pending, isTrue);
    expect(controller.waitingForCarrier, isTrue);
    client.publish(EtherGallopReport(connection: pb.Connection(enabled: true)));
    expect(controller.pending, isFalse);
    expect(controller.waitingForCarrier, isFalse);
    await tester.pump(const Duration(seconds: 8));
    expect(controller.pending, isFalse);
    expect(controller.waitingForCarrier, isFalse);
  });

  testWidgets('progress times out and clears when DHCP becomes valid', (
    tester,
  ) async {
    final client = _Client();
    final controller = DashboardController(client);
    addTearDown(controller.dispose);

    expect(controller.pending, isTrue);
    await tester.pump(const Duration(seconds: 8));
    expect(controller.pending, isFalse);

    client.publish(
      EtherGallopReport(
        connection: pb.Connection(enabled: false, linkUp: false, linkId: 0),
      ),
    );
    expect(controller.pending, isFalse);
    client.publish(
      EtherGallopReport(
        connection: pb.Connection(enabled: true, linkUp: true, linkId: 1),
      ),
    );
    expect(controller.pending, isTrue);

    client.publish(
      EtherGallopReport(
        connection: pb.Connection(
          enabled: true,
          linkUp: true,
          linkId: 1,
          ipv4: pb.Ipv4(addressId: 11, dhcp: pb.Lease()),
        ),
      ),
    );
    expect(controller.pending, isFalse);
    await tester.pump(const Duration(seconds: 8));
    expect(controller.pending, isFalse);
  });
}
