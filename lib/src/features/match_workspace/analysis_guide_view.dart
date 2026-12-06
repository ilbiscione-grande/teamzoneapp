part of '../../app/teamzone_app.dart';

/// This device's order, skipped questions and the question gone back to,
/// for the guided start. Kept while Analys is open (also when the guide is
/// closed and opened again).
class _GuideMemory {
  List<String>? order;
  final skipped = <String>{};

  /// A question gone back to with the arrow (null: the next unanswered).
  String? revisit;
}

/// Guidad matchstart: one short question, large answers, nothing else to
/// read. An answer registers at once and the next question follows; Vet
/// inte än asks it again later, Hoppa över leaves it. The arrow goes back
/// to earlier questions, where a tap on another answer changes it (the
/// guide's earlier answer is taken back, nothing is added). At the end the
/// opponent picture, where every answer can be changed the same way.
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
  final _GuideMemory memory;

  @override
  State<_AnalysisGuide> createState() => _AnalysisGuideState();
}

class _AnalysisGuideState extends State<_AnalysisGuide> {
  _GuideMemory get _memory => widget.memory;
  AnalysisSync get _sync => widget.sync;

  /// Chooses [key]: registers it, or changes the guide's earlier answer to
  /// it. The answer already chosen is left as it is.
  Future<void> _choose(
    GuideQuestion question,
    String key, {
    bool remove = false,
  }) async {
    unawaited(HapticFeedback.selectionClick());
    final analysis = _sync.analysis;
    _memory.skipped.remove(question.id);
    if (question.formationPhase case final phase?) {
      if (!guideSelected(question, analysis).contains(key)) {
        await _sync.recordStructure(phase, key, match: widget.match());
      }
    } else {
      final change = guideChoose(question, analysis, key, remove: remove);
      for (final item in change.voided) {
        await _sync.voidItem(item);
      }
      final definition = observationByKey(key);
      if (change.add && definition != null) {
        await _sync.observe(
          definition,
          match: widget.match(),
          detail: guideDetail,
        );
      }
    }
    // A changed answer: back to where the guide stands.
    if (mounted && _memory.revisit == question.id) {
      setState(() => _memory.revisit = null);
    }
  }

  /// The question after [id] in this device's order, while it is answered
  /// (otherwise the guide's own next question takes over).
  String? _after(String id) {
    final questions = guideOrdered(_memory.order);
    final at = questions.indexWhere((question) => question.id == id);
    if (at < 0 || at + 1 >= questions.length) return null;
    final next = questions[at + 1];
    final answered =
        _memory.skipped.contains(next.id) ||
        guideAnsweredOf(next, _sync.analysis) != null;
    return answered ? next.id : null;
  }

  /// Back one question from [shownId] (the last one from the picture).
  void _back(String? shownId) {
    final questions = guideOrdered(_memory.order);
    final at = shownId == null
        ? questions.length
        : questions.indexWhere((question) => question.id == shownId);
    if (at <= 0) return;
    setState(() => _memory.revisit = questions[at - 1].id);
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _sync.analysis;
    final progress = guideProgress(
      analysis,
      order: _memory.order,
      skipped: _memory.skipped,
    );
    final revisit = guideQuestions
        .where((question) => question.id == _memory.revisit)
        .firstOrNull;
    final shown = revisit ?? progress.current;
    final first = guideOrdered(_memory.order).first;
    final strings = AppStrings.of(context);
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
          child: shown == null
              ? _picture(context, analysis)
              : _question(context, shown, analysis),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              if (shown?.id != first.id) ...[
                IconButton.outlined(
                  key: const Key('analysis-guide-back'),
                  tooltip: strings.pick('Föregående', 'Previous'),
                  onPressed: () => _back(shown?.id),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 8),
              ],
              if (shown != null && revisit != null) ...[
                const Spacer(),
                IconButton.outlined(
                  key: const Key('analysis-guide-forward'),
                  tooltip: strings.pick('Nästa', 'Next'),
                  onPressed: () =>
                      setState(() => _memory.revisit = _after(shown.id)),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ] else if (shown != null) ...[
                Expanded(
                  child: OutlinedButton(
                    key: const Key('analysis-guide-later'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => setState(
                      () => _memory.order = guideDefer(_memory.order, shown.id),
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
                        setState(() => _memory.skipped.add(shown.id)),
                    child: Text(strings.pick('Hoppa över', 'Skip')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// The answers of [question], as (key, text).
  List<({String key, String label})> _answers(
    GuideQuestion question,
    bool swedish,
  ) => question.isFormation
      ? [
          for (final formation in analysisFormationsFor(widget.format))
            (key: formation, label: formation),
        ]
      : [
          for (final answer in question.answers)
            (key: answer.key, label: answer.label.of(swedish: swedish)),
        ];

  Widget _question(
    BuildContext context,
    GuideQuestion question,
    MatchAnalysis analysis,
  ) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final canEdit = analysis.canEdit;
    final selected = guideSelected(question, analysis);
    final style = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );
    Widget button(({String key, String label}) answer, double height) {
      final chosen = selected.contains(answer.key);
      final onPressed = canEdit
          ? () => unawaited(_choose(question, answer.key))
          : null;
      final child = Text(
        answer.label,
        style: chosen
            ? style?.copyWith(color: theme.colorScheme.onPrimary)
            : style,
        textAlign: TextAlign.center,
      );
      final buttonStyle = FilledButton.styleFrom(
        minimumSize: Size.fromHeight(height),
      );
      // The answer given is filled; another is a tap away.
      return chosen
          ? FilledButton.icon(
              key: Key('analysis-guide-answer-${answer.key}'),
              style: buttonStyle,
              onPressed: onPressed,
              icon: const Icon(Icons.check),
              label: child,
            )
          : FilledButton.tonal(
              key: Key('analysis-guide-answer-${answer.key}'),
              style: buttonStyle,
              onPressed: onPressed,
              child: child,
            );
    }

    final answers = _answers(question, swedish);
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

  /// Motståndarbilden: every question with its answers; the chosen one is
  /// marked, a tap on another changes it, a tap on the chosen one takes it
  /// back. The formation opens its question.
  Widget _picture(BuildContext context, MatchAnalysis analysis) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final canEdit = analysis.canEdit;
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
        for (final question in guideQuestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question.title.of(swedish: swedish),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: question.isFormation
                      ? [
                          ActionChip(
                            key: const Key('analysis-guide-change-formation'),
                            avatar: const Icon(Icons.edit, size: 18),
                            label: Text(
                              guideSelected(question, analysis).isEmpty
                                  ? '–'
                                  : guideSelected(
                                      question,
                                      analysis,
                                    ).join(', '),
                              style: theme.textTheme.titleMedium,
                            ),
                            onPressed: canEdit
                                ? () => setState(
                                    () => _memory.revisit = question.id,
                                  )
                                : null,
                          ),
                        ]
                      : [
                          for (final answer in question.answers)
                            ChoiceChip(
                              key: Key('analysis-guide-pick-${answer.key}'),
                              label: Text(
                                answer.label.of(swedish: swedish),
                                style: theme.textTheme.titleMedium,
                              ),
                              selected: guideSelected(
                                question,
                                analysis,
                              ).contains(answer.key),
                              onSelected: canEdit
                                  ? (on) => unawaited(
                                      _choose(
                                        question,
                                        answer.key,
                                        remove: !on,
                                      ),
                                    )
                                  : null,
                            ),
                        ],
                ),
              ],
            ),
          ),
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
