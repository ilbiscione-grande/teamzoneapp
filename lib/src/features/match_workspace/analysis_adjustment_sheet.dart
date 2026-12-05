part of '../../app/teamzone_app.dart';

/// What an adjustment starts from: an observation, a pattern, a
/// suggestion, the bank or nothing (by hand).
class _AdjustmentSeed {
  const _AdjustmentSeed({
    required this.origin,
    this.instruction = '',
    this.phase,
    this.definitionKey,
    this.response,
    this.relatedIds = const [],
    this.positions,
    this.effect,
    this.insight,
    this.highPriority = false,
    this.replaces,
  });

  factory _AdjustmentSeed.fromResponse(
    TacticalResponse response, {
    required String origin,
    required bool swedish,
    List<String> relatedIds = const [],
    bool highPriority = false,
  }) => _AdjustmentSeed(
    origin: origin,
    instruction: response.action.of(swedish: swedish),
    phase: response.phase,
    definitionKey: response.key,
    response: response,
    relatedIds: relatedIds,
    positions: response.positions?.of(swedish: swedish),
    effect: response.effect?.of(swedish: swedish),
    insight: response.insight,
    highPriority: highPriority,
  );

  final String origin, instruction;
  final String? phase, definitionKey, positions, effect, insight;
  final TacticalResponse? response;
  final List<String> relatedIds;
  final bool highPriority;

  /// The adjustment this one replaces (after "change the instruction").
  final AnalysisItem? replaces;
}

/// Asks for the instruction and saves a new adjustment. Analysts propose;
/// leaders who prepare matches may also decide and communicate at once.
Future<void> _newAdjustment(
  BuildContext context,
  AnalysisSync sync,
  MatchSnapshot? Function() match,
  _AdjustmentSeed seed,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => _AdjustmentSheet(sync: sync, match: match, seed: seed),
);

class _AdjustmentSheet extends StatefulWidget {
  const _AdjustmentSheet({
    required this.sync,
    required this.match,
    required this.seed,
  });
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;
  final _AdjustmentSeed seed;

