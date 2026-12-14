part of '../../app/teamzone_app.dart';

/// Analys in Live: the match header (score, match time, period and whether
/// everything has reached the server) over Observera, Matchbild, Taktik
/// and Logg. The time
/// comes from the same match clock as Rapportering, so a registration gets
/// the minute every leader sees.
class _MatchAnalysisLive extends StatefulWidget {
  const _MatchAnalysisLive({
    required this.sync,
    required this.eventId,
    required this.calendar,
    required this.match,
  });
  final AnalysisSync sync;
  final String eventId;
  final CalendarServices calendar;
  final MatchServices match;

  @override
  State<_MatchAnalysisLive> createState() => _MatchAnalysisLiveState();
}

class _MatchAnalysisLiveState extends State<_MatchAnalysisLive> {
  /// The last match snapshot read. Kept while the connection is gone, so
  /// the clock goes on (with the server's offset) offline.
  MatchSnapshot? _match;
  String? _format;
  _AnalysisPart _part = _AnalysisPart.observe;
  late final Timer _ticker;
  StreamSubscription<void>? _live;
  Timer? _liveDebounce;

  /// Suggestions already seen on Taktik (with what they were based on), so
  /// the dot only marks something new.
  final _seenSuggestions = <String>{};

  /// Periods whose summary offer was set aside.
  final _offerDismissed = <int>{};

  /// Fri registrering chosen on this device for this match (null while
  /// read): the guided start is then no longer shown by itself.
  bool? _guideOff;
  final _guideMemory = _GuideMemory();

  String get _guideKey => 'analysis_guide_off_${widget.eventId}';

  AnalysisSync get _sync => widget.sync;

