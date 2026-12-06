/// Evaluating in the workspace (Live Analysis 2.0, step 2c): in a
/// decision's sheet a quick evaluation in one tap, the way to the deep
/// one, Justera, and what was said before. The deep evaluation keeps how
/// it was carried out apart from what it gave.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

const _resultText = {
  'working': ContentLabel('Fungerar', 'Working'),
  'partly': ContentLabel('Delvis', 'Partly'),
  'not_working': ContentLabel('Fungerar inte', 'Not working'),
  'too_early': ContentLabel('För tidigt', 'Too early'),
};

const _executionText = {
  'good': ContentLabel('Bra', 'Well'),
  'partly': ContentLabel('Delvis', 'Partly'),
  'poor': ContentLabel('Dåligt', 'Poorly'),
};

const _nextText = {
  'keep': ContentLabel('Behåll', 'Keep'),
  'change': ContentLabel('Justera', 'Adjust'),
  'stop': ContentLabel('Avsluta', 'Stop'),
};

String _of(Map<String, ContentLabel> texts, Object? id, bool swedish) =>
    texts[id]?.of(swedish: swedish) ?? '${id ?? ''}';

/// In a decision's sheet: evaluate, adjust, and the evaluations so far.
/// [outer] stays mounted when the sheet closes.
class DecisionEvaluation extends StatelessWidget {
  const DecisionEvaluation({
    super.key,
    required this.controller,
    required this.item,
    required this.sheetContext,
    required this.outer,
  });

  final LiveWorkspaceController controller;
  final AnalysisItem item;
  final BuildContext sheetContext, outer;

  void _then(Future<void> Function() action) {
    Navigator.of(sheetContext).pop();
    unawaited(action());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final evaluations = controller.evaluationsOf(item);
    final evaluate = controller.canEvaluate(item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (evaluate) ...[
          const SizedBox(height: 16),
          Text(
            swedish ? 'Hur fungerar det?' : 'How is it working?',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final result in evaluationResults)
                FilledButton.tonal(
                  key: Key('live2-eval-$result'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () =>
                      _then(() => controller.evaluateQuick(item, result)),
                  child: Text(_of(_resultText, result, swedish)),
                ),
            ],
          ),
          TextButton(
            key: const Key('live2-eval-deep'),
            onPressed: () =>
                _then(() => showDeepEvaluation(outer, controller, item)),
            child: Text(swedish ? 'Fördjupad utvärdering' : 'Deep evaluation'),
          ),
          if (controller.canDecide)
            TextButton(
              key: const Key('live2-adjust'),
              onPressed: () => _then(() async {
                final text = await showInstructionSheet(
                  outer,
                  instruction: '${item.detail['instruction'] ?? ''}',
                );
                if (text != null) {
                  await controller.adjust(item, text.instruction);
                }
              }),
              child: Text(swedish ? 'Justera instruktionen' : 'Adjust it'),
            ),
        ],
        if (evaluations.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final evaluation in evaluations.reversed)
            Text(
              [
                if (evaluation.displayMinute != null)
                  "${evaluation.displayMinute}'",
                _of(_resultText, evaluation.status, swedish),
                if (evaluation.detail['execution'] != null)
                  (swedish ? 'genomförande: ' : 'carried out: ') +
                      _of(
                        _executionText,
                        evaluation.detail['execution'],
                        swedish,
                      ).toLowerCase(),
                if (evaluation.detail['decision'] != null)
                  _of(_nextText, evaluation.detail['decision'], swedish),
              ].join(' · '),
              key: Key('live2-evaluation-${evaluation.id}'),
              style: theme.textTheme.bodySmall,
            ),
        ],
      ],
    );
  }
}

/// The deep evaluation in a sheet.
Future<void> showDeepEvaluation(
  BuildContext context,
  LiveWorkspaceController controller,
  AnalysisItem item,
) async {
  final effects =
      controller.content.response('${item.detail['response']}')?.evaluate ??
      const <ContentEffect>[];
  final answer = await showModalBottomSheet<_Deep>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _DeepForm(
      effects: effects,
      canDecide: controller.canDecide,
      instruction: '${item.detail['instruction'] ?? ''}',
    ),
  );
  if (answer == null) return;
  await controller.evaluateDeep(
    item,
    result: answer.result,
    execution: answer.execution,
    situations: answer.situations,
    effects: answer.effects,
    note: answer.note,
    next: answer.next,
    instruction: answer.instruction,
  );
}

