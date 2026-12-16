import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ethergallop/domain/ethergallop_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const json = '''
{"version":1,"revision":7,"data":{"linkUp":true,"ipv4Configured":true,"dhcp":null,"netdiag":null,"lldp":null}}
''';

  test('parses supported report envelope', () {
    final report = EtherGallopReport.fromBytes(utf8.encode(json));

    expect(report.revision, 7);
    expect(report.linkUp, isTrue);
    expect(report.ipv4Configured, isTrue);
    expect(report.section('dhcp'), isNull);
  });

  test('reads typed DHCP and route probe fields', () {
    final report = EtherGallopReport.fromBytes(
      utf8.encode(
        '{"version":1,"revision":7,"data":{'
        '"linkUp":true,"ipv4Configured":true,'
        '"dhcp":{"gateway":"192.0.2.1"},'
        '"routeProbe":{"active":true}}}',
      ),
    );

    expect(report.dhcpGateway, '192.0.2.1');
    expect(report.routeProbeActive, isTrue);
    expect(report.data['dhcp'], {'gateway': '192.0.2.1'});
  });

  test('ignores invalid typed section fields and keeps raw sections', () {
    final report = EtherGallopReport.fromBytes(
      utf8.encode(
        '{"version":1,"revision":7,"data":{'
        '"linkUp":true,"ipv4Configured":true,'
        '"dhcp":{"gateway":42},"routeProbe":{"active":"yes"}}}',
      ),
    );

    expect(report.dhcpGateway, isNull);
    expect(report.routeProbeActive, isFalse);
    expect(report.section('dhcp')?['gateway'], 42);
    expect(report.section('routeProbe')?['active'], 'yes');
  });

  test('rejects unknown schema versions', () {
    for (final version in ['3', '1.0']) {
      expect(
        () => EtherGallopReport.fromBytes(
          utf8.encode(json.replaceFirst('"version":1', '"version":$version')),
        ),
        throwsFormatException,
      );
    }
  });

  test('validates the unsigned 32-bit report revision', () {
    EtherGallopReport withRevision(int revision) => EtherGallopReport.fromBytes(
      utf8.encode(json.replaceFirst('"revision":7', '"revision":$revision')),
    );

    expect(withRevision(0xffffffff).revision, 0xffffffff);
    expect(() => withRevision(0x100000000), throwsFormatException);
    expect(() => withRevision(-1), throwsFormatException);
  });

  test('reads v2 connection and separate family diagnostics', () {
    final report = EtherGallopReport.fromBytes(
      utf8.encode('''
{"version":2,"revision":9,"data":{"connection":{"linkUp":true,"ipv4":{"configured":false,"dhcp":null},"ipv6":{"configured":true,"address":"2001:db8::2"}},"netdiag":{"uptimeS":42,"ipv4":{"state":"notApplicable"},"ipv6":{"state":"complete","unknown":7}},"extra":true}}
'''),
    );

    expect(report.version, 2);
    expect(report.linkUp, isTrue);
    expect(report.ipv4Configured, isFalse);
    expect(report.ipv6Configured, isTrue);
    expect(report.ipv4Dhcp, isNull);
    expect(report.ipv4Diagnostics?['state'], 'notApplicable');
    expect(report.ipv6Diagnostics?['unknown'], 7);
    expect(report.diagnosticsUptimeS, 42);
    expect(report.data['extra'], isTrue);
  });

  test('keeps v1 diagnostics and safely ignores malformed optional maps', () {
    final report = EtherGallopReport.fromBytes(
      utf8.encode(
        '{"version":1,"revision":1,"data":{"linkUp":true,"ipv4Configured":true,"dhcp":42,"netdiag":{"uptimeS":3,"state":"complete"}}}',
      ),
    );

    expect(report.ipv4Dhcp, isNull);
    expect(report.ipv4Diagnostics?['state'], 'complete');
    expect(report.ipv6Diagnostics, isNull);
    expect(report.diagnosticsUptimeS, 3);
  });

  test('rejects malformed v2 connection structure', () {
    expect(
      () => EtherGallopReport.fromBytes(
        utf8.encode(
          '{"version":2,"revision":1,"data":{"connection":{"linkUp":true,"ipv4":{},"ipv6":{}}}}',
        ),
      ),
      throwsFormatException,
    );
  });

  test('rejects impossible report descriptors', () {
    final descriptorBytes = Uint8List(12);
    ByteData.sublistView(descriptorBytes)
      ..setUint16(4, 0xffff, Endian.little)
      ..setUint16(6, 2, Endian.little)
      ..setUint32(8, 1, Endian.little);

    expect(
      () => ReportTransferDescriptor.parse(descriptorBytes),
      throwsFormatException,
    );
  });

  test('accepts stale report frames for requested chunk indices', () {
    final bytes = Uint8List(12);
    ByteData.sublistView(bytes)
      ..setUint32(0, 8, Endian.little)
      ..setUint16(4, 3, Endian.little)
      ..setUint16(6, 0, Endian.little);

    final frame = ReportChunkFrame.parse(bytes);

    expect(frame.isStale, isTrue);
    expect(frame.index, 3);
  });

  test('assembles chunks by index and verifies declared length', () {
    final reportBytes = utf8.encode(json.trim());
    final split = reportBytes.length ~/ 2;
    final descriptorBytes = Uint8List(12);
    final descriptorData = ByteData.sublistView(descriptorBytes)
      ..setUint32(0, 7, Endian.little)
      ..setUint16(4, 0xffff, Endian.little)
      ..setUint16(6, 2, Endian.little)
      ..setUint32(8, reportBytes.length, Endian.little);
    final descriptor = ReportTransferDescriptor.parse(descriptorBytes);

    expect(descriptorData.getUint16(4, Endian.little), 0xffff);
    final assembled = ReportProtocol.assemble(descriptor, [
      _frame(7, 1, 2, reportBytes.length, reportBytes.sublist(split)),
      _frame(7, 0, 2, reportBytes.length, reportBytes.sublist(0, split)),
    ]);

    expect(assembled.revision, 7);
    expect(ReportProtocol.chunkRequest(7, 1), [7, 0, 0, 0, 1, 0]);
  });

  test('rejects chunks from a different transfer', () {
    final reportBytes = utf8.encode(json.trim());
    final descriptorBytes = Uint8List(12);
    final descriptorData = ByteData.sublistView(descriptorBytes)
      ..setUint32(0, 7, Endian.little)
      ..setUint16(4, 0xffff, Endian.little)
      ..setUint16(6, 1, Endian.little)
      ..setUint32(8, reportBytes.length, Endian.little);
    final descriptor = ReportTransferDescriptor.parse(descriptorBytes);

    expect(
      () => ReportProtocol.assemble(descriptor, [
        _frame(8, 0, 1, reportBytes.length, reportBytes),
      ]),
      throwsFormatException,
    );
    expect(descriptorData.getUint32(0, Endian.little), 7);
  });

  test('retries a chunk request after its response times out', () async {
    final frames = StreamController<ReportChunkFrame>.broadcast(sync: true);
    addTearDown(frames.close);
    var attempts = 0;

    final request = ReportProtocol.requestChunk(
      frames: frames.stream,
      revision: 7,
      index: 0,
      timeout: const Duration(milliseconds: 10),
      maxRetries: 1,
      sendRequest: () async {
        attempts++;
        if (attempts == 2) {
          frames.add(_frame(7, 0, 1, 1, [42]));
        }
      },
    );

    final frame = await request;

    expect(frame.payload, [42]);
    expect(attempts, 2);
  });

  test('returns a chunk frame from a different report revision', () async {
    final frames = StreamController<ReportChunkFrame>.broadcast(sync: true);
    addTearDown(frames.close);

    final frameFuture = ReportProtocol.requestChunk(
      frames: frames.stream,
      revision: 9,
      index: 0,
      timeout: const Duration(milliseconds: 10),
      sendRequest: () async {
        frames.add(_frame(11, 0, 1, 1, [42]));
      },
    );

    final frame = await frameFuture;

    expect(frame.revision, 11);
  });

  test('stops after the configured number of chunk retries', () async {
    final frames = StreamController<ReportChunkFrame>.broadcast(sync: true);
    addTearDown(frames.close);
    var attempts = 0;

    await expectLater(
      ReportProtocol.requestChunk(
        frames: frames.stream,
        revision: 7,
        index: 2,
        timeout: const Duration(milliseconds: 1),
        maxRetries: 2,
        sendRequest: () async {
          attempts++;
        },
      ),
      throwsA(
        isA<TimeoutException>().having(
          (error) => error.message,
          'message',
          'Report chunk 2 timed out after 3 attempts.',
        ),
      ),
    );
    expect(attempts, 3);
  });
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
