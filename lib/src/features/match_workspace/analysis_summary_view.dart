part of '../../app/teamzone_app.dart';

/// Opens the summary: the half-time picture of a period (or the match so
/// far) and the head coach's three messages.
Future<void> _showAnalysisSummary(
  BuildContext context,
  AnalysisSync sync,
  MatchSnapshot? Function() match, {
  SummaryScope? scope,
}) {
  final snapshot = match();
  final initial =
      scope ??
      (snapshot != null && snapshot.currentPeriodEnded
          ? SummaryScope.period(snapshot.currentPeriod)
          : const SummaryScope.soFar());
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: ListenableBuilder(
        listenable: sync,
        builder: (context, _) =>
            _LiveSummaryView(sync: sync, match: match, initial: initial),
      ),
    ),
  );
}

/// The title a summary of [scope] is saved and shown with.
AnalysisLabel _summaryTitle(SummaryScope scope, int periods) {
  if (scope.soFar) {
    return const AnalysisLabel('Sammanställning hittills', 'Summary so far');
  }
  if (periods == 2 && scope.period == 1) {
    return const AnalysisLabel('Halvtid', 'Half-time');
  }
  return AnalysisLabel(
    'Efter period ${scope.period}',
    'After period ${scope.period}',
  );
}

class _LiveSummaryView extends StatefulWidget {
  const _LiveSummaryView({
    required this.sync,
    required this.match,
    required this.initial,
  });
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;
  final SummaryScope initial;

  @override
  State<_LiveSummaryView> createState() => _LiveSummaryViewState();
}

class _LiveSummaryViewState extends State<_LiveSummaryView> {
  late SummaryScope _scope = widget.initial;
  final _text = {
    for (final key in SummaryMessage.all) key: TextEditingController(),
  };
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The saved messages of the scope, or empty fields.
  void _load() {
    final saved = savedSummary(widget.sync.analysis, _scope);
    for (final key in SummaryMessage.all) {
      _text[key]!.text = '${saved?.detail[key] ?? ''}';
    }
  }

