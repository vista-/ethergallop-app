import 'dart:async';

import '../../domain/ethergallop_report.dart';
import '../../domain/tester_identity.dart';
import 'generated/report.pb.dart';
import 'report_transfer.dart';

/// One subscription. Only complete, context-matched replacements reach consumers.
class ReportSession {
  ReportSession({
    required int maxValueLength,
    required this.refresh,
    required this.publish,
  }) : _transfer = ReportTransfer(maxValueLength);
  final Future<void> Function(int) refresh;
  final void Function(EtherGallopReport) publish;
  final ReportTransfer _transfer;
  final _sections = <int, Section>{};
  final _accepted = <int, int>{};
  final _timers = <int, Timer>{};
  final _retries = <int, int>{};
  final _unavailable = <int>{};
  final _awaitingChange = <int>{};
  final _queued = <int>{};
  bool _closed = false;
  bool _sending = false;

  void expectMissing() {
    for (var id = 1; id <= 8; id++) {
      if (!_sections.containsKey(id)) expectUpdate(id);
    }
  }

  void expectAll() {
    for (var id = 1; id <= 8; id++) {
      expectUpdate(id);
    }
  }

  void expectUpdate(int id, {bool changed = false}) {
    if (changed) _awaitingChange.add(id);
    _retries.remove(id);
    _watch(id);
  }

  void cancelExpectation(int id) {
    if (!_awaitingChange.remove(id)) return;
    _timers.remove(id)?.cancel();
    _queued.remove(id);
    _retries.remove(id);
    if (_transfer.hasPending(id)) {
      _watch(id);
    } else if (_sections[id] case final section? when _inProgress(section)) {
      _watch(id, progress: true);
    }
  }

  void _watch(int id, {bool progress = false}) {
    if (_closed) return;
    _timers.remove(id)?.cancel();
    _timers[id] = Timer(
      Duration(seconds: progress ? 10 : 4),
      () => _recover(id),
    );
  }

  void _recover(int id) {
    if (_closed ||
        _queued.contains(id) ||
        (_unavailable.contains(id) && !_timers.containsKey(id))) {
      return;
    }
    _transfer.discard(id);
    _timers.remove(id)?.cancel();
    final attempts = _retries[id] ?? 0;
    if (attempts >= 2) {
      _unavailable.add(id);
      _awaitingChange.remove(id);
      _sections.remove(id);
      if (id == 1) {
        _invalidate([3, 4, 5, 6, 7, 8], unavailable: true);
      }
      _emit();
      return;
    }
    _retries[id] = attempts + 1;
    _queued.add(id);
    if (!_sending) unawaited(_drain());
  }

  Future<void> _drain() async {
    _sending = true;
    while (!_closed && _queued.isNotEmpty) {
      final id = _queued.first;
      _queued.remove(id);
      _watch(id);
      try {
        await refresh(id).timeout(const Duration(seconds: 4));
      } catch (_) {
        // The same deadline covers failed writes and lost responses.
      }
    }
    _sending = false;
  }

  void receive(List<int> frame) {
    if (_closed) return;
    final id = frame.length > 1 ? frame[1] : 0;

    final ({int id, int revision, Section value})? update;
    try {
      update = _transfer.add(frame);
    } on Exception {
      if (id >= 1 && id <= 8) {
        _recover(id);
      } else {
        for (var n = 1; n <= 8; n++) {
          _recover(n);
        }
      }
      return;
    }
    if (update == null) {
      if (_transfer.hasPending(id) && !_timers.containsKey(id)) _watch(id);
      return;
    }
    final section = update.value;
    final same = _accepted[id] == update.revision;
    final previous = _sections[id];
    if (same && previous != null && previous != section) {
      _recover(id);
      return;
    }
    if (!section.clear_9 && !_valid(id, section)) {
      if (id > 2 && !_unavailable.contains(id)) _recover(1);
      _recover(id);
      return;
    }
    if (same && previous != null) {
      // A repeated snapshot satisfies a read, never a new command or progress.
      if (_awaitingChange.contains(id) || _inProgress(section)) return;
      _timers.remove(id)?.cancel();
      _queued.remove(id);
      _retries.remove(id);
      return;
    }
    if (id == 1) _applyConnection(section.connection);
    _accepted[id] = update.revision;
    _sections[id] = section;
    _unavailable.remove(id);
    _awaitingChange.remove(id);
    _timers.remove(id)?.cancel();
    _retries.remove(id);
    _queued.remove(id);
    if (_inProgress(section)) _watch(id, progress: true);
    _emit();
  }

  bool _inProgress(Section s) =>
      s.ipv4.state == Family_State.PENDING ||
      s.ipv6.state == Family_State.PENDING ||
      s.route.active ||
      (s.hasPtp() && s.ptp.sampleValid);

  void _invalidate(List<int> ids, {bool unavailable = false}) {
    for (final id in ids) {
      _sections.remove(id);
      _transfer.discard(id);
      _queued.remove(id);
      _awaitingChange.remove(id);
      if (unavailable) {
        _timers.remove(id)?.cancel();
        _unavailable.add(id);
      } else {
        expectUpdate(id);
      }
    }
  }

