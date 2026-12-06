part of '../../app/teamzone_app.dart';

/// Copy written in both languages where it is used (as Live's own parts
/// do), for the tactical analysis.
extension _AnalysisCopy on AppStrings {
  String pick(String sv, String en) => isSwedish ? sv : en;
}

/// Live with its two parts: Rapportering (Live as before) and Analys (the
/// tactical live analysis, docs/implementation/live-analysis.md). Analys is
/// offered only to those the server lets read it; players and team managers
/// never see the switch. Both parts stay alive, so switching keeps the
/// clock, the counters and what is being typed.
class _MatchLivePhase extends StatefulWidget {
  const _MatchLivePhase({
    super.key,
    required this.eventId,
    required this.calendar,
    required this.match,
    required this.sides,
    this.onPhase,
    this.onCompact,
  });
  final String eventId;
  final CalendarServices calendar;
  final MatchServices match;
  final _MatchSides sides;
  final ValueChanged<_MatchPhase>? onPhase;
  final ValueChanged<bool>? onCompact;

  @override
  State<_MatchLivePhase> createState() => _MatchLivePhaseState();
}

class _MatchLivePhaseState extends State<_MatchLivePhase>
    with WidgetsBindingObserver {
  AnalysisSync? _sync;
  bool _analysis = false;

  /// What Rapportering last asked for (Planläge draws its own header).
  bool _reportingCompact = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final services = matchAnalysisOf(widget.calendar);
    if (services != null) {
      final sync = AnalysisSync(
        eventId: widget.eventId,
        services: services,
        store: const SharedPreferencesAnalysisStore(),
      )..addListener(_changed);
      _sync = sync;
      unawaited(
        sync.open().catchError(
          (Object error) => AppErrors.caught('analysis_live_phase.open', error),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sync
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_sync?.retry());
  }

  void _changed() {
    if (!mounted) return;
    final available = _sync?.available ?? false;
    setState(() {
      if (!available) _analysis = false;
    });
  }

  void _setPart(bool analysis) {
    setState(() => _analysis = analysis);
    widget.onCompact?.call(!analysis && _reportingCompact);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final sync = _sync;
    final available = sync != null && sync.available;
    final slim = _reportingCompact && !_analysis;
    // The tree keeps its shape whether or not Analys is offered, so
    // Rapportering is never rebuilt from scratch when the answer comes.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Always there, so Analys can be reached from Planläge too (a
        // phone starts in it, a lying tablet gets its header bar); slimmer
        // while Rapportering has the whole screen.
        // Without the page's app bar (Planläge) it is the top of the screen:
        // below the phone's status bar, which then is taken here.
        if (available)
          SafeArea(
            bottom: false,
            child: Padding(
              padding: slim
                  ? const EdgeInsets.fromLTRB(8, 4, 8, 0)
                  : const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SegmentedButton<bool>(
                key: const Key('match-live-part'),
                style: slim
                    ? const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.padded,
                      )
                    : null,
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.scoreboard_outlined),
                    label: Text(strings.pick('Rapportering', 'Reporting')),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.insights_outlined),
                    label: Text(strings.pick('Analys', 'Analysis')),
                  ),
                ],
                selected: {_analysis},
                onSelectionChanged: (value) => _setPart(value.first),
              ),
            ),
          ),
        Expanded(
          // The status bar is above the switch, so Planläge's own header
          // must not leave room for it again.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: available,
            child: IndexedStack(
              index: available && _analysis ? 1 : 0,
              children: [
                _MatchLiveView(
                  key: ValueKey('match-live-reporting-${widget.eventId}'),
                  eventId: widget.eventId,
                  calendar: widget.calendar,
                  match: widget.match,
                  sides: widget.sides,
                  onPhase: widget.onPhase,
                  onCompact: (value) {
                    if (value == _reportingCompact) return;
                    _reportingCompact = value;
                    if (!_analysis) widget.onCompact?.call(value);
                    if (mounted) setState(() {});
                  },
                ),
                if (available)
                  TickerMode(
                    enabled: _analysis,
                    // Live Analysis 2.0 (step 1d) replaces the old Analys
                    // only in builds that ask for it.
                    child: LiveAnalysis2.enabled
                        ? LiveAnalysisWorkspace(
                            sync: sync,
                            loadMatch: () =>
                                widget.match.getSnapshot(widget.eventId),
                            matchChanges: widget.calendar.preparation
                                .watchEventLive(widget.eventId),
                          )
                        : _MatchAnalysisLive(
                            sync: sync,
                            eventId: widget.eventId,
                            calendar: widget.calendar,
                            match: widget.match,
                          ),
                  )
                else
                  const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