  Future<void> _save(MatchDigest digest, int periods) async {
    final strings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final messages = {
      for (final key in SummaryMessage.all) key: _text[key]!.text,
    };
    setState(() => _saving = true);
    final sync = widget.sync;
    final saved = savedSummary(sync.analysis, _scope);
    if (saved == null) {
      await sync.record(
        summaryItem(
          id: newAnalysisId(),
          scope: _scope,
          messages: messages,
          time: analysisTimeNow(widget.match()),
          now: DateTime.now(),
          title: _summaryTitle(_scope, periods),
          observationCount: digest.observationCount,
        ),
      );
    } else {
      await sync.update(saved, {
        'detail': summaryDetail(
          _scope,
          messages,
          observationCount: digest.observationCount,
        ),
      });
    }
    if (!mounted) return;
    setState(() => _saving = false);
    messenger?.showSnackBar(
      SnackBar(content: Text(strings.pick('Budskapen är sparade.', 'Saved.'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final sync = widget.sync;
    final analysis = sync.analysis;
    final match = widget.match();
    final periods = match?.periodMinutes.length ?? 2;
    final time = analysisTimeNow(match);
    final digest = buildDigest(
      analysis,
      responsesFor(analysis),
      _scope,
      nowSeconds: time.elapsedSeconds,
    );
    final suggestions = suggestMessages(digest, swedish: swedish);
    final canSave = analysis.canEdit && analysis.canDecide;
    final saved = savedSummary(analysis, _scope);
    final line = theme.textTheme.titleMedium;
    String scopeLabel(SummaryScope scope) => scope.soFar
        ? strings.pick('Hittills', 'So far')
        : _LiveScoreboard._period(scope.period!, periods, strings);
    String phaseLabel(String key) {
      for (final phase in [...analysisPhases, ...analysisStructurePhases]) {
        if (phase.key == key) return phase.label.of(swedish: swedish);
      }
      return key;
    }

    String adjustmentLine(AdjustmentView view) => [
      view.instruction,
      AdjustmentStatus.labels[view.status]?.of(swedish: swedish) ?? '',
      if (view.latest case final latest?)
        EvaluationResult.labels[latest.status]?.of(swedish: swedish) ?? '',
    ].where((part) => part.isNotEmpty).join(' · ');

    List<Widget> section(String title, List<String> lines, String key) =>
        lines.isEmpty
        ? const []
        : [
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final (index, text) in lines.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  text,
                  key: Key('analysis-summary-$key-$index'),
                  style: line,
                ),
              ),
          ];

    final scopes = [
      for (var p = 1; p <= periods; p++) SummaryScope.period(p),
      const SummaryScope.soFar(),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(key: Key('analysis-summary-close')),
        title: Text(_summaryTitle(_scope, periods).of(swedish: swedish)),
        actions: [
          if (canSave)
            TextButton(
              key: const Key('analysis-summary-save'),
              onPressed: _saving ? null : () => _save(digest, periods),
              child: Text(strings.pick('Spara', 'Save')),
            ),
        ],
      ),
      body: ListView(
        key: const Key('analysis-summary'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<SummaryScope>(
              key: const Key('analysis-summary-scope'),
              showSelectedIcon: false,
              segments: [
                for (final scope in scopes)
                  ButtonSegment(value: scope, label: Text(scopeLabel(scope))),
              ],
              selected: {_scope},
              onSelectionChanged: (value) => setState(() {
                _scope = value.first;
                _load();
              }),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              if (match != null) '${match.scoreUs}–${match.scoreOpponent}',
              scopeLabel(_scope),
              strings.pick(
                '${digest.observationCount} observationer',
                '${digest.observationCount} observations',
              ),
            ].join(' · '),
            key: const Key('analysis-summary-header'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (digest.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                strings.pick(
                  'Inget registrerat i perioden.',
                  'Nothing registered in the period.',
                ),
                key: const Key('analysis-summary-empty'),
              ),
            ),
          ...section(
            strings.pick('Motståndarens struktur', "Opponent's structure"),
            [
              for (final entry in digest.structures.entries)
                '${phaseLabel(entry.key)}: ${entry.value.map((item) => item.detail['formation'] ?? item.label(swedish: swedish)).join(' / ')}',
            ],
            'structure',
          ),
          ...section(
            strings.pick('Återkommande beteenden', 'Recurring behaviour'),
            [
              for (final p in digest.behaviours)
                [
                  '${p.count}× ${p.label.of(swedish: swedish)}',
                  if (p.verdict == PatternVerdict.confirmed)
                    strings.pick('bekräftat', 'confirmed'),
                  if (p.minutes.isNotEmpty) p.minutes.join(' '),
                ].join(' · '),
            ],
            'behaviour',
          ),
          ...section(strings.pick('Möjligheter', 'Opportunities'), [
            for (final s in digest.opportunities)
              '${s.response.name.of(swedish: swedish)}: ${s.response.action.of(swedish: swedish)}',
          ], 'opportunity'),
          ...section(strings.pick('Hot', 'Threats'), [
            for (final s in digest.threats)
              '${s.response.name.of(swedish: swedish)}: ${s.response.action.of(swedish: swedish)}',
          ], 'threat'),
          ...section(
            strings.pick('Justeringar i perioden', 'Adjustments in the period'),
            [for (final view in digest.adjustments) adjustmentLine(view)],
            'adjustment',
          ),
          ...section(
            strings.pick('Aktiva instruktioner', 'Active instructions'),
            [
              for (final view in digest.activeInstructions)
                adjustmentLine(view),
            ],
            'active',
          ),
          const Divider(height: 32),
          Text(
            strings.pick('Tre budskap', 'Three messages'),
            style: theme.textTheme.titleLarge,
          ),
          Text(
            canSave
                ? strings.pick(
                    'Förslagen kommer ur registreringarna. Välj, skriv om '
                        'och spara.',
                    'Suggestions come from the registrations. Pick, rewrite '
                        'and save.',
                  )
                : strings.pick(
                    'Huvudtränaren väljer och sparar budskapen.',
                    'The head coach picks and saves the messages.',
                  ),
            style: theme.textTheme.bodySmall,
          ),
          for (final (index, key) in SummaryMessage.all.indexed) ...[
            const SizedBox(height: 16),
            TextField(
              key: Key('analysis-summary-$key'),
              controller: _text[key],
              enabled: canSave,
              minLines: 1,
              maxLines: 3,
              maxLength: 300,
              style: line,
              decoration: InputDecoration(
                labelText:
                    '${index + 1}. ${SummaryMessage.labels[key]!.of(swedish: swedish)}',
                border: const OutlineInputBorder(),
              ),
            ),
            if (canSave && suggestions[key]!.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (i, text) in suggestions[key]!.indexed)
                    ActionChip(
                      key: Key('analysis-summary-pick-$key-$i'),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Text(text, overflow: TextOverflow.ellipsis),
                      ),
                      onPressed: () => setState(() => _text[key]!.text = text),
                    ),
                ],
              ),
          ],
          if (saved != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                [
                  strings.pick('Sparad', 'Saved'),
                  if (saved.displayMinute != null) "${saved.displayMinute}'",
                  ?saved.createdByName,
                  if (saved.pending) strings.pick('väntar', 'waiting'),
                ].join(' · '),
                key: const Key('analysis-summary-saved'),
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

/// When a period has just ended: a quiet offer to open its summary, until
/// it is saved or set aside.
class _SummaryOffer extends StatelessWidget {
  const _SummaryOffer({
    required this.period,
    required this.periods,
    required this.onOpen,
    required this.onDismiss,
  });
  final int period, periods;
  final VoidCallback onOpen, onDismiss;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final label = _LiveScoreboard._period(period, periods, strings);
    return Card(
      key: const Key('analysis-summary-offer'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            const Icon(Icons.summarize_outlined),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                strings.pick(
                  '$label är slut. Sammanställning och tre budskap.',
                  '$label has ended. Summary and three messages.',
                ),
              ),
            ),
            TextButton(
              key: const Key('analysis-summary-offer-open'),
              onPressed: onOpen,
              child: Text(strings.pick('Öppna', 'Open')),
            ),
            IconButton(
              key: const Key('analysis-summary-offer-close'),
              tooltip: strings.pick('Inte nu', 'Not now'),
              onPressed: onDismiss,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}
