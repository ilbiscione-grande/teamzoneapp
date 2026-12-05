part of '../../app/teamzone_app.dart';

/// Matchbild: the opponent's structures now, then what the pattern engine
/// found. A pattern is labelled as an automatically found connection until
/// a leader confirms it; dismissed and outdated ones step aside, and come
/// back if the behaviour keeps happening.
class _AnalysisPicture extends StatelessWidget {
  const _AnalysisPicture({super.key, required this.sync, required this.match});
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;

  Future<void> _judge(DetectedPattern pattern, String verdict) => sync.record(
    patternReviewItem(
      id: newAnalysisId(),
      pattern: pattern,
      verdict: verdict,
      time: analysisTimeNow(match()),
      now: DateTime.now(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final analysis = sync.analysis;
    final patterns = detectPatterns(
      analysis,
      nowSeconds: analysisTimeNow(match()).elapsedSeconds,
    );
    final toReview = patterns.where((p) => p.open && p.needsReview).toList();
    final confirmed = patterns
        .where(
          (p) =>
              p.verdict == PatternVerdict.confirmed && p.newSinceVerdict == 0,
        )
        .toList();
    final recurring = patterns
        .where(
          (p) =>
              p.open &&
              !p.needsReview &&
              p.verdict != PatternVerdict.confirmed &&
              p.level == PatternLevel.possible,
        )
        .toList();
    final setAside = patterns.where((p) => !p.open).toList();
    final structures = analysis.currentStructures;
    final periods = match()?.periodMinutes.length ?? 2;
    Widget cards(List<DetectedPattern> list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final pattern in list)
          _PatternCard(
            pattern: pattern,
            periods: periods,
            onJudge: analysis.canEdit
                ? (verdict) => _judge(pattern, verdict)
                : null,
            onUndoVerdict: analysis.canEdit && pattern.verdictItem != null
                ? () => sync.voidItem(pattern.verdictItem!)
                : null,
            onAdjust: analysis.canEdit
                ? () => _newAdjustment(
                    context,
                    sync,
                    match,
                    _AdjustmentSeed(
                      origin: AdjustmentOrigin.pattern,
                      phase: pattern.phase,
                      definitionKey: pattern.key,
                      relatedIds: pattern.observationIds,
                      highPriority: pattern.highPriority,
                    ),
                  )
                : null,
          ),
      ],
    );
    return ListView(
      key: const Key('analysis-picture'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _AnalysisSectionTitle(
          icon: Icons.grid_view_outlined,
          text: strings.pick('Motståndarens struktur', "Opponent's structure"),
        ),
        if (structures.isEmpty)
          Text(
            strings.pick('Ingen struktur angiven än.', 'No structure set yet.'),
          )
        else
          for (final phase in analysisStructurePhases)
            if (structures[phase.key] case final list?)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${phase.label.of(swedish: swedish)}: '
                  '${list.map((item) => item.detail['formation'] ?? item.label(swedish: swedish)).join(' / ')}',
                ),
              ),
        _AnalysisSectionTitle(
          icon: Icons.priority_high,
          text: strings.pick('Att verifiera', 'To verify'),
        ),
        if (toReview.isEmpty)
          Text(
            strings.pick(
              'Inget mönster att ta ställning till än.',
              'No pattern to judge yet.',
            ),
            key: const Key('analysis-patterns-none'),
          )
        else
          cards(toReview),
        if (confirmed.isNotEmpty) ...[
          _AnalysisSectionTitle(
            icon: Icons.verified_outlined,
            text: strings.pick('Bekräftade mönster', 'Confirmed patterns'),
          ),
          cards(confirmed),
        ],
        if (recurring.isNotEmpty) ...[
          _AnalysisSectionTitle(
            icon: Icons.repeat,
            text: strings.pick('Möjligen återkommande', 'Possibly recurring'),
          ),
          cards(recurring),
        ],
        if (windowsOf(analysis).isNotEmpty) ...[
          _AnalysisSectionTitle(
            icon: Icons.timer_outlined,
            text: strings.pick('Systematiska fönster', 'Systematic windows'),
          ),
          _AnalysisWindowResults(
            analysis: analysis,
            nowSeconds: analysisTimeNow(match()).elapsedSeconds,
          ),
        ],
        if (setAside.isNotEmpty)
          ExpansionTile(
            key: const Key('analysis-patterns-set-aside'),
            tilePadding: EdgeInsets.zero,
            title: Text(
              strings.pick(
                'Avfärdade och inaktuella (${setAside.length})',
                'Dismissed and outdated (${setAside.length})',
              ),
            ),
            children: [cards(setAside)],
          ),
        const SizedBox(height: 12),
        Text(
          strings.pick(
            'Mönster räknas fram ur registreringarna och är samband, inte '
                'bevis. Antal och tider visas, inga andelar, eftersom inte '
                'alla situationer registreras. Andelar visas bara för ett '
                'avslutat systematiskt fönster.',
            'Patterns are worked out from the registrations and are '
                'connections, not proof. Counts and times are shown, no '
                'shares, since not every situation is registered. Shares '
                'show only for a systematic window that has ended.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({
    required this.pattern,
    required this.periods,
    required this.onJudge,
    required this.onUndoVerdict,
    required this.onAdjust,
  });
  final DetectedPattern pattern;
  final int periods;
  final ValueChanged<String>? onJudge;
  final VoidCallback? onUndoVerdict, onAdjust;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final p = pattern;
    final status = switch (p.verdict) {
      PatternVerdict.confirmed when p.newSinceVerdict == 0 => strings.pick(
        'Bekräftat av ledare',
        'Confirmed by a leader',
      ),
      PatternVerdict.dismissed when p.newSinceVerdict == 0 => strings.pick(
        'Avfärdat',
        'Dismissed',
      ),
      PatternVerdict.outdated when p.newSinceVerdict == 0 => strings.pick(
        'Inte längre aktuellt',
        'No longer current',
      ),
      final String _ => strings.pick(
        '${p.newSinceVerdict} nya sedan bedömningen',
        '${p.newSinceVerdict} new since the verdict',
      ),
      null => switch (p.level) {
        PatternLevel.pattern => strings.pick(
          'Möjligt mönster – inte verifierat',
          'Possible pattern – not verified',
        ),
        PatternLevel.possible => strings.pick(
          'Möjligen återkommande',
          'Possibly recurring',
        ),
        PatternLevel.single => strings.pick('Enstaka', 'Single'),
      },
    };
    final phase = patternPhaseLabel(p.phase)?.of(swedish: swedish);
    final periodText = periods > 1 && p.byPeriod.length > 1
        ? (p.byPeriod.keys.toList()..sort())
              .map(
                (period) =>
                    '${_LiveScoreboard._period(period, periods, strings)}: ${p.byPeriod[period]}',
              )
              .join(' · ')
        : null;
    final confirmed =
        p.verdict == PatternVerdict.confirmed && p.newSinceVerdict == 0;
    return Card(
      key: Key('analysis-pattern-${p.key}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (p.highPriority)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.priority_high,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                  ),
                Expanded(
                  child: Text(
                    p.label.of(swedish: swedish),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                status,
                if (p.combination)
                  strings.pick(
                    'Samband funnet automatiskt',
                    'Connection found automatically',
                  ),
                ?phase,
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: confirmed
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                strings.pick('${p.count} gånger', '${p.count} times'),
                if (p.recentCount > 0 && p.recentCount < p.count)
                  strings.pick(
                    '${p.recentCount} senaste 15 min',
                    '${p.recentCount} in the last 15 min',
                  ),
                if (p.minutes.isNotEmpty) p.minutes.join(' '),
              ].join(' · '),
              key: Key('analysis-pattern-count-${p.key}'),
            ),
            ?(periodText == null ? null : Text(periodText)),
            if (onJudge != null)
              Wrap(
                spacing: 4,
                children: [
                  if (!confirmed)
                    TextButton.icon(
                      key: Key('analysis-pattern-confirm-${p.key}'),
                      onPressed: () => onJudge!(PatternVerdict.confirmed),
                      icon: const Icon(Icons.check),
                      label: Text(strings.pick('Bekräfta', 'Confirm')),
                    ),
                  if (p.open && !confirmed)
                    TextButton.icon(
                      key: Key('analysis-pattern-dismiss-${p.key}'),
                      onPressed: () => onJudge!(PatternVerdict.dismissed),
                      icon: const Icon(Icons.close),
                      label: Text(strings.pick('Avfärda', 'Dismiss')),
                    ),
                  if (confirmed)
                    TextButton.icon(
                      key: Key('analysis-pattern-outdated-${p.key}'),
                      onPressed: () => onJudge!(PatternVerdict.outdated),
                      icon: const Icon(Icons.history_toggle_off),
                      label: Text(
                        strings.pick(
                          'Inte längre aktuellt',
                          'No longer current',
                        ),
                      ),
                    ),
                  if (onAdjust != null && p.open)
                    TextButton.icon(
                      key: Key('analysis-pattern-adjust-${p.key}'),
                      onPressed: onAdjust,
                      icon: const Icon(Icons.flag_outlined),
                      label: Text(strings.pick('Justering', 'Adjustment')),
                    ),
                  if (onUndoVerdict != null)
                    TextButton(
                      key: Key('analysis-pattern-undo-${p.key}'),
                      onPressed: onUndoVerdict,
                      child: Text(
                        strings.pick('Ångra bedömning', 'Undo verdict'),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
