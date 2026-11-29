import 'dart:convert';
import 'dart:typed_data';

import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:ethergallop/data/ble/report_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('restarts from a fresh descriptor after a stale chunk', () async {
    final bytes = utf8.encode(
      '{"version":1,"revision":2,"data":{"linkUp":true,"ipv4Configured":true}}',
    );
    var revision = 1;
    var latestReads = 0;
    final requestedRevisions = <int>[];
    final report = await ReportTransfer.download(
      _descriptor(1, bytes.length),
      staleRetries: 0,
      isCurrent: () => true,
      notificationsReady: () => true,
      sessionRevision: () => revision,
      readLatestDescriptor: () async {
        latestReads++;
        revision = 2;
        return _descriptor(2, bytes.length);
      },
      requestChunk: (requestedRevision, index) async {
        requestedRevisions.add(requestedRevision);
        return requestedRevision == 1
            ? _frame(1, 0, 0, 0, const [])
            : _frame(2, 0, 1, bytes.length, bytes);
      },
      trace: (_) {},
    );

    expect(report?.revision, 2);
    expect(requestedRevisions, [1, 2]);
    expect(latestReads, 1);
  });

  test('cancels assembly after the connection generation changes', () async {
    final bytes = utf8.encode(
      '{"version":1,"revision":3,"data":{"linkUp":true,"ipv4Configured":true}}',
    );
    var current = true;
    final report = await ReportTransfer.download(
      _descriptor(3, bytes.length),
      staleRetries: 0,
      isCurrent: () => current,
      notificationsReady: () => true,
      sessionRevision: () => 3,
      readLatestDescriptor: () async => null,
      requestChunk: (_, _) async {
        current = false;
        return _frame(3, 0, 1, bytes.length, bytes);
      },
      trace: (_) {},
    );

    expect(report, isNull);
  });

  test('requires report notifications before requesting a chunk', () async {
    var requested = false;
    await expectLater(
      ReportTransfer.download(
        _descriptor(4, 1),
        staleRetries: 0,
        isCurrent: () => true,
        notificationsReady: () => false,
        sessionRevision: () => 4,
        readLatestDescriptor: () async => null,
        requestChunk: (_, _) async {
          requested = true;
          return _frame(4, 0, 1, 1, [0]);
        },
        trace: (_) {},
      ),
      throwsA(isA<StateError>()),
    );
    expect(requested, isFalse);
  });
}

ReportTransferDescriptor _descriptor(int revision, int length) {
  final bytes = Uint8List(12);
  ByteData.sublistView(bytes)
    ..setUint32(0, revision, Endian.little)
    ..setUint16(4, 0xffff, Endian.little)
    ..setUint16(6, 1, Endian.little)
    ..setUint32(8, length, Endian.little);
  return ReportTransferDescriptor.parse(bytes);
}

ReportChunkFrame _frame(
  int revision,
  int index,
  int count,
  int totalLength,
  List<int> payload,
) {
  final bytes = Uint8List(12 + payload.length);
  ByteData.sublistView(bytes)
    ..setUint32(0, revision, Endian.little)
    ..setUint16(4, index, Endian.little)
    ..setUint16(6, count, Endian.little)
    ..setUint32(8, totalLength, Endian.little);
  bytes.setRange(12, bytes.length, payload);
  return ReportChunkFrame.parse(bytes);
}
