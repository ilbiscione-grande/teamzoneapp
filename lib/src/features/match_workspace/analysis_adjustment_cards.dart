part of '../../app/teamzone_app.dart';

/// One adjustment on Taktik: the instruction, its status, who and what,
/// the latest evaluation and, once it applies, the registrations before
/// and after it. Quick evaluation is one tap; the status moves on for
/// those who decide.
class _AdjustmentCard extends StatelessWidget {
  const _AdjustmentCard({
    required this.view,
    required this.sync,
    required this.match,
  });
  final AdjustmentView view;
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;

  Future<void> _setStatus(String status) => sync.update(
    view.item,
    statusChange(view.item, status, analysisTimeNow(match())),
  );

  Future<void> _quick(String result) => sync.record(
    evaluationItem(
      id: newAnalysisId(),
      adjustment: view.item,
      result: result,
      time: analysisTimeNow(match()),
      now: DateTime.now(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final analysis = sync.analysis;
    final item = view.item;
    final status = view.status;
    final id = item.id;
    final canEdit = analysis.canEdit;
    final canDecide = canEdit && analysis.canDecide;
    final current = AdjustmentStatus.isCurrent(status);
    final latest = view.latest;
    final response = item.definitionSnapshot['response'] as String?;
    final triggers = [
      for (final response in responsesFor(analysis))
        if (response.key == item.definitionKey) ...response.triggers,
    ];
    final comparison = current
        ? compareAround(
            analysis,
            view,
            nowSeconds: analysisTimeNow(match()).elapsedSeconds ?? 0,
            triggers: triggers,
          )
        : null;
    // Windows counting the same before and after: shares, as a correlation.
    final windows = compareWindows(
      analysis,
      view,
      nowSeconds: analysisTimeNow(match()).elapsedSeconds,
    );
    final lines = [
      if (item.detail['positions'] case final String text)
        strings.pick('Berörda: $text', 'Who: $text'),
      if (item.detail['effect'] case final String text)
        strings.pick('Förväntad effekt: $text', 'Expected effect: $text'),
      if (item.detail['responsible'] case final String text)
        strings.pick('Ansvarig: $text', 'Responsible: $text'),
      if (response != null) strings.pick('Från: $response', 'From: $response'),
    ];
    return Card(
      key: Key('analysis-adjustment-$id'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.detail['priority'] == 'high')
                  Padding(
                    padding: const EdgeInsets.only(right: 6, top: 2),
                    child: Icon(
                      Icons.priority_high,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                  ),
                Expanded(
                  child: Text(
                    view.instruction,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (canDecide)
                  PopupMenuButton<String>(
                    key: Key('analysis-adjustment-status-$id'),
                    tooltip: strings.pick('Ändra status', 'Change status'),
                    onSelected: _setStatus,
                    itemBuilder: (context) => [
                      for (final next in AdjustmentStatus.all)
                        if (next != status)
                          PopupMenuItem(
                            key: Key('analysis-adjustment-set-$next-$id'),
                            value: next,
                            child: Text(
                              AdjustmentStatus.labels[next]!.of(
                                swedish: swedish,
                              ),
                            ),
                          ),
                    ],
                  ),
              ],
            ),
            Text(
              [
                AdjustmentStatus.labels[status]?.of(swedish: swedish) ?? status,
                if (item.displayMinute != null) "${item.displayMinute}'",
                if (current && view.startedMinute != null)
                  strings.pick(
                    "gäller sedan ${view.startedMinute}'",
                    "applies since ${view.startedMinute}'",
                  ),
                ?item.createdByName,
              ].join(' · '),
              key: Key('analysis-adjustment-state-$id'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: current
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            for (final line in lines)
              Text(line, style: theme.textTheme.bodySmall),
            if (latest != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [
                    strings.pick('Utvärdering', 'Evaluation'),
                    EvaluationResult.labels[latest.status]?.of(
                          swedish: swedish,
                        ) ??
                        '',
                    if (latest.displayMinute != null)
                      "${latest.displayMinute}'",
                    if (latest.detail['decision'] case final String decision)
                      EvaluationDecision.labels[decision]?.of(
                            swedish: swedish,
                          ) ??
                          decision,
                    if (latest.detail['unwanted'] == true)
                      strings.pick(
                        'oönskade konsekvenser',
                        'unwanted consequences',
                      ),
                    if (latest.detail['note'] case final String note) note,
                  ].join(' · '),
                  key: Key('analysis-adjustment-evaluation-$id'),
                ),
              ),
            if (comparison != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [
                    strings.pick(
                      'Före: ${comparison.before} på ${comparison.beforeMinutes} min',
                      'Before: ${comparison.before} in ${comparison.beforeMinutes} min',
                    ),
                    strings.pick(
                      'Efter: ${comparison.after} på ${comparison.afterMinutes} min',
                      'After: ${comparison.after} in ${comparison.afterMinutes} min',
                    ),
                    if (comparison.uncertain)
                      strings.pick(
                        'osäkert, kort tid eller få registreringar',
                        'uncertain, short time or few registrations',
                      ),
                  ].join(' · '),
                  key: Key('analysis-adjustment-compare-$id'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (windows != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${strings.pick('Fönster före/efter', 'Windows before/after')}: '
                  '${windowComparisonLine(windows, swedish: swedish)}',
                  key: Key('analysis-adjustment-windows-$id'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            Wrap(
              spacing: 4,
              runSpacing: 0,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (current && canEdit) ...[
                  for (final result in EvaluationResult.quick)
                    TextButton(
                      key: Key('analysis-adjustment-eval-$result-$id'),
                      onPressed: () => _quick(result),
                      child: Text(switch (result) {
                        EvaluationResult.working => strings.pick(
                          'Fungerar',
                          'Working',
                        ),
                        EvaluationResult.partly => strings.pick(
                          'Delvis',
                          'Partly',
                        ),
                        EvaluationResult.notWorking => strings.pick(
                          'Inte',
                          'Not',
                        ),
                        _ => strings.pick('För tidigt', 'Too early'),
                      }),
                    ),
                  IconButton(
                    key: Key('analysis-adjustment-evaluate-$id'),
                    tooltip: strings.pick('Utvärdera mer', 'Evaluate more'),
                    onPressed: () =>
                        _evaluateAdjustment(context, sync, match, view),
                    icon: const Icon(Icons.rate_review_outlined),
                  ),
                ],
                if (AdjustmentStatus.isPending(status) && canDecide) ...[
                  if (status == AdjustmentStatus.proposed)
                    TextButton(
                      key: Key('analysis-adjustment-decide-$id'),
                      onPressed: () => _setStatus(AdjustmentStatus.decided),
                      child: Text(strings.pick('Besluta', 'Decide')),
                    ),
                  FilledButton.tonal(
                    key: Key('analysis-adjustment-communicate-$id'),
                    onPressed: () => _setStatus(AdjustmentStatus.communicated),
                    child: Text(strings.pick('Kommunicerad', 'Communicated')),
                  ),
                ],
                if (AdjustmentStatus.isPending(status) && !canDecide)
                  Text(
                    strings.pick('Väntar på beslut', 'Waiting for a decision'),
                    style: theme.textTheme.bodySmall,
                  ),
                if (canEdit &&
                    (status == AdjustmentStatus.proposed || canDecide))
                  TextButton(
                    key: Key('analysis-adjustment-undo-$id'),
                    onPressed: () => sync.voidItem(item),
                    child: Text(strings.pick('Ångra', 'Undo')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Aktiva instruktioner and Föreslagna, at the top of Taktik; closed and
/// replaced ones folded away at the bottom.
List<Widget> _adjustmentSections(
  BuildContext context,
  AnalysisSync sync,
  MatchSnapshot? Function() match, {
  required bool finished,
}) {
  final strings = AppStrings.of(context);
  final all = adjustmentsOf(sync.analysis);
  Widget card(AdjustmentView view) =>
      _AdjustmentCard(view: view, sync: sync, match: match);
  if (finished) {
    final done = all
        .where(
          (view) =>
              view.status == AdjustmentStatus.closed ||
              view.status == AdjustmentStatus.replaced,
        )
        .toList();
    if (done.isEmpty) return const [];
    return [
      ExpansionTile(
        key: const Key('analysis-adjustments-finished'),
        tilePadding: EdgeInsets.zero,
        title: Text(
          strings.pick(
            'Avslutade och ersatta (${done.length})',
            'Closed and replaced (${done.length})',
          ),
        ),
        children: [for (final view in done.reversed) card(view)],
      ),
    ];
  }
  final current = all
      .where((view) => AdjustmentStatus.isCurrent(view.status))
      .toList();
  final pending = all
      .where((view) => AdjustmentStatus.isPending(view.status))
      .toList();
  return [
    _AnalysisSectionTitle(
      icon: Icons.flag_outlined,
      text: strings.pick('Aktiva instruktioner', 'Active instructions'),
    ),
    if (current.isEmpty)
      Text(
        strings.pick(
          'Ingen instruktion är kommunicerad än.',
          'No instruction has been communicated yet.',
        ),
        key: const Key('analysis-adjustments-none'),
      )
    else ...[
      for (final view in current.reversed) card(view),
      Text(
        strings.pick(
          'Före och efter räknar registreringar. Det säger inte att '
              'justeringen orsakade en förändring.',
          'Before and after count registrations. They do not say the '
              'adjustment caused a change.',
        ),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
    if (pending.isNotEmpty) ...[
      _AnalysisSectionTitle(
        icon: Icons.pending_actions_outlined,
        text: strings.pick('Föreslagna och beslutade', 'Proposed and decided'),
      ),
      for (final view in pending.reversed) card(view),
    ],
  ];
}
