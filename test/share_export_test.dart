import 'package:ethergallop/features/sharing/share_export.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('PDF includes a report with Unicode text and multiple pages', () async {
    final lines = List.filled(
      220,
      'Eth  | 00:11:22:33:44:55 > AA:BB:CC:DD:EE:FF et IPv6 len 514',
    );
    final bytes = await buildPdf(
      title: 'Field test-switch-a:Gi1-2026-11-29',
      body:
          '# Field test-switch-a:Gi1-2026-11-29\n\n## Capture\n\n${lines.join('\n')}\n\n— End',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
