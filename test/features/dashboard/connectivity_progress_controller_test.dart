import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/dashboard/connectivity_progress_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client extends EtherGallopClient {
  DeviceStatus currentStatus = DeviceStatus.connected;
  EtherGallopReport? reportValue;
  bool acceptsLinkCommand = true;

  @override
  bool get connectivityActionBusy => false;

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
  testWidgets('link enable clears progress on rejection or no carrier', (
    tester,
  ) async {
    final client = _Client()
      ..reportValue = const EtherGallopReport(
        revision: 1,
        data: {'linkUp': false, 'ipv4Configured': false},
      );
    final controller = ConnectivityProgressController(client);
    addTearDown(controller.dispose);

    client.acceptsLinkCommand = false;
    await controller.setLinkEnabled(true);
    expect(controller.pending, isFalse);

    client.acceptsLinkCommand = true;
    await controller.setLinkEnabled(true);
    expect(controller.pending, isTrue);
    expect(controller.waitingForCarrier, isTrue);
    await tester.pump(const Duration(seconds: 8));
    expect(controller.pending, isFalse);
    expect(controller.waitingForCarrier, isFalse);
  });

  testWidgets('progress times out and clears when DHCP becomes valid', (
    tester,
  ) async {
    final client = _Client();
    final controller = ConnectivityProgressController(client);
    addTearDown(controller.dispose);

    expect(controller.pending, isTrue);
    await tester.pump(const Duration(seconds: 8));
    expect(controller.pending, isFalse);

    client.publish(
      const EtherGallopReport(
        revision: 1,
        data: {'linkUp': false, 'ipv4Configured': false},
      ),
    );
    expect(controller.pending, isFalse);
    client.publish(
      const EtherGallopReport(
        revision: 2,
        data: {'linkUp': true, 'ipv4Configured': false},
      ),
    );
    expect(controller.pending, isTrue);

    client.publish(
      const EtherGallopReport(
        revision: 3,
        data: {
          'linkUp': true,
          'ipv4Configured': true,
          'dhcp': {'valid': true},
        },
      ),
    );
    expect(controller.pending, isFalse);
    await tester.pump(const Duration(seconds: 8));
    expect(controller.pending, isFalse);
  });
}
