import 'package:ethergallop/data/ble/generated/report.pb.dart' as pb;

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/app/main.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';

import 'fixtures/fake_tester_client.dart';

void main() {
  testWidgets('expandable panel title margin toggles without moving title', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    final title = find.text('Connectivity');
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.text('No DHCPv4 lease available.'), findsNothing);
    final titleTop = tester.getTopLeft(title).dy;
    final titleCenterX = tester.getCenter(title).dx;
    await tester.tapAt(Offset(titleCenterX, titleTop - 8));
    await tester.pumpAndSettle();

    expect(find.text('IPv4'), findsOneWidget);
    expect(tester.getTopLeft(title).dy, titleTop);

    final chevron = find.byIcon(CupertinoIcons.chevron_up).first;
    await tester.tapAt(tester.getCenter(chevron));
    await tester.pumpAndSettle();
    expect(find.text('IPv4'), findsOneWidget);
    expect(find.text('No DHCPv4 lease available.'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('shows a friendly disconnected state and message', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.disconnected
      ..currentDeviceName = 'EtherGallop'
      ..currentErrorMessage =
          'Connection to EtherGallop timed out. Keep the tester nearby and powered on, then try again.';

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('Disconnected from EtherGallop'), findsOneWidget);
    expect(
      find.text(
        'Connection to EtherGallop timed out. Keep the tester nearby and powered on, then try again.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Exception'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows automatic reconnect status and retry cadence', (
    tester,
  ) async {
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.reconnecting
      ..currentDeviceName = 'EtherGallop';

    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );

    expect(find.text('Reconnecting to EtherGallop'), findsOneWidget);
    expect(find.text('Retrying for up to 30 minutes.'), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('share button copies a named Status report with LLDP title', (
    tester,
  ) async {
    String? clipboardText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = FakeTesterClient()
      ..currentStatus = DeviceStatus.connected
      ..currentReport = EtherGallopReport(
        connection: pb.Connection(enabled: true, linkUp: true, linkId: 1),
        lldp: pb.Neighbor(
          systemName: 'switch-a'.codeUnits,
          portDescription: 'Gi1/0/1'.codeUnits,
        ),
      );
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: client),
    );
    final shareButton = find.bySemanticsLabel('Share report');
    expect(shareButton, findsOneWidget);
    final tabBar = tester.widget<CNTabBar>(find.byType(CNTabBar));
    expect(tabBar.split, isTrue);
    expect(tabBar.rightCount, 1);
    expect(tabBar.items, hasLength(5));
    expect(tabBar.items.take(4).map((item) => item.label), [
      'Status',
      'Route',
      'Capture',
      'PTP',
    ]);
    final shareItem = tabBar.items.last;
    expect(shareItem.label, isNull);
    expect(shareItem.semanticLabel, 'Share report');
    expect(shareItem.icon?.name, 'square.and.arrow.up');
    expect(find.text('Share'), findsNothing);
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).last, 'Field test');
    await tester.tap(find.text('Copy as Markdown'));
    await tester.pumpAndSettle();
    expect(clipboardText, contains('# Field test-switch-a:Gi1/0/1-'));
    expect(clipboardText, contains('## LLDP neighbor'));
  });

  testWidgets('PCAP share action appears only on Capture', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    final shareButton = find.bySemanticsLabel('Share report');
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    expect(find.text('Share as PCAP'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Capture'));
    await tester.pumpAndSettle();
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    expect(find.text('Share as PCAP'), findsOneWidget);
  });

  testWidgets('share sheet leaves Route controls mounted after dismissal', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(444, 900);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(
      MyApp(platform: TargetPlatform.iOS, client: FakeTesterClient()),
    );

    final bar = tester.getRect(find.byType(CNTabBar));
    expect(bar.left, 21);
    expect(bar.right, 423);
    expect(bar.bottom, 900);
    final tabBar = tester.widget<CNTabBar>(find.byType(CNTabBar));
    expect(tabBar.iconSize, 18);
    expect(tabBar.labelFontSize, 10);
    expect(tabBar.split, isTrue);
    expect(tabBar.rightCount, 1);

    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();
    expect(find.text('Start MTR'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Share report'));
    await tester.pumpAndSettle();
    expect(find.text('Share report'), findsOneWidget);
    expect(find.text('Start MTR'), findsOneWidget);
    expect(find.text('Start continuous ping'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Start MTR'), findsOneWidget);
    expect(find.text('Start continuous ping'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
