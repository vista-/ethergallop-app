import 'package:flutter/services.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/features/sharing/share_export.dart';
import 'package:ethergallop/features/sharing/share_report.dart';

/// Describes one action in the share sheet.
enum ShareAction { markdown, pdf, pcap }

/// Builds report titles and runs the selected share action.
class ShareController {
  /// Creates a share controller for [client] and the current route report.
  ShareController({required this.client, required this.routeReport});

  /// Client that supplies the current report and capture records.
  final EtherGallopClient client;

  /// Reads the latest route probe report text.
  final String Function() routeReport;

  /// Builds a title and adds a timestamp and available LLDP details.
  String reportTitle(String tab, String requestedName, {DateTime? at}) {
    final lldp = client.report?.section('lldp');
    final remote = lldp?['systemName'];
    final port = lldp?['portDescription'] ?? lldp?['portId'];
    final base = requestedName.isEmpty ? tab : requestedName;
    final suffix =
        remote is String &&
            remote.isNotEmpty &&
            port is String &&
            port.isNotEmpty
        ? '-$remote:$port'
        : '';
    final date = at ?? DateTime.now();
    final daytime =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}-${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}';
    return '$base$suffix-$daytime';
  }

  /// Builds Markdown for the selected feature tab.
  String markdown({required int tabIndex, required String title}) {
    final routeText = routeReport();
    return switch (tabIndex) {
      0 => statusMarkdown(
        title: title,
        report: client.report,
        status: client.status,
        deviceName: client.deviceName,
      ),
      1 =>
        '# $title\n\n${routeText.isEmpty ? 'No route probe results.' : '```text\n$routeText\n```'}',
      2 => captureMarkdown(title: title, records: client.captureRecords),
      _ => ptpMarkdown(title: title, report: client.report),
    };
  }

  /// Runs [action]. Returns true when it copies Markdown to the clipboard.
  Future<bool> performAction({
    required ShareAction action,
    required int tabIndex,
    required String title,
    required Rect Function() sharePositionOrigin,
  }) async {
    if (action == ShareAction.pcap) {
      if (tabIndex != 2) {
        throw StateError('PCAP export is available on Capture only.');
      }
      await sharePcap(
        title: title,
        records: client.captureRecords,
        sharePositionOrigin: sharePositionOrigin(),
      );
      return false;
    }
    final body = markdown(tabIndex: tabIndex, title: title);
    if (action == ShareAction.markdown) {
      await Clipboard.setData(ClipboardData(text: body));
      return true;
    }
    await sharePdf(
      title: title,
      body: body,
      sharePositionOrigin: sharePositionOrigin(),
    );
    return false;
  }
}