  void _applyConnection(Connection next) {
    final prev = _sections[1]?.connection;
    if (prev == null) {
      if (_unavailable.contains(1)) _invalidate([3, 4, 5, 6, 7, 8]);
      return;
    }
    final changed = prev.linkId != next.linkId;
    if (changed) _invalidate([6, 7]);
    if (changed || prev.ipv4.addressId != next.ipv4.addressId) {
      _invalidate([3, 5, if (changed || _sections[8]?.ptp.linkId == 0) 8]);
    }
    if (changed || prev.ipv6.addressId != next.ipv6.addressId) _invalidate([4]);
  }

  bool _valid(int id, Section s) {
    final c = _sections[1]?.connection;
    if (id == 1) {
      final v = s.connection;
      return v.linkUp == (v.linkId != 0) &&
          (!v.linkUp || v.enabled) &&
          (v.linkUp || (v.ipv4.addressId == 0 && v.ipv6.addressId == 0)) &&
          v.ipv4.hasDhcp() == (v.ipv4.addressId != 0) &&
          v.ipv6.prefixLength <= 128 &&
          v.ipv6.linkLocalPrefixLength <= 128;
    }
    if (id == 2) {
      final identity = s.identity;
      final mac = identity.ethernetMac;
      return (mac.isEmpty || mac.length == 6) &&
          validTesterName(identity.deviceName) &&
          (DiagnosticTarget.values.every((t) => t.value(identity).isEmpty) ||
              DiagnosticTarget.values.every((t) => t.valid(t.value(identity))));
    }
    if (c == null) return false;
    final v4 = c.ipv4.addressId;
    switch (id) {
      case 3:
      case 4:
        final ipv4 = id == 3;
        final f = ipv4 ? s.ipv4 : s.ipv6;
        final previous = ipv4 ? _sections[3]?.ipv4 : _sections[4]?.ipv6;
        if (f.addressId != (ipv4 ? v4 : c.ipv6.addressId)) return false;
        if (previous != null &&
            previous.runId != 0 &&
            f.runId != previous.runId &&
            (f.runId == 0 || !newer(f.runId, previous.runId))) {
          return false;
        }
        return _validFamily(f, ipv4);
      case 5:
        return v4 != 0 &&
            s.options.addressId == v4 &&
            s.options.rawOptions.every(
              (o) => o.originalLength >= o.value.length,
            );
      case 6:
        return c.linkUp && s.lldp.linkId == c.linkId;
      case 7:
        final r = s.route;
        final prior = _sections[7]?.hasRoute() == true
            ? _sections[7]!.route.runId
            : null;
        return r.linkId == c.linkId &&
            r.runId != 0 &&
            (prior == null || r.runId == prior || newer(r.runId, prior));
      case 8:
        final p = s.ptp;
        final matchesContext = p.linkId != 0
            ? p.addressId == 0 && p.linkId == c.linkId
            : v4 != 0 && p.addressId == v4;
        return matchesContext &&
            p.localId.length == 8 &&
            (!p.hasMasterId() || p.masterId.length == 8) &&
            (!p.hasGmId() || p.gmId.length == 8);
      default:
        return false;
    }
  }

  void _emit() {
    publish(
      EtherGallopReport(
        connection: _sections[1]?.connection,
        identity: _sections[2]?.identity,
        ipv4: _sections[3]?.ipv4,
        ipv6: _sections[4]?.ipv6,
        options: _sections[5]?.clear_9 == true ? null : _sections[5]?.options,
        lldp: _sections[6]?.clear_9 == true ? null : _sections[6]?.lldp,
        route: _sections[7]?.clear_9 == true ? null : _sections[7]?.route,
        ptp: _sections[8]?.clear_9 == true ? null : _sections[8]?.ptp,
        unavailable: Set.unmodifiable(_unavailable),
      ),
    );
  }

  void dispose() {
    _closed = true;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _queued.clear();
  }
}

bool _validFamily(Family f, bool ipv4) {
  if (f.hasStartedMs() != (f.runId != 0)) return false;
  if (f.pingTarget.isNotEmpty || f.dnsTcpHost.isNotEmpty) {
    final direct = ipv4 ? DiagnosticTarget.ipv4 : DiagnosticTarget.ipv6;
    if (f.runId == 0 ||
        !direct.valid(f.pingTarget) ||
        !DiagnosticTarget.host.valid(f.dnsTcpHost)) {
      return false;
    }
  }
  if (f.addressId == 0) {
    return f.state == Family_State.NOT_APPLICABLE &&
        f.runId == 0 &&
        !(f.hasPingGateway() ||
            f.hasPing1111() ||
            f.hasPingGoogle() ||
            f.hasTcpGoogle80() ||
            f.hasExternalIp() ||
            f.hasPmtud() ||
            f.hasStun() ||
            f.hasCaptivePortal());
  }
  if (f.hasStun() != ipv4 || f.hasCaptivePortal() != ipv4) return false;
  final states = [
    f.pingGateway.state,
    f.ping1111.state,
    f.pingGoogle.state,
    f.tcpGoogle80.state,
    f.externalIp.state,
    f.pmtud.state,
    if (ipv4) ...[f.stun.state, f.captivePortal.state],
  ];
  if (states.contains(TestState.TEST_UNSPECIFIED)) return false;
  if (ipv4 &&
      f.captivePortal.hasVerdict() !=
          (f.captivePortal.state == TestState.DONE)) {
    return false;
  }
  if (f.state == Family_State.COMPLETE) {
    return f.runId != 0 &&
        !states.contains(TestState.WAITING) &&
        !states.contains(TestState.RUNNING);
  }
  return f.state == Family_State.PENDING &&
      (f.runId != 0 || states.every((s) => s == TestState.WAITING));
}