  @override
  void initState() {
    super.initState();
    _sync.addListener(_changed);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (_match?.isRunning ?? false)) setState(() {});
    });
    _live = widget.calendar.preparation.watchEventLive(widget.eventId).listen((
      _,
    ) {
      _liveDebounce?.cancel();
      _liveDebounce = Timer(const Duration(milliseconds: 300), () {
        // The analysis has its own topic (AnalysisSync); this is the clock
        // and the score.
        unawaited(_loadMatch());
      });
    });
    unawaited(_loadMatch());
    unawaited(_loadFormat());
    unawaited(_loadGuide());
  }

  Future<void> _loadGuide() async {
    var off = false;
    try {
      off = (await SharedPreferences.getInstance()).getBool(_guideKey) ?? false;
    } catch (error) {
      AppErrors.caught('analysis_live_view._loadGuide', error);
    }
    if (mounted) setState(() => _guideOff = off);
  }

  void _setGuideOff(bool off) {
    setState(() => _guideOff = off);
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setBool(_guideKey, off))
          .catchError((Object error) {
            AppErrors.caught('analysis_live_view._setGuideOff', error);
            return false;
          }),
    );
  }

  /// The guided start belongs to the first period (and before kick-off),
  /// for a leader who registers.
  bool get _guideTime {
    final match = _match;
    if (!_sync.loaded || !_sync.analysis.canEdit) return false;
    if (match == null) return true;
    if (match.state == 'completed' || match.currentPeriodEnded) return false;
    final period = analysisTimeNow(match).period;
    return period == null || period <= 1;
  }

  @override
  void dispose() {
    _sync.removeListener(_changed);
    _ticker.cancel();
    _liveDebounce?.cancel();
    unawaited(_live?.cancel());
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final problem = _sync.problem;
    if (problem != null) {
      _sync.clearProblem();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(_problemText(problem, AppStrings.of(context)))),
      );
    }
    setState(() {});
  }

  Future<void> _loadMatch() async {
    try {
      final match = await widget.match.getSnapshot(widget.eventId);
      if (mounted && match != null) setState(() => _match = match);
    } catch (error) {
      AppErrors.caught('analysis_live_view._loadMatch', error);
    }
  }

  /// The team's format (7v7 …), for the formations to offer.
  Future<void> _loadFormat() async {
    try {
      final lineup = await widget.calendar.matchPlans.getLineup(widget.eventId);
      if (mounted) setState(() => _format = lineup?.matchFormat);
    } catch (error) {
      AppErrors.caught('analysis_live_view._loadFormat', error);
    }
  }

  static String _problemText(
    String problem,
    AppStrings strings,
  ) => switch (problem) {
    'stale_revision' => strings.pick(
      'Någon annan ändrade samtidigt. Den senaste versionen visas nu.',
      'Someone else changed it at the same time. The latest version is shown.',
    ),
    'content_version_conflict' => strings.pick(
      'Matchen analyseras med en annan version av analysinnehållet. Dina registreringar ligger kvar på enheten och skickas när versionerna stämmer.',
      'The match is analysed with another version of the analysis content. Your registrations stay on this device and are sent once the versions match.',
    ),
    'read_only' => strings.pick(
      'Matchen kan inte längre ändras.',
      'The match can no longer be changed.',
    ),
    'not_allowed' => strings.pick(
      'Du saknar rätt att göra det.',
      'You do not have the right to do that.',
    ),
    _ => strings.pick(
      'Registreringen kunde inte sparas.',
      'The registration could not be saved.',
    ),
  };

  /// The views keep their state when the layout changes (a tablet
  /// turned), since they move between one panel and two.
  final _observeKey = GlobalKey(debugLabel: 'analysis-observe');
  final _pictureKey = GlobalKey(debugLabel: 'analysis-picture');
  final _logKey = GlobalKey(debugLabel: 'analysis-log');
  final _tacticsKey = GlobalKey(debugLabel: 'analysis-tactics');

  /// From this width Observera stands beside Matchbild or Logg (tablet in
  /// landscape, desktop); below it one view is shown at a time.
  static const _wideFrom = 900.0;

  ButtonSegment<_AnalysisPart> _segment(
    _AnalysisPart part,
    AppStrings strings, {
    bool dot = false,
    bool compact = false,
  }) {
    final (icon, label) = switch (part) {
      _AnalysisPart.observe => (
        Icons.touch_app_outlined,
        strings.pick('Observera', 'Observe'),
      ),
      _AnalysisPart.picture => (
        Icons.insights_outlined,
        strings.pick('Matchbild', 'Match picture'),
      ),
      _AnalysisPart.tactics => (
        Icons.lightbulb_outline,
        strings.pick('Taktik', 'Tactics'),
      ),
      _AnalysisPart.log => (
        Icons.list_alt_outlined,
        strings.pick('Logg', 'Log'),
      ),
    };
    // A quiet dot, no notice: something new to verify or consider.
    final text = Text(label, maxLines: 1, overflow: TextOverflow.fade);
    return ButtonSegment(
      value: part,
      icon: compact ? null : Icon(icon),
      label: dot
          ? Badge(
              key: Key('analysis-${part.name}-dot'),
              smallSize: 8,
              child: text,
            )
          : text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final analysis = _sync.analysis;
    final nowSeconds = analysisTimeNow(_match).elapsedSeconds;
    final patterns = detectPatterns(analysis, nowSeconds: nowSeconds);
    final toReview = patterns.any(
      (pattern) => pattern.open && pattern.needsReview,
    );
    final suggested = [
      for (final suggestion in suggestResponses(
        analysis,
        responsesFor(analysis),
        nowSeconds: nowSeconds,
        patterns: patterns,
      ))
        if (suggestion.open) suggestion.seenKey,
    ];
    final observe = _AnalysisObserve(
      key: _observeKey,
      sync: _sync,
      match: () => _match,
      format: _format,
    );
    final picture = _AnalysisPicture(
      key: _pictureKey,
      sync: _sync,
      match: () => _match,
    );
    final tactics = _AnalysisTactics(
      key: _tacticsKey,
      sync: _sync,
      match: () => _match,
    );
    final log = _AnalysisLog(key: _logKey, sync: _sync, match: () => _match);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideFrom;
        final guide = _guideTime && _guideOff == false;
        // Wide, Observera always shows: the right panel is Matchbild or Logg.
        final shown = wide && _part == _AnalysisPart.observe
            ? _AnalysisPart.picture
            : _part;
        final parts = wide
            ? const [
                _AnalysisPart.picture,
                _AnalysisPart.tactics,
                _AnalysisPart.log,
              ]
            : _AnalysisPart.values;
        // What is on Taktik now has been seen.
        if (shown == _AnalysisPart.tactics) _seenSuggestions.addAll(suggested);
        final newSuggestion = suggested.any(
          (key) => !_seenSuggestions.contains(key),
        );
        // A phone has room for four short labels, not icons too.
        final compact = !wide && constraints.maxWidth < 560;
        final switcher = SegmentedButton<_AnalysisPart>(
          key: const Key('analysis-view'),
          segments: [
            for (final part in parts)
              _segment(
                part,
                strings,
                compact: compact,
                dot:
                    part != shown &&
                    switch (part) {
                      _AnalysisPart.picture => toReview,
                      _AnalysisPart.tactics => newSuggestion,
                      _ => false,
                    },
              ),
          ],
          selected: {shown},
          showSelectedIcon: false,
          onSelectionChanged: (value) => setState(() => _part = value.first),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AnalysisHeader(
              match: _match,
              sync: _sync,
              onGuide: _guideTime && _guideOff == true
                  ? () => _setGuideOff(false)
                  : null,
            ),
            if (_offerPeriod(analysis) case final period?)
              _SummaryOffer(
                period: period,
                periods: _match?.periodMinutes.length ?? 2,
                onOpen: () => _showAnalysisSummary(
                  context,
                  _sync,
                  () => _match,
                  scope: SummaryScope.period(period),
                ),
                onDismiss: () => setState(() => _offerDismissed.add(period)),
              ),
            if (guide)
              Expanded(
                child: _AnalysisGuide(
                  sync: _sync,
                  match: () => _match,
                  format: _format,
                  onFree: () => _setGuideOff(true),
                  memory: _guideMemory,
                ),
              ),
            if (!wide && !guide)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: switcher,
              ),
            if (!analysis.canEdit && _sync.loaded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  strings.pick(
                    'Analysen kan bara läsas för den här matchen.',
                    'The analysis can only be read for this match.',
                  ),
                  key: const Key('analysis-read-only'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (!guide)
              Expanded(
                child: wide
                    ? Row(
                        key: const Key('analysis-panels'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 3, child: observe),
                          const VerticalDivider(width: 1),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    4,
                                    12,
                                    0,
                                  ),
                                  child: switcher,
                                ),
                                Expanded(
                                  child: IndexedStack(
                                    index: parts.indexOf(shown),
                                    children: [picture, tactics, log],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : IndexedStack(
                        index: shown.index,
                        children: [observe, picture, tactics, log],
                      ),
              ),
          ],
        );
      },
    );
  }
}

