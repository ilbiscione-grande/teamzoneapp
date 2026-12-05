part of '../../app/teamzone_app.dart';

/// Taktisk analys in Efteranalys (step 3b): the periods side by side, the
/// opponent's structures over the match, the messages given during it, the
/// adjustments with their evaluations and the head coach's conclusions,
/// plus the whole of it as an A4 PDF. Shown only to those the server lets
/// read the analysis; players never see it.
class _TacticalReview extends StatefulWidget {
  const _TacticalReview({
    super.key,
    required this.eventId,
    required this.calendar,
    required this.snapshot,
    required this.sides,
    required this.opponentName,
  });
  final String eventId;
  final CalendarServices calendar;
  final MatchSnapshot snapshot;
  final _MatchSides sides;
  final String opponentName;

  @override
  State<_TacticalReview> createState() => _TacticalReviewState();
}

class _TacticalReviewState extends State<_TacticalReview> {
  AnalysisSync? _sync;
  final _text = {
    for (final key in ReviewConclusion.all) key: TextEditingController(),
  };

  /// The revision the fields were filled from (null until the analysis
  /// is read) and what they were filled with.
  int? _filledFrom;
  Map<String, String> _filled = const {};
  var _saving = false, _exporting = false;

  @override
  void initState() {
    super.initState();
    final services = matchAnalysisOf(widget.calendar);
    if (services == null) return;
    final sync = AnalysisSync(
      eventId: widget.eventId,
      services: services,
      store: const SharedPreferencesAnalysisStore(),
    )..addListener(_changed);
    _sync = sync;
    unawaited(
      sync.open().catchError(
        (Object error) => AppErrors.caught('analysis_review.open', error),
      ),
    );
  }

  @override
  void dispose() {
    _sync
      ?..removeListener(_changed)
      ..dispose();
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final sync = _sync!;
    // Fill the fields from what is saved once it is read, and again when
    // someone else saves while nothing is typed here.
    if (sync.loaded) {
      final saved = savedReview(sync.analysis);
      final revision = saved?.revision ?? 0;
      if (_filledFrom == null || (revision != _filledFrom && !_dirty)) {
        _fill(saved);
      }
    }
    setState(() {});
  }

  void _fill(AnalysisItem? saved) {
    _filled = {
      for (final key in ReviewConclusion.all)
        key: '${saved?.detail[key] ?? ''}',
    };
    for (final key in ReviewConclusion.all) {
      _text[key]!.text = _filled[key]!;
    }
    _filledFrom = saved?.revision ?? 0;
  }

  /// Something typed here that is not saved.
  bool get _dirty => ReviewConclusion.all.any(
    (key) => _text[key]!.text.trim() != (_filled[key] ?? '').trim(),
  );

  int get _periods => widget.snapshot.periodMinutes.isEmpty
      ? 2
      : widget.snapshot.periodMinutes.length;

