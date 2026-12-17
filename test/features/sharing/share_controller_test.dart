import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/features/sharing/share_controller.dart';

class _Client extends EtherGallopClient {
  EtherGallopReport? reportValue;

  @override
  DeviceStatus get status => DeviceStatus.connected;

  @override
  String? get deviceName => 'Lab';

  @override
  String? get errorMessage => null;

  @override
  EtherGallopReport? get report => reportValue;

  @override
  List<CaptureRecord> get captureRecords => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('share title keeps name, LLDP suffix, and timestamp format', () {
    final client = _Client()
      ..reportValue = EtherGallopReport(
        lldp: pb.Neighbor(
          systemName: 'switch-a'.codeUnits,
          portDescription: 'Gi1/0/1'.codeUnits,
        ),
      );
    final controller = ShareController(client: client, routeReport: () => '');

    expect(
      controller.reportTitle(
        'Status',
        'Field test',
        at: DateTime(2026, 11, 29, 20, 30, 7),
      ),
      'Field test-switch-a:Gi1/0/1-2026-11-29-20:30:07',
    );
  });

  test('status report clears the VLAN name when a new neighbor omits it', () {
    final client = _Client()
      ..reportValue = EtherGallopReport(
        lldp: pb.Neighbor(vlanName: 'Office'.codeUnits),
      );
    final controller = ShareController(client: client, routeReport: () => '');
    String status() => controller.markdown(tabIndex: 0, title: 'Status');
    expect(status(), contains('VLAN name: Office'));
    client.reportValue = EtherGallopReport(lldp: pb.Neighbor(pvid: 10));
    expect(status(), contains('VLAN name: \n'));
  });

  test('route Markdown keeps the CLI text block and empty text', () {
    final controller = ShareController(
      client: _Client(),
      routeReport: () => '',
    );

    expect(
      controller.markdown(tabIndex: 1, title: 'Route'),
      '# Route\n\nNo route probe results.',
    );
    final withReport = ShareController(
      client: _Client(),
      routeReport: () => 'Ping to example.com\n64 bytes from example.com',
    );
    expect(
      withReport.markdown(tabIndex: 1, title: 'Field test'),
      '# Field test\n\n```text\n'
      'Ping to example.com\n64 bytes from example.com\n```',
    );
  });

  testWidgets('Markdown action copies the built report', (tester) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final controller = ShareController(
      client: _Client(),
      routeReport: () => '',
    );

    final copied = await controller.performAction(
      action: ShareAction.markdown,
      tabIndex: 1,
      title: 'Route',
      sharePositionOrigin: () => const Rect.fromLTWH(0, 0, 1, 1),
    );

    expect(copied, isTrue);
    expect(copiedText, '# Route\n\nNo route probe results.');
  });
}
