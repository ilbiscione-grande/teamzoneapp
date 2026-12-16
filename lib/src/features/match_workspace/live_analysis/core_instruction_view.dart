/// T3.4 (2026-12-16): the instructions in force on ONE horizontal row,
/// shared by both tracks – green for Vi har bollen, blue for De har
/// bollen, the last evaluation as a quiet symbol, a dot when the match
/// picture changed since. One opens at a time: the instruction, its own
/// evaluation question and four answers – two taps in all. The
/// registration is confirmed with Ångra; the instruction stays in force
/// until Avsluta (§9–11).
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_ground_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_question_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

/// The tracks' colours (§9.2).
Color trackColor(String? track) =>
    track == trackThem ? Colors.blue : Colors.green;

ContentLabel trackName(String track) => track == trackThem
    ? const ContentLabel('De har bollen', 'They have the ball')
    : const ContentLabel('Vi har bollen', 'We have the ball');

/// Ja green, Delvis orange, Nej red, Oklart neutral (§10.1).
const evaluationColors = {
  'working': Colors.green,
  'partly': Colors.orange,
  'not_working': Colors.red,
};

const _symbols = {
  'working': '✓',
  'partly': '~',
  'not_working': '✕',
  'too_early': '?',
};

/// The row; hidden when nothing is in force.
class CoreInstructionRow extends StatelessWidget {
  const CoreInstructionRow({super.key, required this.controller});
  final CoreMatchController controller;

