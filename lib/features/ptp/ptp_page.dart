import 'dart:async';

import 'package:flutter/cupertino.dart';

import 'package:ethergallop/data/ble/ethergallop_ble_client.dart';
import 'package:ethergallop/domain/ptp.dart';
import 'package:ethergallop/features/dashboard/dashboard_common.dart';

/// Shows PTP observations from the tester. It does not control PTP.
class PtpPage extends StatefulWidget {
  /// Creates the PTP view for [client].
  const PtpPage({
    super.key,
    required this.client,
    this.isActive = false,
    this.elapsedSinceReport,
  });

  /// Client that supplies complete tester reports.
  final EtherGallopClient client;

  /// True while this page is the selected app tab.
  final bool isActive;

  /// Supplies a fixed elapsed time for deterministic previews and tests.
  final Duration Function()? elapsedSinceReport;

  @override
  State<PtpPage> createState() => _PtpPageState();
}

class _PtpPageState extends State<PtpPage> with WidgetsBindingObserver {
  Timer? _timer;
  Stopwatch? _elapsed;
  Stopwatch? _ageElapsed;
  BigInt? _clockBaseNs;
  BigInt? _frozenNs;
  BigInt? _lastValidSnapshotNs;
  int? _ageBaseMs;
  bool _clockRunning = false;
  Ptp? _snapshot;
  void _sync() {
    final next = widget.client.report?.ptp;
    if (identical(_snapshot, next)) return;
    if (next?.linkId != _snapshot?.linkId ||
        next?.addressId != _snapshot?.addressId) {
      _acceptSnapshot(null);
    }
    _snapshot = next;
    _acceptSnapshot(next);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
    widget.client.addListener(_onClientChanged);
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant PtpPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      oldWidget.client.removeListener(_onClientChanged);
      _snapshot = null;
      _acceptSnapshot(null);
      widget.client.addListener(_onClientChanged);
      _sync();
    }
    if (oldWidget.isActive != widget.isActive) _startTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _clockRunning) {
      setState(_stopClock);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    widget.client.removeListener(_onClientChanged);
    super.dispose();
  }

  void _onClientChanged() {
    if (identical(_snapshot, widget.client.report?.ptp)) return;
    setState(_sync);
  }

  void _acceptSnapshot(Ptp? snapshot) {
    if (snapshot == null) {
      _ageElapsed?.stop();
      _ageElapsed = null;
      _ageBaseMs = null;
      _clockBaseNs = null;
      _frozenNs = null;
      _lastValidSnapshotNs = null;
      _stopClock();
      return;
    }
    _ageBaseMs = snapshot.lastRxAgeMs;
    _ageElapsed = Stopwatch()..start();
    if (!snapshot.current || snapshot.anchor == null) {
      _stopClock();
      return;
    }
    final previousTime = _lastValidSnapshotNs;
    _lastValidSnapshotNs = snapshot.anchor;
    if (previousTime != null && snapshot.anchor == previousTime) {
      _stopClock();
      return;
    }
    _clockBaseNs = snapshot.anchor;
    _frozenNs = null;
    _elapsed = Stopwatch()..start();
    _clockRunning = true;
  }

  void _stopClock() {
    if (_clockRunning) _frozenNs = _currentPtpNs;
    _elapsed?.stop();
    _elapsed = null;
    _clockRunning = false;
  }

  void _startTimer() {
    _timer?.cancel();
    if (!widget.isActive) return;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted && (_clockRunning || _ageBaseMs != null)) setState(() {});
    });
  }

  BigInt? get _currentPtpNs {
    if (!_clockRunning) return _frozenNs;
    final base = _clockBaseNs;
    if (base == null) return null;
    final elapsed = widget.elapsedSinceReport?.call() ?? _elapsed?.elapsed;
    return base + BigInt.from((elapsed?.inMicroseconds ?? 0) * 1000);
  }

  String get _clockText {
    final value = _currentPtpNs;
    return formatPtpClock(value, Duration.zero);
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return SafeArea(
      top: true,
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _summaryPanel(context, snapshot),
                if (snapshot == null)
                  const SizedBox.shrink()
                else ...[
                  const SizedBox(height: 16),
                  _identityPanel(snapshot),
                  const SizedBox(height: 16),
                  _measurementPanel(snapshot),
                  const SizedBox(height: 16),
                  _announcePanel(snapshot),
                  const SizedBox(height: 16),
                  _counterPanel(snapshot),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryPanel(BuildContext context, Ptp? value) {
    if (value == null) {
      return const DashboardPanel(
        title: 'PTP observation',
        symbol: 'clock',
        child: Column(
          children: [
            _PtpClock(text: '—'),
            DashboardEmptyDetail(text: 'No PTP snapshot is available yet.'),
          ],
        ),
      );
    }
    final stale = value.state == Ptp_State.STALE;
    final error = value.state == Ptp_State.ERROR;
    final currentClock = _hasCurrentSample(value) && _clockRunning;
    final ageMs = _ageBaseMs == null
        ? null
        : _ageBaseMs! +
              (widget.elapsedSinceReport?.call().inMilliseconds ??
                  _ageElapsed?.elapsedMilliseconds ??
                  0);
    final age = ageMs == null ? '—' : '${(ageMs / 1000).toStringAsFixed(1)} s';
    final stateColor = error
        ? dashboardErrorColor(context)
        : stale
        ? dashboardWarningColor(context)
        : null;
    return DashboardPanel(
      title: 'PTP observation',
      symbol: 'clock',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _stateLabel(value),
            style: dashboardTitleTextStyle(context).copyWith(color: stateColor),
          ),
          const SizedBox(height: 8),
          _PtpClock(text: _clockText),
          Text(
            currentClock
                ? 'Estimated PTP timescale time'
                : 'Last PTP timescale estimate',
            textAlign: TextAlign.center,
            style: dashboardBodyTextStyle(context)
                .copyWith(color: dashboardMutedColor(context)),
          ),
          const SizedBox(height: 12),
          DashboardDataRow(label: 'Context', value: value.contextLabel),
          DashboardDataRow(
            label: 'Master detected',
            value: _text(value.detected),
          ),
          DashboardDataRow(label: 'Last receive age', value: age),
          if (value.state == Ptp_State.ERROR)
            DashboardDataRow(
              label: 'Status code',
              value: value.statusCode.toString(),
              valueColor: dashboardErrorColor(context),
            ),
          if (value.observedBest == true)
            DashboardEmptyDetail(
              text: 'Observed best candidate. This is a partial BMCA result.',
            ),
          if (value.state == Ptp_State.MASTER_OBSERVED &&
              value.observedBest != true)
            const DashboardEmptyDetail(
              text:
                  'A master was observed. This is not a protocol SLAVE state.',
            ),
          if (value.profile == 'unsupported')
            DashboardEmptyDetail(text: 'Unsupported PTP profile.'),
          const DashboardEmptyDetail(
            text: 'Software timestamps limit the accuracy of these estimates.',
          ),
          if (!_clockRunning && value.hasLocalPtpTimeNs())
            const DashboardEmptyDetail(
              text: 'Clock advance stopped. This is the last estimate.',
            ),
        ],
      ),
    );
  }

  Widget _identityPanel(Ptp value) => DashboardPanel(
    title: 'Observed clocks',
    symbol: 'network',
    child: Column(
      children: [
        DashboardDataRow(
          label: 'Local identity',
          keepValueTogether: true,
          value: clockId(value.localId),
        ),
        DashboardDataRow(
          label: 'Selected master',
          keepValueTogether: true,
          value: value.hasMasterId() ? clockId(value.masterId) : '—',
        ),
        DashboardDataRow(
          label: 'Master port',
          value: value.hasMasterId() ? value.masterPortNumber.toString() : '—',
        ),
        DashboardDataRow(
          label: 'Grandmaster',
          keepValueTogether: true,
          value: value.hasGmId() ? clockId(value.gmId) : '—',
        ),
        DashboardDataRow(label: 'Domain', value: value.domain.toString()),
        DashboardDataRow(
          label: 'Transport specific',
          value: value.transportSpecific.toString(),
        ),
        DashboardDataRow(label: 'Profile', value: value.profile),
        DashboardDataRow(
          label: 'Timestamp mode',
          value: dashboardText(value.timestampMode),
        ),
      ],
    ),
  );

  Widget _measurementPanel(Ptp value) => DashboardPanel(
    title: 'Software estimates',
    symbol: 'gauge.open.with.lines.needle.67percent.and.arrowtriangle',
    child: Column(
      children: [
        DashboardDataRow(
          label: 'Offset residual',
          value: _hasCurrentSample(value) && value.hasOffsetNs()
              ? _numberWithUnit(value.offsetNs.toInt(), 'ns')
              : '—',
        ),
        DashboardDataRow(
          label: 'Path delay',
          value: _hasCurrentSample(value) && value.hasPathDelayNs()
              ? _numberWithUnit(value.pathDelayNs.toInt(), 'ns')
              : '—',
        ),
        DashboardDataRow(
          label: 'Frequency rate',
          value: _hasCurrentSample(value) && value.hasRatePpb()
              ? _numberWithUnit(value.ratePpb, 'ppb')
              : '—',
        ),
        const DashboardEmptyDetail(
          text: 'Offset is a residual between software time anchors. It is not an absolute device clock offset.',
        ),
      ],
    ),
  );

  Widget _announcePanel(Ptp value) {
    final a = value.hasAnnounce() ? value.announce : null;
    return DashboardPanel(
      title: 'Announce dataset',
      symbol: 'info.circle',
      child: a == null
          ? const DashboardEmptyDetail(text: 'Announce data is unavailable.')
          : Column(
              children: [
                DashboardDataRow(
                  label: 'Priority 1',
                  value: _text(a.priority1),
                ),
                DashboardDataRow(
                  label: 'Priority 2',
                  value: _text(a.priority2),
                ),
                DashboardDataRow(
                  label: 'Clock class',
                  value: _text(a.clockClass),
                ),
                DashboardDataRow(
                  label: 'Clock accuracy',
                  value: _text(a.clockAccuracy),
                ),
                DashboardDataRow(
                  label: 'Offset scaled log variance',
                  value: _text(a.offsetScaledLogVariance),
                ),
                DashboardDataRow(
                  label: 'Steps removed',
                  value: _text(a.stepsRemoved),
                ),
                DashboardDataRow(
                  label: 'UTC offset',
                  value: _text(a.utcOffset),
                ),
                DashboardDataRow(
                  label: 'Time traceable',
                  value: _text(a.timeTraceable),
                ),
                DashboardDataRow(
                  label: 'Frequency traceable',
                  value: _text(a.frequencyTraceable),
                ),
                DashboardDataRow(
                  label: 'PTP timescale',
                  value: _text(a.ptpTimescale),
                ),
              ],
            ),
    );
  }

  Widget _counterPanel(Ptp value) => DashboardPanel(
    title: 'Message counters',
    symbol: 'number',
    child: Column(
      children: [
        DashboardDataRow(label: 'Sync', value: _text(value.syncCount)),
        DashboardDataRow(label: 'Follow_Up', value: _text(value.followUpCount)),
        DashboardDataRow(label: 'Delay_Req', value: _text(value.delayReqCount)),
        DashboardDataRow(
          label: 'Delay_Resp',
          value: _text(value.delayRespCount),
        ),
        DashboardDataRow(label: 'Announce', value: _text(value.announceCount)),
      ],
    ),
  );

  String _stateLabel(Ptp value) => switch (value.state) {
    Ptp_State.LISTENING => 'Listening for PTP traffic',
    Ptp_State.MASTER_OBSERVED => 'Master observed',
    Ptp_State.SYNC_SEEN => 'Sync observed',
    Ptp_State.ESTIMATING => 'Estimating from PTP traffic',
    Ptp_State.STALE => 'Stale observation',
    Ptp_State.ERROR => 'PTP error',
    _ => 'PTP state unavailable',
  };

  String _numberWithUnit(num? number, String unit) =>
      number == null ? '—' : '${number.toString()} $unit';

  bool _hasCurrentSample(Ptp value) => value.current && _clockRunning;

  String _text(Object? value) => value?.toString() ?? '—';
}

class _PtpClock extends StatelessWidget {
  const _PtpClock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: dashboardBodyTextStyle(context).copyWith(
      fontFamily: 'monospace',
      fontSize: 32,
      fontWeight: FontWeight.w600,
    ),
  );
}