  @override
  State<_AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends State<_AdjustmentSheet> {
  late final _instruction = TextEditingController(
    text: widget.seed.instruction,
  );
  late final _positions = TextEditingController(text: widget.seed.positions);
  late final _effect = TextEditingController(text: widget.seed.effect);
  final _responsible = TextEditingController();
  late bool _high = widget.seed.highPriority;
  late String _insight = widget.seed.insight ?? ResponseInsight.opportunity;
  var _status = AdjustmentStatus.proposed;

  @override
  void dispose() {
    _instruction.dispose();
    _positions.dispose();
    _effect.dispose();
    _responsible.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final swedish = AppStrings.of(context).isSwedish;
    final navigator = Navigator.of(context);
    final seed = widget.seed;
    final time = analysisTimeNow(widget.match());
    await widget.sync.record(
      adjustmentItem(
        id: newAnalysisId(),
        instruction: _instruction.text,
        origin: seed.origin,
        time: time,
        now: DateTime.now(),
        status: _status,
        phase: seed.phase,
        definitionKey: seed.definitionKey,
        response: seed.response,
        relatedIds: [
          ...seed.relatedIds,
          if (seed.replaces case final old?) old.id,
        ],
        positions: _positions.text,
        effect: _effect.text,
        responsible: _responsible.text,
        highPriority: _high,
        insight: _insight,
        swedish: swedish,
      ),
    );
    final old = seed.replaces;
    if (old != null && widget.sync.analysis.canDecide) {
      await widget.sync.update(
        old,
        statusChange(old, AdjustmentStatus.replaced, time),
      );
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final canDecide = widget.sync.analysis.canDecide;
    final response = widget.seed.response;
    InputDecoration box(String label) =>
        InputDecoration(labelText: label, border: const OutlineInputBorder());
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.seed.replaces != null
                  ? strings.pick('Ändrad instruktion', 'Changed instruction')
                  : strings.pick('Taktisk justering', 'Tactical adjustment'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (response != null)
              Text(
                strings.pick(
                  'Från: ${response.name.of(swedish: swedish)}',
                  'From: ${response.name.of(swedish: swedish)}',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (widget.seed.relatedIds.isNotEmpty)
              Text(
                strings.pick(
                  '${widget.seed.relatedIds.length} observationer bakom',
                  '${widget.seed.relatedIds.length} observations behind it',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('analysis-adjustment-instruction'),
              controller: _instruction,
              autofocus: widget.seed.instruction.isEmpty,
              minLines: 2,
              maxLines: 4,
              maxLength: 280,
              decoration: box(
                strings.pick('Konkret instruktion *', 'Concrete instruction *'),
              ),
              onChanged: (_) => setState(() {}),
            ),
            // The team's own commands (its play idea), a tap each.
            if (PlayIdea.fromProfile(widget.sync.analysis.profile).commands
                case final commands when commands.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 0,
                children: [
                  for (final command in commands)
                    ActionChip(
                      key: Key('analysis-adjustment-command-${command.id}'),
                      tooltip: command.meaning.isEmpty ? null : command.meaning,
                      label: Text(command.text),
                      onPressed: () => setState(() {
                        final now = _instruction.text.trim();
                        _instruction.text = now.isEmpty
                            ? command.text
                            : '$now · ${command.text}';
                      }),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _positions,
              maxLength: 200,
              decoration: box(
                strings.pick('Berörda spelare eller positioner', 'Who'),
              ),
            ),
            TextField(
              controller: _effect,
              maxLength: 300,
              decoration: box(
                strings.pick('Förväntad effekt', 'Expected effect'),
              ),
            ),
            TextField(
              key: const Key('analysis-adjustment-responsible'),
              controller: _responsible,
              maxLength: 80,
              decoration: box(
                strings.pick('Ansvarig ledare', 'Responsible leader'),
              ),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: ResponseInsight.opportunity,
                      label: Text(strings.pick('Möjlighet', 'Opportunity')),
                    ),
                    ButtonSegment(
                      value: ResponseInsight.threat,
                      label: Text(strings.pick('Hot', 'Threat')),
                    ),
                  ],
                  selected: {_insight},
                  onSelectionChanged: (value) =>
                      setState(() => _insight = value.first),
                ),
                FilterChip(
                  label: Text(strings.pick('Hög prioritet', 'High priority')),
                  selected: _high,
                  onSelected: (value) => setState(() => _high = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (canDecide)
              DropdownButtonFormField<String>(
                key: const Key('analysis-adjustment-status'),
                initialValue: _status,
                decoration: box(strings.pick('Status', 'Status')),
                items: [
                  for (final status in const [
                    AdjustmentStatus.proposed,
                    AdjustmentStatus.decided,
                    AdjustmentStatus.communicated,
                    AdjustmentStatus.active,
                  ])
                    DropdownMenuItem(
                      value: status,
                      child: Text(
                        AdjustmentStatus.labels[status]!.of(swedish: swedish),
                      ),
                    ),
                ],
                onChanged: (value) => setState(
                  () => _status = value ?? AdjustmentStatus.proposed,
                ),
              )
            else
              Text(
                strings.pick(
                  'Sparas som föreslagen. En ledare med rätt att förbereda '
                      'matcher beslutar.',
                  'Saved as proposed. A leader who prepares matches '
                      'decides.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('analysis-adjustment-save'),
              onPressed: _instruction.text.trim().isEmpty ? null : _save,
              child: Text(strings.pick('Spara', 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}

/// A fuller evaluation: the result, a note, unwanted consequences and
/// what the leaders decide. "Change the instruction" opens a new
/// adjustment that replaces this one.
Future<void> _evaluateAdjustment(
  BuildContext context,
  AnalysisSync sync,
  MatchSnapshot? Function() match,
  AdjustmentView adjustment,
) async {
  final result = await showDialog<_EvaluationAnswer>(
    context: context,
    builder: (context) => _EvaluationDialog(adjustment: adjustment),
  );
  if (result == null || !context.mounted) return;
  final time = analysisTimeNow(match());
  await sync.record(
    evaluationItem(
      id: newAnalysisId(),
      adjustment: adjustment.item,
      result: result.result,
      time: time,
      now: DateTime.now(),
      note: result.note,
      decision: result.decision,
      unwanted: result.unwanted,
    ),
  );
  final canDecide = sync.analysis.canDecide;
  if (result.decision == EvaluationDecision.stop && canDecide) {
    await sync.update(
      adjustment.item,
      statusChange(adjustment.item, AdjustmentStatus.closed, time),
    );
  }
  if (result.decision == EvaluationDecision.change && context.mounted) {
    final item = adjustment.item;
    await _newAdjustment(
      context,
      sync,
      match,
      _AdjustmentSeed(
        origin: '${item.definitionSnapshot['source'] ?? 'manual'}',
        instruction: adjustment.instruction,
        phase: item.phase,
        definitionKey: item.definitionKey,
        relatedIds: [
          for (final id in item.relatedIds)
            if (sync.analysis.items[id]?.kind == AnalysisKind.observation) id,
        ],
        positions: item.detail['positions'] as String?,
        effect: item.detail['effect'] as String?,
        insight: item.detail['insight'] as String?,
        replaces: item,
      ),
    );
  }
}

class _EvaluationAnswer {
  const _EvaluationAnswer(this.result, this.note, this.decision, this.unwanted);
  final String result;
  final String? note, decision;
  final bool unwanted;
}

class _EvaluationDialog extends StatefulWidget {
  const _EvaluationDialog({required this.adjustment});
  final AdjustmentView adjustment;

  @override
  State<_EvaluationDialog> createState() => _EvaluationDialogState();
}

class _EvaluationDialogState extends State<_EvaluationDialog> {
  var _result = EvaluationResult.working;
  String? _decision;
  var _unwanted = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    return AlertDialog(
      title: Text(strings.pick('Utvärdera', 'Evaluate')),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.adjustment.instruction),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final result in [
                  ...EvaluationResult.quick,
                  EvaluationResult.notEvaluated,
                ])
                  ChoiceChip(
                    key: Key('analysis-evaluation-result-$result'),
                    label: Text(
                      EvaluationResult.labels[result]!.of(swedish: swedish),
                    ),
                    selected: _result == result,
                    onSelected: (_) => setState(() => _result = result),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('analysis-evaluation-note'),
              controller: _note,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: strings.pick(
                  'Vad hände? Matchbild, motståndarens beteende …',
                  'What happened? The match, the opponent …',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _unwanted,
              title: Text(
                strings.pick('Oönskade konsekvenser', 'Unwanted consequences'),
              ),
              onChanged: (value) => setState(() => _unwanted = value ?? false),
            ),
            Text(
              strings.pick('Beslut', 'Decision'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in EvaluationDecision.labels.entries)
                  ChoiceChip(
                    key: Key('analysis-evaluation-decision-${entry.key}'),
                    label: Text(entry.value.of(swedish: swedish)),
                    selected: _decision == entry.key,
                    onSelected: (on) =>
                        setState(() => _decision = on ? entry.key : null),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.pick('Avbryt', 'Cancel')),
        ),
        FilledButton(
          key: const Key('analysis-evaluation-save'),
          onPressed: () => Navigator.pop(
            context,
            _EvaluationAnswer(_result, _note.text, _decision, _unwanted),
          ),
          child: Text(strings.pick('Spara', 'Save')),
        ),
      ],
    );
  }
}