  @override
  Widget build(BuildContext context) {
    final items = controller.active;
    if (items.isEmpty) return const SizedBox.shrink();
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    // One row, never a second: it scrolls sideways when full (§9.2).
    return SingleChildScrollView(
      key: const Key('core-instructions'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: SizedBox(
                height: coreTapSize,
                child: _Pill(
                  controller: controller,
                  item: item,
                  swedish: swedish,
                  theme: theme,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.controller,
    required this.item,
    required this.swedish,
    required this.theme,
  });
  final CoreMatchController controller;
  final AnalysisItem item;
  final bool swedish;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final color = trackColor(decisionTrack(item, controller.content));
    final last = controller.evaluationsOf(item).lastOrNull?.status;
    final open = controller.expanded == item.id;
    final stale = controller.mayBeStale(item);
    return Material(
      color: color.withValues(alpha: open ? .35 : .18),
      shape: StadiumBorder(
        side: BorderSide(color: color.withValues(alpha: open ? .9 : .4)),
      ),
      child: InkWell(
        key: Key('core-pill-${item.id}'),
        customBorder: const StadiumBorder(),
        onTap: () => controller.expand(item.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                decisionCommand(item, swedish: swedish),
                style: theme.textTheme.labelLarge,
              ),
              if (last != null) ...[
                const SizedBox(width: 6),
                Text(_symbols[last] ?? '', style: theme.textTheme.labelLarge),
              ],
              if (stale) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: swedish
                      ? 'Matchbilden har ändrats – kontrollera'
                      : 'The match picture changed – check',
                  child: Icon(
                    Icons.circle,
                    key: Key('core-pill-stale-${item.id}'),
                    size: 8,
                    color: theme.colorScheme.tertiary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The opened instruction (§9.3), under the row.
class CoreInstructionCard extends StatelessWidget {
  const CoreInstructionCard({super.key, required this.controller});
  final CoreMatchController controller;

  @override
  Widget build(BuildContext context) {
    final id = controller.expanded;
    final item = id == null
        ? null
        : controller.active.where((i) => i.id == id).firstOrNull;
    if (item == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final track = decisionTrack(item, controller.content);
    final color = trackColor(track);
    final evaluations = controller.evaluationsOf(item);
    final question = controller.evaluationQuestion(item);
    final from = (item.detail['active_from'] as num?)?.toInt();
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      key: const Key('core-instruction-card'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: .6)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (track != null)
                  Text(trackName(track).of(swedish: swedish), style: muted),
                const Spacer(),
                if (from != null)
                  Text(
                    '${swedish ? 'Aktiv sedan' : 'Active since'} ${_clock(from)}',
                    style: muted,
                  ),
                IconButton(
                  tooltip: swedish ? 'Stäng' : 'Close',
                  icon: const Icon(Icons.expand_less),
                  onPressed: () => controller.expand(null),
                ),
              ],
            ),
            Text(
              decisionCommand(item, swedish: swedish),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '${item.detail['instruction'] ?? ''}',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            if (controller.mayBeStale(item))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  swedish
                      ? 'Matchbilden har ändrats sedan aktiveringen.'
                      : 'The match picture changed since it was activated.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (question != null)
              Text(
                question.of(swedish: swedish),
                key: const Key('core-evaluation-question'),
                style: theme.textTheme.titleSmall,
              ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CoreAnswerButtons(
                keyPrefix: 'core-evaluate',
                answers: [
                  for (final entry in coreEvaluationResults.entries)
                    ContentAnswer(entry.key, entry.value),
                ],
                selected: const {},
                colors: evaluationColors,
                enabled: controller.live.canEvaluate(item),
                swedish: swedish,
                onAnswer: (result) => _evaluate(context, item, result),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tally(evaluations, swedish: swedish),
                    key: const Key('core-tally'),
                    style: muted,
                  ),
                ),
                TextButton(
                  key: const Key('core-end'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(coreTapSize, coreTapSize),
                  ),
                  onPressed: controller.canDecide
                      ? () => fireAndForget(controller.end(item))
                      : null,
                  child: Text(swedish ? 'Avsluta instruktion' : 'End'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _evaluate(
    BuildContext context,
    AnalysisItem decision,
    String result,
  ) async {
    final swedish = AppStrings.of(context).isSwedish;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final evaluation = await controller.evaluate(decision, result);
    if (evaluation == null || messenger == null) return;
    final label = coreEvaluationResults[result]!.of(swedish: swedish);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('core-evaluated'),
          duration: const Duration(seconds: 5),
          content: Text(
            '${decisionCommand(decision, swedish: swedish)}: $label',
          ),
          action: SnackBarAction(
            key: const Key('core-evaluated-undo'),
            label: swedish ? 'Ångra' : 'Undo',
            onPressed: () =>
                fireAndForget(controller.undoEvaluation(evaluation)),
          ),
        ),
      );
  }
}

/// "2 Ja · 1 Delvis", or Inte utvärderad (§10.3, §11).
String tally(List<AnalysisItem> evaluations, {required bool swedish}) {
  if (evaluations.isEmpty) {
    return swedish ? 'Inte utvärderad' : 'Not evaluated';
  }
  final counts = <String, int>{};
  for (final item in evaluations) {
    counts[item.status ?? ''] = (counts[item.status ?? ''] ?? 0) + 1;
  }
  return [
    for (final entry in coreEvaluationResults.entries)
      if (counts[entry.key] case final count?)
        '$count ${entry.value.of(swedish: swedish)}',
  ].join(' · ');
}

String _clock(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
    '${(seconds % 60).toString().padLeft(2, '0')}';

/// Tidigare beslut (§11): ended decisions with their evaluations and the
/// match picture they were made in.
class CorePastDecisions extends StatelessWidget {
  const CorePastDecisions({super.key, required this.controller});
  final CoreMatchController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final items = controller.past;
    return Column(
      key: const Key('core-past'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: Text(
            swedish ? 'Tidigare beslut' : 'Earlier decisions',
            style: theme.textTheme.titleSmall,
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(4),
            child: Text(
              swedish ? 'Inga ännu.' : 'None yet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final item in items)
          Card(
            key: Key('core-past-${item.id}'),
            margin: const EdgeInsets.only(bottom: 6),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: trackColor(
                          decisionTrack(item, controller.content),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          decisionCommand(item, swedish: swedish),
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      if (item.displayMinute != null)
                        Text(
                          '${item.displayMinute}',
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                  Text(
                    tally(controller.evaluationsOf(item), swedish: swedish),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_picture(controller, item, swedish: swedish)
                      case final picture?)
                    Text(
                      picture,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The ground picture when the decision was made, from its snapshot.
String? _picture(
  CoreMatchController controller,
  AnalysisItem item, {
  required bool swedish,
}) {
  final context = item.detail['context'];
  final answers = context is Map ? context['answers'] : null;
  if (answers is! Map) return null;
  final parts = <String>[];
  for (final question in controller.content.questions) {
    if (!isGround(question)) continue;
    final values = answers[question.id];
    if (values is! List) continue;
    parts.add(
      [
        for (final answer in question.allAnswers)
          if (values.contains(answer.id)) answer.label.of(swedish: swedish),
      ].join(', '),
    );
  }
  return parts.isEmpty ? null : parts.join(' · ');
}

/// On a phone: Tidigare beslut behind a button (§11).
Future<void> showCorePastDecisions(
  BuildContext context,
  CoreMatchController controller,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .6,
    maxChildSize: .95,
    builder: (context, scroll) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        children: [CorePastDecisions(controller: controller)],
      ),
    ),
  ),
);

/// Whether [question] is a ground observation (for the past pictures).
bool isGround(ContentQuestion question) => question.suggested;
