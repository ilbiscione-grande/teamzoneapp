part of '../../app/teamzone_app.dart';

/// Systematic windows in Observera (step 3c): a running window shows its
/// alternatives as large buttons (every situation is one tap), what it has
/// counted and the time left; with none running, a button starts one in the
/// phase shown.
class _AnalysisWindows extends StatelessWidget {
  const _AnalysisWindows({
    required this.sync,
    required this.match,
    required this.phase,
    required this.alternatives,
    required this.onObserve,
    required this.onPhase,
  });
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;

  /// The phase Observera shows, and its observations to choose from.
  final String phase;
  final List<ObservationDefinition> alternatives;
  final void Function(ObservationDefinition definition) onObserve;
  final ValueChanged<String> onPhase;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final analysis = sync.analysis;
    final now = analysisTimeNow(match());
    final running = openWindows(analysis, now.elapsedSeconds);
    final canEdit = analysis.canEdit;
    final live = now.clockSource == AnalysisClockSource.matchClock;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final window in running)
          _AnalysisWindowCard(
            sync: sync,
            window: window,
            result: windowResult(
              analysis,
              window,
              nowSeconds: now.elapsedSeconds,
            ),
            secondsLeft: window.secondsLeft(now.elapsedSeconds),
            shown: window.phase == phase,
            definitionOf: (key) =>
                alternatives.where((item) => item.key == key).firstOrNull ??
                ObservationDefinition(
                  key,
                  window.phase,
                  AnalysisLabel(
                    window.label(key, swedish: true),
                    window.label(key, swedish: false),
                  ),
                ),
            onObserve: canEdit ? onObserve : null,
            onClose: canEdit
                ? () => sync.update(
                    window.item,
                    closeWindowChanges(window, analysisTimeNow(match())),
                  )
                : null,
            onShow: () => onPhase(window.phase),
          ),
        if (canEdit &&
            live &&
            alternatives.length >= windowMinAlternatives &&
            !running.any((window) => window.phase == phase))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('analysis-window-start'),
              onPressed: () => _start(context),
              icon: const Icon(Icons.timer_outlined),
              label: Text(
                strings.pick('Systematiskt fönster', 'Systematic window'),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _start(BuildContext context) async {
    final analysis = sync.analysis;
    final choice = await showModalBottomSheet<_WindowChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _WindowSheet(
        alternatives: alternatives,
        adjustments: [
          for (final view in adjustmentsOf(analysis))
            if (AdjustmentStatus.isCurrent(view.status)) view,
        ],
      ),
    );
    if (choice == null) return;
    final phaseLabel = analysisPhases
        .firstWhere((item) => item.key == phase)
        .label;
    await sync.record(
      windowItem(
        id: newAnalysisId(),
        phase: phase,
        phaseLabel: phaseLabel,
        alternatives: {
          for (final item in alternatives)
            if (choice.keys.contains(item.key)) item.key: item.label,
        },
        minutes: choice.minutes,
        time: analysisTimeNow(match()),
        now: DateTime.now(),
        adjustmentId: choice.adjustmentId,
      ),
    );
  }
}

typedef _WindowChoice = ({
  List<String> keys,
  int minutes,
  String? adjustmentId,
});

/// One running window: its alternatives to tap, counts and time left.
class _AnalysisWindowCard extends StatelessWidget {
  const _AnalysisWindowCard({
    required this.sync,
    required this.window,
    required this.result,
    required this.secondsLeft,
    required this.shown,
    required this.definitionOf,
    required this.onObserve,
    required this.onClose,
    required this.onShow,
  });
  final AnalysisSync sync;
  final ObservationWindow window;
  final WindowResult result;
  final int secondsLeft;

