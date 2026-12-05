part of '../../app/teamzone_app.dart';

/// Taktik: the instructions that apply now and those proposed (2c), then
/// the responses the registrations make relevant, each marked as a
/// suggestion with the observations behind it. "Inte nu" sets one aside
/// until the behaviour keeps happening; "Gör till justering" makes it an
/// adjustment. The response bank (general, club, team) is a tap away.
class _AnalysisTactics extends StatelessWidget {
  const _AnalysisTactics({super.key, required this.sync, required this.match});
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;

  Future<void> _judge(
    ResponseSuggestion suggestion,
    String status,
    bool swedish,
  ) => sync.record(
    responseVerdictItem(
      id: newAnalysisId(),
      suggestion: suggestion,
      status: status,
      time: analysisTimeNow(match()),
      now: DateTime.now(),
      swedish: swedish,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final analysis = sync.analysis;
    final suggestions = suggestResponses(
      analysis,
      responsesFor(analysis),
      nowSeconds: analysisTimeNow(match()).elapsedSeconds,
    );
    final open = suggestions.where((s) => s.open).toList();
    final setAside = suggestions
        .where((s) => !s.open && s.adjustment == null)
        .toList();
    final profile = AnalysisProfile(analysis.profile);
    Widget card(ResponseSuggestion suggestion) => _ResponseCard(
      suggestion: suggestion,
      profile: profile,
      onNotNow: analysis.canEdit && suggestion.open
          ? () => _judge(suggestion, 'dismissed', swedish)
          : null,
      onUndo: analysis.canEdit && suggestion.verdictItem != null
          ? () => sync.voidItem(suggestion.verdictItem!)
          : null,
      onAdopt: analysis.canEdit && suggestion.open
          ? () => _newAdjustment(
              context,
              sync,
              match,
              _AdjustmentSeed.fromResponse(
                suggestion.response,
                origin: AdjustmentOrigin.suggestion,
                swedish: swedish,
                relatedIds: suggestion.observationIds,
                highPriority: suggestion.highPriority,
              ),
            )
          : null,
      onAdapt:
          suggestion.response.source != ResponseSource.team &&
              (analysis.canDecide || analysis.canManageClubResponses)
          ? () => _editResponse(context, sync, base: suggestion.response)
          : null,
    );
    return ListView(
      key: const Key('analysis-tactics'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          children: [
            if (analysis.canEdit)
              FilledButton.tonalIcon(
                key: const Key('analysis-adjustment-new'),
                onPressed: () => _newAdjustment(
                  context,
                  sync,
                  match,
                  const _AdjustmentSeed(origin: AdjustmentOrigin.manual),
                ),
                icon: const Icon(Icons.add),
                label: Text(strings.pick('Ny justering', 'New adjustment')),
              ),
            TextButton.icon(
              key: const Key('analysis-summary-open'),
              onPressed: () => _showAnalysisSummary(context, sync, match),
              icon: const Icon(Icons.summarize_outlined),
              label: Text(strings.pick('Sammanställning', 'Summary')),
            ),
            TextButton.icon(
              key: const Key('analysis-response-bank-open'),
              onPressed: () => _showResponseBank(context, sync, match: match),
              icon: const Icon(Icons.library_books_outlined),
              label: Text(strings.pick('Responsbank', 'Response bank')),
            ),
            TextButton.icon(
              key: const Key('analysis-play-idea-open'),
              onPressed: () => _showPlayIdea(context, sync),
              icon: const Icon(Icons.sports_outlined),
              label: Text(strings.pick('Lagets spelidé', 'Play idea')),
            ),
          ],
        ),
        ..._adjustmentSections(context, sync, match, finished: false),
        ..._preparedSection(context, sync, match),
        _AnalysisSectionTitle(
          icon: Icons.lightbulb_outline,
          text: strings.pick('Förslag', 'Suggestions'),
        ),
        Text(
          strings.pick(
            'Förslagen bygger på registreringarna och är inte verifierade. '
                'Det är ledarna som bedömer.',
            'Suggestions come from the registrations and are not verified. '
                'The leaders judge.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (open.isEmpty)
          Text(
            strings.pick(
              'Inga förslag än. De kommer när observationer upprepas.',
              'No suggestions yet. They come when observations repeat.',
            ),
            key: const Key('analysis-suggestions-none'),
          )
        else
          for (final suggestion in open) card(suggestion),
        if (setAside.isNotEmpty)
          ExpansionTile(
            key: const Key('analysis-suggestions-set-aside'),
            tilePadding: EdgeInsets.zero,
            title: Text(
              strings.pick(
                'Inte nu (${setAside.length})',
                'Not now (${setAside.length})',
              ),
            ),
            children: [for (final suggestion in setAside) card(suggestion)],
          ),
        ..._adjustmentSections(context, sync, match, finished: true),
      ],
    );
  }
}

String _responseSourceText(String source, AppStrings strings) =>
    switch (source) {
      ResponseSource.team => strings.pick('Lagets', "Team's"),
      ResponseSource.club => strings.pick('Klubbens', "Club's"),
      _ => 'TeamZone',
    };

class _ResponseCard extends StatelessWidget {
  const _ResponseCard({
    required this.suggestion,
    required this.profile,
    required this.onNotNow,
    required this.onUndo,
    required this.onAdapt,
    required this.onAdopt,
  });
  final ResponseSuggestion suggestion;
  final AnalysisProfile profile;
  final VoidCallback? onNotNow, onUndo, onAdapt, onAdopt;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final s = suggestion;
    final r = s.response;
    String? text(AnalysisLabel? label) {
      final value = label?.of(swedish: swedish).trim();
      return value == null || value.isEmpty ? null : value;
    }

    final more = [
      if (text(r.description) case final value?)
        (strings.pick('Beskrivning', 'Description'), value),
      if (text(r.positions) case final value?)
        (strings.pick('Berörda', 'Who'), value),
      if (text(r.effect) case final value?)
        (strings.pick('Förväntad effekt', 'Expected effect'), value),
      if (text(r.risks) case final value?)
        (
          strings.pick('Risker och förutsättningar', 'Risks and conditions'),
          value,
        ),
      if (text(r.evaluate) case final value?)
        (strings.pick('Utvärdera', 'Evaluate'), value),
      // The team's principle it serves (its play idea, step 3d).
      for (final principle in PlayIdea.fromProfile(profile.json).principles)
        if (principle.id == r.principle)
          (strings.pick('Spelprincip', 'Principle'), principle.text),
    ];
    return Card(
      key: Key('analysis-response-${r.key}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (s.highPriority)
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
                    r.name.of(swedish: swedish),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (text(r.command) case final command?)
                  Chip(
                    label: Text(command),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            Text(
              [
                strings.pick(
                  'Förslag – ej verifierat',
                  'Suggestion – not verified',
                ),
                r.insight == ResponseInsight.threat
                    ? strings.pick('Hot', 'Threat')
                    : strings.pick('Möjlighet', 'Opportunity'),
                _responseSourceText(r.source, strings),
                if (s.verdict != null && s.newSinceVerdict > 0)
                  strings.pick(
                    '${s.newSinceVerdict} nya sedan Inte nu',
                    '${s.newSinceVerdict} new since Not now',
                  ),
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.pick('Underlag', 'Basis'),
              style: theme.textTheme.labelMedium,
            ),
            for (final entry in s.counts.entries)
              Text(
                [
                  '${entry.value}× '
                      '${profile.definition(entry.key)?.label.of(swedish: swedish) ?? entry.key}',
                  if (s.confirmedPatterns.contains(entry.key))
                    strings.pick('bekräftat mönster', 'confirmed pattern'),
                ].join(' · '),
              ),
            if (s.minutes.isNotEmpty)
              Text(
                s.minutes.join(' '),
                key: Key('analysis-response-minutes-${r.key}'),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 6),
            Text(r.action.of(swedish: swedish)),
            if (more.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                dense: true,
                title: Text(strings.pick('Mer', 'More')),
                children: [
                  for (final (label, value) in more)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$label: ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextSpan(text: value),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            Wrap(
              spacing: 4,
              children: [
                if (onAdopt != null)
                  FilledButton.tonalIcon(
                    key: Key('analysis-response-adopt-${r.key}'),
                    onPressed: onAdopt,
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(
                      strings.pick(
                        'Gör till justering',
                        'Make it an adjustment',
                      ),
                    ),
                  ),
                if (onNotNow != null)
                  TextButton.icon(
                    key: Key('analysis-response-dismiss-${r.key}'),
                    onPressed: onNotNow,
                    icon: const Icon(Icons.do_not_disturb_on_outlined),
                    label: Text(strings.pick('Inte nu', 'Not now')),
                  ),
                if (onUndo != null)
                  TextButton(
                    key: Key('analysis-response-undo-${r.key}'),
                    onPressed: onUndo,
                    child: Text(strings.pick('Ångra', 'Undo')),
                  ),
                if (onAdapt != null)
                  TextButton.icon(
                    key: Key('analysis-response-adapt-${r.key}'),
                    onPressed: onAdapt,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(strings.pick('Anpassa', 'Adapt')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
