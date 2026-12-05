part of '../../app/teamzone_app.dart';

/// Guidad matchstart: one short question, large answers, nothing else to
/// read. An answer registers at once and the next question follows; Vet
/// inte än asks it again later, Hoppa över leaves it. At the end the
/// opponent picture, where a tap on an answer registers it again (a
/// repeat, so a pattern rather than one look).
/// This device's order and skipped questions for the guided start.
class _GuideMemory {
  List<String>? order;
  final skipped = <String>{};
}

class _AnalysisGuide extends StatefulWidget {
  const _AnalysisGuide({
    required this.sync,
    required this.match,
    required this.format,
    required this.onFree,
    required this.memory,
  });
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;
  final String? format;

  /// Fri registrering: the full Analys from here on, on this device.
  final VoidCallback onFree;

  /// Vet inte än and Hoppa över, kept while Analys is open (also when the
  /// guide is closed and opened again).
  final _GuideMemory memory;

  @override
  State<_AnalysisGuide> createState() => _AnalysisGuideState();
}

class _AnalysisGuideState extends State<_AnalysisGuide> {
  _GuideMemory get _memory => widget.memory;

  /// The last answer given here, for Ångra.
  AnalysisItem? _last;

  AnalysisSync get _sync => widget.sync;

  Future<void> _answer(GuideQuestion question, String key) async {
    unawaited(HapticFeedback.selectionClick());
    final AnalysisItem item;
    if (question.formationPhase case final phase?) {
      item = await _sync.recordStructure(phase, key, match: widget.match());
    } else {
      final definition = observationByKey(key);
      if (definition == null) return;
      item = await _sync.observe(definition, match: widget.match());
    }
    if (mounted) setState(() => _last = item);
  }

  Future<void> _undo() async {
    final item = _sync.analysis.items[_last?.id];
    if (item == null) return;
    await _sync.voidItem(item);
    if (mounted) setState(() => _last = null);
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _sync.analysis;
    final progress = guideProgress(
      analysis,
      order: _memory.order,
      skipped: _memory.skipped,
    );
    final strings = AppStrings.of(context);
    final undo = analysis.items[_last?.id]?.isActive ?? false;
    return Column(
      key: const Key('analysis-guide'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    key: const Key('analysis-guide-progress'),
                    value: progress.total == 0
                        ? 1
                        : progress.done / progress.total,
                    minHeight: 8,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text('${progress.done}/${progress.total}'),
              TextButton(
                key: const Key('analysis-guide-free'),
                onPressed: widget.onFree,
                child: Text(strings.pick('Fri registrering', 'Free entry')),
              ),
            ],
          ),
        ),
        Expanded(
          child: progress.current == null
              ? _picture(context, analysis)
              : _question(context, progress.current!),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              if (progress.current case final question?) ...[
                Expanded(
                  child: OutlinedButton(
                    key: const Key('analysis-guide-later'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => setState(
                      () => _memory.order = guideDefer(
                        _memory.order,
                        question.id,
                      ),
                    ),
                    child: Text(strings.pick('Vet inte än', 'Not yet')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('analysis-guide-skip'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () =>
                        setState(() => _memory.skipped.add(question.id)),
                    child: Text(strings.pick('Hoppa över', 'Skip')),
                  ),
                ),
              ],
              if (undo) ...[
                const SizedBox(width: 8),
                IconButton.outlined(
                  key: const Key('analysis-guide-undo'),
                  tooltip: strings.pick('Ångra', 'Undo'),
                  onPressed: _undo,
                  icon: const Icon(Icons.undo),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _question(BuildContext context, GuideQuestion question) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final canEdit = _sync.analysis.canEdit;
    final answers = question.isFormation
        ? [
            for (final formation in analysisFormationsFor(widget.format))
              (key: formation, label: formation),
          ]
        : [
            for (final answer in question.answers)
              (key: answer.key, label: answer.label.of(swedish: swedish)),
          ];
    final style = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );
    Widget button(({String key, String label}) answer, double height) =>
        FilledButton.tonal(
          key: Key('analysis-guide-answer-${answer.key}'),
          style: FilledButton.styleFrom(minimumSize: Size.fromHeight(height)),
          onPressed: canEdit
              ? () => unawaited(_answer(question, answer.key))
              : null,
          child: Text(answer.label, style: style, textAlign: TextAlign.center),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      children: [
        Text(
          question.title.of(swedish: swedish),
          key: const Key('analysis-guide-question'),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 20),
        if (question.isFormation)
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.8,
            children: [for (final answer in answers) button(answer, 56)],
          )
        else
          for (final answer in answers)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: button(answer, 76),
            ),
      ],
    );
  }

  /// Motståndarbilden: every answer, one row per question.
  Widget _picture(BuildContext context, MatchAnalysis analysis) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final picture = guidePicture(analysis);
    return ListView(
      key: const Key('analysis-guide-picture'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      children: [
        Text(
          strings.pick('Motståndarbilden', 'The opponent'),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        for (final answered in picture)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    answered.question.title.of(swedish: swedish),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final given in answered.labels)
                        ActionChip(
                          key: Key('analysis-guide-again-${given.key}'),
                          label: Text(
                            given.count > 1
                                ? '${given.label.of(swedish: swedish)} ×${given.count}'
                                : given.label.of(swedish: swedish),
                            style: theme.textTheme.titleMedium,
                          ),
                          // A formation changes on Observera; an
                          // observation is seen again with a tap.
                          onPressed: given.key == null || !analysis.canEdit
                              ? null
                              : () => unawaited(
                                  _answer(answered.question, given.key!),
                                ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (picture.isEmpty)
          Text(strings.pick('Inget besvarat.', 'Nothing answered.')),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('analysis-guide-done'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: widget.onFree,
          child: Text(strings.pick('Fri registrering', 'Free entry')),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('analysis-guide-summary'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: () => _showAnalysisSummary(
            context,
            _sync,
            widget.match,
            scope: const SummaryScope.soFar(),
          ),
          child: Text(strings.pick('Sammanfatta', 'Summarise')),
        ),
      ],
    );
  }
}