/// The period whose summary to offer: one that has just ended (at a break
/// or after the match), not yet summarised and not set aside.
extension on _MatchAnalysisLiveState {
  int? _offerPeriod(MatchAnalysis analysis) {
    final match = _match;
    if (match == null || !_sync.loaded) return null;
    final ended = match.currentPeriodEnded || match.state == 'completed'
        ? match.currentPeriod
        : null;
    if (ended == null || _offerDismissed.contains(ended)) return null;
    if (savedSummary(analysis, SummaryScope.period(ended)) != null) {
      return null;
    }
    return ended;
  }
}

/// The views of Analys, in order.
enum _AnalysisPart { observe, picture, tactics, log }

/// 1–0 · 34' · 1:a halvlek · Synkat: what the leader needs at a glance,
/// large and plain for reading outdoors.
class _AnalysisHeader extends StatelessWidget {
  const _AnalysisHeader({
    required this.match,
    required this.sync,
    this.onGuide,
  });
  final MatchSnapshot? match;
  final AnalysisSync sync;

  /// Opens the guided start again (after Fri registrering).
  final VoidCallback? onGuide;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final match = this.match;
    final time = analysisTimeNow(match);
    final parts = [
      if (match != null) '${match.scoreUs}–${match.scoreOpponent}',
      if (time.displayMinute != null) "${time.displayMinute}'",
      if (match != null && time.period != null)
        _LiveScoreboard._period(
          time.period!,
          match.periodMinutes.length,
          strings,
        ),
      if (match == null || match.state == 'planning')
        strings.pick('Inte startad', 'Not started'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              parts.join('  ·  '),
              key: const Key('analysis-header'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (onGuide != null)
            IconButton(
              key: const Key('analysis-guide-open'),
              tooltip: strings.pick('Guidad start', 'Guided start'),
              onPressed: onGuide,
              icon: const Icon(Icons.checklist),
            ),
          _AnalysisSyncChip(sync: sync),
        ],
      ),
    );
  }
}

/// Synkat / 3 väntar / Offline.
class _AnalysisSyncChip extends StatelessWidget {
  const _AnalysisSyncChip({required this.sync});
  final AnalysisSync sync;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final waiting = sync.pendingCount;
    final (icon, text, color) = switch (sync.state) {
      AnalysisSyncState.synced => (
        Icons.cloud_done_outlined,
        strings.pick('Synkat', 'Synced'),
        scheme.primary,
      ),
      AnalysisSyncState.pending => (
        Icons.cloud_upload_outlined,
        strings.pick('$waiting väntar', '$waiting waiting'),
        scheme.tertiary,
      ),
      AnalysisSyncState.offline => (
        Icons.cloud_off_outlined,
        waiting > 0
            ? strings.pick(
                'Offline · $waiting väntar',
                'Offline · $waiting waiting',
              )
            : strings.pick('Offline', 'Offline'),
        scheme.error,
      ),
    };
    return Semantics(
      label: text,
      child: TextButton.icon(
        key: const Key('analysis-sync'),
        onPressed: sync.state == AnalysisSyncState.synced
            ? null
            : () => unawaited(sync.retry()),
        icon: Icon(icon, color: color),
        label: Text(text, style: TextStyle(color: color)),
      ),
    );
  }
}