  /// Its phase is the one Observera shows (else a tap shows it).
  final bool shown;
  final ObservationDefinition Function(String key) definitionOf;
  final void Function(ObservationDefinition definition)? onObserve;
  final VoidCallback? onClose, onShow;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final left =
        '${secondsLeft ~/ 60}:${(secondsLeft % 60).toString().padLeft(2, '0')}';
    final phaseLabel = analysisPhases
        .where((item) => item.key == window.phase)
        .map((item) => item.label.of(swedish: swedish))
        .firstOrNull;
    return Card(
      key: Key('analysis-window-${window.id}'),
      color: theme.colorScheme.tertiaryContainer,
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.timer_outlined, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      strings.pick('Fönster', 'Window'),
                      ?phaseLabel,
                      strings.pick('$left kvar', '$left left'),
                    ].join(' · '),
                    key: Key('analysis-window-state-${window.id}'),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  key: Key('analysis-window-close-${window.id}'),
                  onPressed: onClose,
                  child: Text(strings.pick('Avsluta', 'End')),
                ),
              ],
            ),
            Text(
              strings.pick(
                'Registrera varje situation som ett av alternativen.',
                'Register every situation as one of the alternatives.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            if (!shown)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  key: Key('analysis-window-show-${window.id}'),
                  onPressed: onShow,
                  child: Text(strings.pick('Visa skedet', 'Show the phase')),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final key in window.keys)
                      FilledButton.tonal(
                        key: Key('analysis-window-tap-$key'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(120, 56),
                        ),
                        onPressed: onObserve == null
                            ? null
                            : () => onObserve!(definitionOf(key)),
                        child: Text(
                          '${window.label(key, swedish: swedish)}  '
                          '${result.counts[key] ?? 0}',
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                strings.pick(
                  '${result.total} situationer. Andelar visas när fönstret är slut.',
                  '${result.total} situations. Shares show once the window ends.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Choose the alternatives, how long, and maybe the adjustment it follows.
class _WindowSheet extends StatefulWidget {
  const _WindowSheet({required this.alternatives, required this.adjustments});
  final List<ObservationDefinition> alternatives;
  final List<AdjustmentView> adjustments;

  @override
  State<_WindowSheet> createState() => _WindowSheetState();
}

class _WindowSheetState extends State<_WindowSheet> {
  final _keys = <String>[];
  int _minutes = windowMinuteChoices[1];
  String? _adjustmentId;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final ready = _keys.length >= windowMinAlternatives;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          key: const Key('analysis-window-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.pick('Systematiskt fönster', 'Systematic window'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              strings.pick(
                'Under fönstret registreras varje situation i skedet som ett '
                    'av alternativen. Då kan andelar visas efteråt.',
                'During the window every situation in the phase is '
                    'registered as one of the alternatives, so shares can be '
                    'shown afterwards.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              strings.pick(
                'Alternativ ($windowMinAlternatives–$windowMaxAlternatives)',
                'Alternatives ($windowMinAlternatives–$windowMaxAlternatives)',
              ),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final item in widget.alternatives)
                  FilterChip(
                    key: Key('analysis-window-pick-${item.key}'),
                    label: Text(item.label.of(swedish: swedish)),
                    selected: _keys.contains(item.key),
                    onSelected:
                        _keys.contains(item.key) ||
                            _keys.length < windowMaxAlternatives
                        ? (on) => setState(
                            () => on
                                ? _keys.add(item.key)
                                : _keys.remove(item.key),
                          )
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              strings.pick('Längd', 'Length'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            SegmentedButton<int>(
              key: const Key('analysis-window-minutes'),
              segments: [
                for (final minutes in windowMinuteChoices)
                  ButtonSegment(value: minutes, label: Text('$minutes min')),
              ],
              selected: {_minutes},
              onSelectionChanged: (value) =>
                  setState(() => _minutes = value.first),
            ),
            if (widget.adjustments.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                key: const Key('analysis-window-adjustment'),
                initialValue: _adjustmentId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: strings.pick(
                    'Följer upp justering (valfritt)',
                    'Follows up an adjustment (optional)',
                  ),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(strings.pick('Ingen', 'None')),
                  ),
                  for (final view in widget.adjustments)
                    DropdownMenuItem(
                      value: view.item.id,
                      child: Text(
                        view.instruction,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _adjustmentId = value),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('analysis-window-go'),
              onPressed: ready
                  ? () => Navigator.pop<_WindowChoice>(context, (
                      keys: [
                        for (final item in widget.alternatives)
                          if (_keys.contains(item.key)) item.key,
                      ],
                      minutes: _minutes,
                      adjustmentId: _adjustmentId,
                    ))
                  : null,
              child: Text(strings.pick('Starta', 'Start')),
            ),
          ],
        ),
      ),
    );
  }
}

/// The windows of the match and what they counted, for Matchbild and the
/// review: shares only for those that have ended.
class _AnalysisWindowResults extends StatelessWidget {
  const _AnalysisWindowResults({
    required this.analysis,
    required this.nowSeconds,
  });
  final MatchAnalysis analysis;
  final int? nowSeconds;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final windows = windowsOf(analysis);
    if (windows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final window in windows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    analysisPhases
                            .where((item) => item.key == window.phase)
                            .map((item) => item.label.of(swedish: swedish))
                            .firstOrNull ??
                        window.phase,
                    windowSpan(window, swedish: swedish),
                    if (!window.closedAt(nowSeconds))
                      strings.pick('pågår', 'running'),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  windowResultLine(
                    windowResult(analysis, window, nowSeconds: nowSeconds),
                    swedish: swedish,
                  ),
                  key: Key('analysis-window-result-${window.id}'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
