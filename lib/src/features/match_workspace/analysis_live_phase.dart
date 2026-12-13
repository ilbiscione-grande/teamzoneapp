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

  /// The new analysis, once open; read by Rapportering's analysis row.
  LiveWorkspaceController? _workspace;

  /// The analysis row in Rapportering (M5 prototype): off by default, on
  /// or off per device.
  bool _strip = false;

  static const _store = SharedPreferencesAnalysisStore();

  Future<void> _loadStrip() async {
    final value = await _store.read(reportStripKey);
    if (mounted && value == 'on') setState(() => _strip = true);
  }

  void _setStrip(bool on) {
    setState(() => _strip = on);
    unawaited(_store.write(reportStripKey, on ? 'on' : 'off'));
  }

  /// The reporting panel beside the analysis on a wide screen (R4): the
  /// user's last choice on this device, null until they choose. A window
  /// too narrow for it hides the panel but keeps the choice.
  bool? _panelChoice;

  /// Both parts move between the tabs and the shared workspace without
  /// starting over: the clock, a half-typed note, a half-tapped answer.
  final _reportingKey = GlobalKey(debugLabel: 'live-reporting');
  final _analysisKey = GlobalKey(debugLabel: 'live-analysis');
  bool _sharedShown = false;

  Future<void> _loadPanel() async {
    final value = await _store.read(reportingPanelKey);
    if (!mounted || value == null) return;
    setState(() => _panelChoice = value == 'on');
  }

  void _setPanel(bool on) {
    setState(() => _panelChoice = on);
    unawaited(_store.write(reportingPanelKey, on ? 'on' : 'off'));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (LiveAnalysis2.enabled) {
      unawaited(_loadStrip());
      unawaited(_loadPanel());
    }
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
    // Analys has the whole screen (Matchläge M4, 2026-12-13): the match's
    // app bar folds into one slim row with the switch.
    // Only the new analysis: the old flow is left as it was.
    widget.onCompact?.call(
      (analysis && LiveAnalysis2.enabled) || _reportingCompact,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final sync = _sync;
    final available = sync != null && sync.available;
    // Reporting and analysis side by side on a wide screen (responsive R4,
    // approved 2026-12-13): no tabs, one header across both.
    final window = MediaQuery.sizeOf(context).width;
    final textScale = textScaleOf(context);
    final shared =
        available &&
        LiveAnalysis2.enabled &&
        sharedWorkspace(window, textScale: textScale);
    if (shared != _sharedShown) {
      _sharedShown = shared;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onCompact?.call(
          shared || (_analysis && LiveAnalysis2.enabled) || _reportingCompact,
        );
      });
    }
    final analysisPart = available
        ? KeyedSubtree(
            key: _analysisKey,
            child: TickerMode(
              enabled: shared || _analysis,
              // Live Analysis 2.0 (step 1d) replaces the old Analys
              // only in builds that ask for it.
              child: LiveAnalysis2.enabled
                  ? LiveAnalysisWorkspace(
                      sync: sync,
                      loadMatch: () => widget.match.getSnapshot(widget.eventId),
                      matchChanges: widget.calendar.preparation.watchEventLive(
                        widget.eventId,
                      ),
                      onController: (controller) {
                        if (mounted) {
                          setState(() => _workspace = controller);
                        }
                      },
                    )
                  : _MatchAnalysisLive(
                      sync: sync,
                      eventId: widget.eventId,
                      calendar: widget.calendar,
                      match: widget.match,
                    ),
            ),
          )
        : null;
    Widget reportingPart(_SharedLive? beside) => KeyedSubtree(
      key: _reportingKey,
      child: _MatchLiveView(
        key: ValueKey('match-live-reporting-${widget.eventId}'),
        eventId: widget.eventId,
        calendar: widget.calendar,
        match: widget.match,
        sides: widget.sides,
        onPhase: widget.onPhase,
        shared: beside,
        onCompact: (value) {
          if (value == _reportingCompact) return;
          _reportingCompact = value;
          if (!_analysis) widget.onCompact?.call(value);
          if (mounted) setState(() {});
        },
      ),
    );
    if (shared) {
      final panel = reportingPanelShown(
        window,
        textScale: textScale,
        choice: _panelChoice,
      );
      return reportingPart(
        _SharedLive(
          analysis: SharedMatchHead(child: analysisPart!),
          panel: panel,
          panelWidth: reportingPanelWidth(window),
          panelButton: IconButton(
            key: const Key('live-panel-toggle'),
            tooltip: panel
                ? strings.pick('Dölj rapporteringen', 'Hide reporting')
                : strings.pick('Visa rapporteringen', 'Show reporting'),
            color: Colors.white,
            isSelected: panel,
            icon: const Icon(Icons.view_sidebar_outlined),
            selectedIcon: const Icon(Icons.view_sidebar),
            onPressed: () => _setPanel(!panel),
          ),
        ),
      );
    }
    final slim = _reportingCompact && !_analysis;
    final analysisHead = available && _analysis && LiveAnalysis2.enabled;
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
        if (analysisHead)
          SafeArea(
            bottom: false,
            child: _AnalysisHead(
              sides: widget.sides,
              onPhase: widget.onPhase,
              onPart: _setPart,
            ),
          )
        else if (available)
          SafeArea(
            bottom: false,
            child: Padding(
              padding: slim
                  ? const EdgeInsets.fromLTRB(8, 4, 8, 0)
                  : const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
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
                          label: Text(
                            strings.pick('Rapportering', 'Reporting'),
                          ),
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
                  // M5 prototype: the analysis row in Rapportering.
                  if (LiveAnalysis2.enabled)
                    IconButton(
                      key: const Key('report-strip-toggle'),
                      tooltip: _strip
                          ? strings.pick(
                              'Dölj analysraden',
                              'Hide analysis row',
                            )
                          : strings.pick(
                              'Visa analysraden',
                              'Show analysis row',
                            ),
                      isSelected: _strip,
                      icon: const Icon(Icons.insights_outlined),
                      selectedIcon: const Icon(Icons.insights),
                      onPressed: () => _setStrip(!_strip),
                    ),
                ],
              ),
            ),
          ),
        if (available &&
            !_analysis &&
            _strip &&
            LiveAnalysis2.enabled &&
            _workspace != null)
          ReportStrip(
            controller: _workspace!,
            onClose: () => _setStrip(false),
            onOpenAnalysis: () => _setPart(true),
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
                reportingPart(null),
                analysisPart ?? const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The match's header while Analys is open (Matchläge M4, 2026-12-13): one
/// slim row – back, against whom, Rapportering ⇄ Analys, and the other
/// phases in a menu. Score and minute are in the analysis's own top row;
/// date, Förberedelse and Efteranalys need no room during the match.
class _AnalysisHead extends StatelessWidget {
  const _AnalysisHead({
    required this.sides,
    required this.onPhase,
    required this.onPart,
  });
  final _MatchSides sides;
  final ValueChanged<_MatchPhase>? onPhase;
  final ValueChanged<bool> onPart;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final opponent = sides.opponent?.trim();
    return Material(
      key: const Key('match-live-compact-header'),
      color: theme.colorScheme.surfaceContainerHigh,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            IconButton(
              key: const Key('match-live-back'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: const BackButtonIcon(),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Text(
                opponent == null || opponent.isEmpty
                    ? strings.pick('Match', 'Match')
                    : '${strings.feature('Mot')} $opponent',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SegmentedButton<bool>(
              key: const Key('match-live-part'),
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              segments: [
                ButtonSegment(
                  value: false,
                  tooltip: strings.pick('Rapportering', 'Reporting'),
                  icon: const Icon(Icons.scoreboard_outlined),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.insights_outlined),
                  label: Text(strings.pick('Analys', 'Analysis')),
                ),
              ],
              selected: const {true},
              onSelectionChanged: (value) => onPart(value.first),
            ),
            if (onPhase != null)
              PopupMenuButton<_MatchPhase>(
                key: const Key('match-live-phases'),
                tooltip: strings.pick('Fler', 'More'),
                onSelected: onPhase,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _MatchPhase.preparation,
                    child: Text(strings.feature('Förberedelse')),
                  ),
                  PopupMenuItem(
                    value: _MatchPhase.analysis,
                    child: Text(strings.feature('Efteranalys')),
                  ),
                ],
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// What the shared workspace hands the reporting view: the analysis to
/// stand beside it, whether the panel shows, and the button for it.
class _SharedLive {
  const _SharedLive({
    required this.analysis,
    required this.panel,
    required this.panelWidth,
    required this.panelButton,
  });
  final Widget analysis;
  final bool panel;
  final double panelWidth;
  final Widget panelButton;
}
