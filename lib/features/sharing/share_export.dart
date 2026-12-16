import 'dart:ui' show Rect;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:ethergallop/domain/capture.dart';
import 'package:ethergallop/features/sharing/pcap_export.dart';

/// Shares capture records as a PCAP file named from [title].
///
/// [sharePositionOrigin] sets the popover anchor required by iPad.
Future<void> sharePcap({
  required String title,
  required List<CaptureRecord> records,
  required Rect sharePositionOrigin,
}) async {
  final bytes = buildPcap(records);
  final safeName = _safeFilename(title);
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: 'application/vnd.tcpdump.pcap',
          name: '$safeName.pcap',
        ),
      ],
      fileNameOverrides: ['$safeName.pcap'],
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

/// Builds and shares [body] as a PDF file named from [title].
///
/// [sharePositionOrigin] sets the popover anchor required by iPad.
Future<void> sharePdf({
  required String title,
  required String body,
  required Rect sharePositionOrigin,
}) async {
  final bytes = await buildPdf(title: title, body: body);
  final safeName = _safeFilename(title);
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: 'application/pdf',
          name: '$safeName.pdf',
        ),
      ],
      fileNameOverrides: ['$safeName.pdf'],
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

/// Builds a PDF with a title and plain-text body using the bundled mono font.
///
/// The body supports basic Markdown cleanup and wraps into 20-line text blocks.
Future<Uint8List> buildPdf({
  required String title,
  required String body,
}) async {
  final document = pw.Document();
  final font = pw.Font.ttf(
    await rootBundle.load('fonts/NotoSansMono-Regular.ttf'),
  );
  final lines = _plainText(body).trimLeft().split('\n');
  document.addPage(
    pw.MultiPage(
      maxPages: 1000,
      build: (context) => [
        pw.Header(
          level: 0,
          child: pw.Text(title, style: pw.TextStyle(font: font)),
        ),
        for (var start = 0; start < lines.length; start += 20)
          pw.Text(
            lines.skip(start).take(20).join('\n'),
            style: pw.TextStyle(font: font, fontSize: 8),
            softWrap: true,
          ),
      ],
    ),
  );
  return Uint8List.fromList(await document.save());
}

String _plainText(String text) {
  final lines = text.split('\n');
  if (lines.first.startsWith('# ')) lines.removeAt(0);
  var fenced = false;
  final content = <String>[];
  for (final line in lines) {
    if (line == '```text' || line == '```') {
      fenced = !fenced;
      continue;
    }
    content.add(
      fenced
          ? line
          : line
                .replaceFirst(RegExp(r'^#{1,6} '), '')
                .replaceAllMapped(
                  RegExp(r'\\([\\\[\]<>*_\x60|~])'),
                  (m) => m[1]!,
                ),
    );
  }
  return content.join('\n');
}

String _safeFilename(String value) => value
    .replaceAll(RegExp(r'[\\/*?"<>|\x00-\x1f]'), '-')
    .replaceAll(RegExp(r'\s+'), '-')
    .replaceAll(RegExp(r'-+'), '-')
    .replaceAll(RegExp(r'^[-.]+|[-.]+$'), '');