  Future<void> _save(int observations) async {
    final sync = _sync;
    if (sync == null) return;
    final strings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final conclusions = {
      for (final key in ReviewConclusion.all) key: _text[key]!.text,
    };
    setState(() => _saving = true);
    try {
      final saved = savedReview(sync.analysis);
      if (saved == null) {
        await sync.record(
          reviewItem(
            id: newAnalysisId(),
            conclusions: conclusions,
            time: analysisTimeNow(widget.snapshot),
            now: DateTime.now(),
            observationCount: observations,
          ),
        );
      } else {
        await sync.update(saved, {
          'detail': reviewDetail(conclusions, observationCount: observations),
        });
      }
      _filled = {for (final key in ReviewConclusion.all) key: _text[key]!.text};
      _filledFrom = savedReview(sync.analysis)?.revision ?? _filledFrom;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            strings.pick('Slutsatserna är sparade.', 'Conclusions saved.'),
          ),
        ),
      );
    } catch (error) {
      AppErrors.caught('analysis_review.save', error);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            strings.pick(
              'Slutsatserna kunde inte sparas.',
              'The conclusions could not be saved.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _exportPdf() async {
    final sync = _sync;
    if (sync == null) return;
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _exporting = true);
    try {
      final snapshot = widget.snapshot;
      final bytes = await tacticalReviewPdf(
        title:
            '${widget.sides.team} – ${widget.opponentName} '
            '${snapshot.scoreUs}–${snapshot.scoreOpponent}',
        subtitle: strings.pick(
          'Taktisk efteranalys · ${_day(DateTime.now())}',
          'Tactical review · ${_day(DateTime.now())}',
        ),
        sections: reviewSections(
          sync.analysis,
          periods: _periods,
          swedish: swedish,
          nowSeconds: analysisTimeNow(snapshot).elapsedSeconds,
        ),
        emptyText: strings.pick(
          'Ingen taktisk analys registrerad i matchen.',
          'No tactical analysis registered in the match.',
        ),
      );
      final saved = await saveExportFile(
        exportFileName(
          swedish ? 'taktisk-efteranalys' : 'tactical-review',
          'pdf',
        ),
        bytes,
      );
      if (saved) {
        messenger?.showSnackBar(
          SnackBar(content: Text(strings.pick('PDF sparad.', 'PDF saved.'))),
        );
      }
    } catch (error) {
      AppErrors.caught('analysis_review.pdf', error);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            strings.pick(
              'PDF:en kunde inte skapas.',
              'Could not make the PDF.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final sync = _sync;
    if (sync == null || !sync.available) return const SizedBox.shrink();
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final analysis = sync.analysis;
    final comparison = comparePeriods(analysis, periods: _periods);
    final observations = comparison.observations.fold<int>(
      0,
      (sum, count) => sum + count,
    );
    final timeline = structureTimeline(analysis);
    final messages = periodSummaries(analysis);
    final adjustments = adjustmentsOf(analysis);
    final canSave = analysis.canEdit && analysis.canDecide;
    final saved = savedReview(analysis);
    final suggestions = suggestConclusions(
      buildDigest(analysis, responsesFor(analysis), const SummaryScope.soFar()),
      messages,
      swedish: swedish,
    );
    final nothing = comparison.isEmpty && timeline.isEmpty && messages.isEmpty;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Card(
      key: const Key('analysis-review'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.insights_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.pick('Taktisk analys', 'Tactical analysis'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('analysis-review-pdf'),
                  tooltip: strings.pick(
                    'Skriv ut / PDF (A4)',
                    'Print / PDF (A4)',
                  ),
                  onPressed: _exporting ? null : _exportPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                ),
              ],
            ),
            Text(
              strings.pick(
                '$observations observationer · ${adjustments.length} justeringar',
                '$observations observations · ${adjustments.length} adjustments',
              ),
              style: theme.textTheme.bodySmall,
            ),
            if (nothing)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  strings.pick(
                    'Ingen taktisk analys registrerades under matchen. '
                        'Slutsatserna kan skrivas ändå.',
                    'No tactical analysis was registered during the match. '
                        'Conclusions can still be written.',
                  ),
                  key: const Key('analysis-review-empty'),
                ),
              ),
            if (!comparison.isEmpty) ...[
              heading(
                strings.pick('Perioderna jämförda', 'The periods compared'),
              ),
              _ReviewComparison(comparison: comparison, swedish: swedish),
            ],
            if (windowsOf(analysis).isNotEmpty) ...[
              heading(
                strings.pick('Systematiska fönster', 'Systematic windows'),
              ),
              _AnalysisWindowResults(
                analysis: analysis,
                nowSeconds: analysisTimeNow(widget.snapshot).elapsedSeconds,
              ),
            ],
            if (timeline.isNotEmpty) ...[
              heading(
                strings.pick(
                  'Motståndarens struktur över matchen',
                  "The opponent's structure over the match",
                ),
              ),
              for (final entry in timeline.entries)
                _ReviewStructureRow(
                  phase: entry.key,
                  steps: entry.value,
                  swedish: swedish,
                ),
            ],
            if (messages.isNotEmpty) ...[
              heading(
                strings.pick(
                  'Budskap under matchen',
                  'Messages during the match',
                ),
              ),
              for (final item in messages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${item.label(swedish: swedish)}\n',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        for (final key in SummaryMessage.all)
                          if ('${item.detail[key] ?? ''}'.trim() case final text
                              when text.isNotEmpty)
                            TextSpan(
                              text:
                                  '${SummaryMessage.labels[key]!.of(swedish: swedish)}: $text\n',
                            ),
                      ],
                    ),
                  ),
                ),
            ],
            if (adjustments.isNotEmpty) ...[
              heading(
                strings.pick(
                  'Justeringar och utvärdering',
                  'Adjustments and evaluation',
                ),
              ),
              for (final view in adjustments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    [
                      if (view.startedMinute != null) "${view.startedMinute}'",
                      view.instruction,
                      AdjustmentStatus.labels[view.status]?.of(
                            swedish: swedish,
                          ) ??
                          '',
                      if (view.latest case final latest?)
                        EvaluationResult.labels[latest.status]?.of(
                              swedish: swedish,
                            ) ??
                            '',
                    ].where((part) => part.isNotEmpty).join(' · '),
                  ),
                ),
            ],
            heading(strings.pick('Slutsatser', 'Conclusions')),
            if (!canSave && saved == null)
              Text(
                strings.pick(
                  'Huvudtränaren skriver slutsatserna.',
                  'The head coach writes the conclusions.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            if (canSave || saved != null)
              for (final key in ReviewConclusion.all) ...[
                const SizedBox(height: 8),
                TextField(
                  key: Key('analysis-review-$key'),
                  controller: _text[key],
                  enabled: canSave,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: ReviewConclusion.maxLength,
                  decoration: InputDecoration(
                    labelText: ReviewConclusion.labels[key]!.of(
                      swedish: swedish,
                    ),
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
                          key: Key('analysis-review-pick-$key-$i'),
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: Text(text, overflow: TextOverflow.ellipsis),
                          ),
                          onPressed: () => setState(() {
                            final field = _text[key]!;
                            final now = field.text.trim();
                            field.text = now.isEmpty ? text : '$now\n$text';
                          }),
                        ),
                    ],
                  ),
              ],
            if (canSave)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  key: const Key('analysis-review-save'),
                  onPressed: _saving ? null : () => _save(observations),
                  child: Text(
                    strings.pick('Spara slutsatser', 'Save conclusions'),
                  ),
                ),
              ),
            if (saved != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [
                    strings.pick('Sparad', 'Saved'),
                    ?saved.createdByName,
                    if (saved.pending) strings.pick('väntar', 'waiting'),
                  ].join(' · '),
                  key: const Key('analysis-review-saved'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The periods side by side: totals, phases, and the most frequent
/// observations, with how the last period differs from the first.
class _ReviewComparison extends StatelessWidget {
  const _ReviewComparison({required this.comparison, required this.swedish});
  final PeriodComparison comparison;
  final bool swedish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bold = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final periods = comparison.periods;
    String t(String sv, String en) => swedish ? sv : en;

    TableRow row(
      String label,
      List<int> counts, {
      TextStyle? style,
      bool indent = false,
      bool change = false,
    }) {
      final delta = counts.length < 2 ? 0 : counts.last - counts.first;
      return TableRow(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(indent ? 12 : 0, 3, 8, 3),
            child: Text(label, style: style),
          ),
          for (final count in counts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('$count', style: style, textAlign: TextAlign.center),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              !change || delta == 0
                  ? ''
                  : (delta > 0 ? '+$delta' : '−${-delta}'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Table(
          key: const Key('analysis-review-comparison'),
          columnWidths: {
            0: const FlexColumnWidth(),
            for (var i = 1; i <= periods + 1; i++)
              i: const FixedColumnWidth(56),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: theme.dividerColor)),
              ),
              children: [
                const SizedBox.shrink(),
                for (var p = 1; p <= periods; p++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      periodHeading(p, periods, swedish: swedish),
                      style: theme.textTheme.labelSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                Text(
                  t('Skillnad', 'Change'),
                  style: theme.textTheme.labelSmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            row(
              t('Observationer', 'Observations'),
              comparison.observations,
              style: bold,
              change: true,
            ),
            row(
              t('Justeringar', 'Adjustments'),
              comparison.adjustments,
              style: bold,
              change: true,
            ),
            for (final phase in comparison.phases)
              row(phase.label.of(swedish: swedish), phase.counts, change: true),
            for (final item in comparison.rows)
              row(
                item.label.of(swedish: swedish),
                item.counts,
                indent: true,
                style: theme.textTheme.bodySmall,
                change: true,
              ),
          ],
        ),
        if (comparison.withoutPeriod > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t(
                '${comparison.withoutPeriod} observationer saknar period.',
                '${comparison.withoutPeriod} observations have no period.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

/// One phase's structures in match order: the last one still in force.
class _ReviewStructureRow extends StatelessWidget {
  const _ReviewStructureRow({
    required this.phase,
    required this.steps,
    required this.swedish,
  });
  final String phase;
  final List<StructureStep> steps;
  final bool swedish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var label = phase;
    for (final p in [...analysisStructurePhases, ...analysisPhases]) {
      if (p.key == phase) label = p.label.of(swedish: swedish);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, step) in steps.indexed) ...[
                if (i > 0) const Icon(Icons.arrow_forward, size: 14),
                Chip(
                  key: Key('analysis-review-structure-${step.item.id}'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: step.current
                      ? theme.colorScheme.primaryContainer
                      : null,
                  label: Text(
                    [
                      step.formation,
                      if (step.minute != null) "${step.minute}'",
                    ].join(' · '),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