class _Deep {
  const _Deep({
    required this.result,
    this.execution,
    this.situations,
    this.effects = const [],
    this.note,
    this.next,
    this.instruction,
  });
  final String result;
  final String? execution, situations, note, next, instruction;
  final List<String> effects;
}

class _DeepForm extends StatefulWidget {
  const _DeepForm({
    required this.effects,
    required this.canDecide,
    required this.instruction,
  });
  final List<ContentEffect> effects;
  final bool canDecide;
  final String instruction;

  @override
  State<_DeepForm> createState() => _DeepFormState();
}

class _DeepFormState extends State<_DeepForm> {
  String? _result, _execution, _situations, _next;
  final _effects = <String>{};
  final _note = TextEditingController();
  late final _instruction = TextEditingController(text: widget.instruction);

  @override
  void dispose() {
    _note.dispose();
    _instruction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    Widget choices(
      String key,
      List<String> ids,
      String Function(String) label,
      String? selected,
      void Function(String?) pick,
    ) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final id in ids)
          ChoiceChip(
            key: Key('live2-deep-$key-$id'),
            label: Text(label(id)),
            selected: selected == id,
            onSelected: (on) => setState(() => pick(on ? id : null)),
          ),
      ],
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, scroll) => ListView(
        key: const Key('live2-deep'),
        controller: scroll,
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: [
          Text(
            swedish ? 'Fördjupad utvärdering' : 'Deep evaluation',
            style: theme.textTheme.titleLarge,
          ),
          title(
            swedish ? 'Effekt – vad gav det?' : 'Effect – what did it give?',
          ),
          choices(
            'result',
            evaluationResults,
            (id) => _of(_resultText, id, swedish),
            _result,
            (id) => _result = id,
          ),
          title(
            swedish
                ? 'Genomförande – hur gjorde vi det?'
                : 'Carried out – how?',
          ),
          choices(
            'exec',
            evaluationExecution,
            (id) => _of(_executionText, id, swedish),
            _execution,
            (id) => _execution = id,
          ),
          title(swedish ? 'Antal situationer' : 'Situations'),
          choices(
            'sit',
            evaluationSituations,
            (id) => id,
            _situations,
            (id) => _situations = id,
          ),
          if (widget.effects.isNotEmpty) ...[
            title(swedish ? 'Vad såg vi?' : 'What did we see?'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final effect in widget.effects)
                  FilterChip(
                    key: Key('live2-deep-effect-${effect.id}'),
                    avatar: Icon(switch (effect.sign) {
                      'positive' => Icons.add_circle_outline,
                      'negative' => Icons.remove_circle_outline,
                      _ => Icons.circle_outlined,
                    }, size: 18),
                    label: Text(effect.label.of(swedish: swedish)),
                    selected: _effects.contains(effect.id),
                    onSelected: (on) => setState(
                      () => on
                          ? _effects.add(effect.id)
                          : _effects.remove(effect.id),
                    ),
                  ),
              ],
            ),
          ],
          title(swedish ? 'Kommentar' : 'Comment'),
          TextField(
            key: const Key('live2-deep-note'),
            controller: _note,
            maxLines: 3,
            minLines: 1,
            maxLength: maxInstructionLength,
          ),
          if (widget.canDecide) ...[
            title(swedish ? 'Fortsatt beslut' : 'What next'),
            choices(
              'next',
              evaluationNext,
              (id) => _of(_nextText, id, swedish),
              _next,
              (id) => _next = id,
            ),
            if (_next == 'change')
              TextField(
                key: const Key('live2-deep-instruction'),
                controller: _instruction,
                maxLines: 4,
                minLines: 2,
                maxLength: maxInstructionLength,
                decoration: InputDecoration(
                  labelText: swedish ? 'Ny instruktion' : 'New instruction',
                ),
              ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('live2-deep-save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _result == null
                ? null
                : () => Navigator.of(context).pop(
                    _Deep(
                      result: _result!,
                      execution: _execution,
                      situations: _situations,
                      effects: [
                        for (final effect in widget.effects)
                          if (_effects.contains(effect.id)) effect.id,
                      ],
                      note: _note.text,
                      next: _next,
                      instruction: _next == 'change' ? _instruction.text : null,
                    ),
                  ),
            child: Text(
              swedish ? 'Spara utvärderingen' : 'Save the evaluation',
            ),
          ),
        ],
      ),
    );
  }
}
