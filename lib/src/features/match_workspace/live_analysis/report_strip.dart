/// The analysis row in Rapportering (Matchläge M5, 2026-12-13): a
/// prototype for the coach who reports and analyses alone. Off by default,
/// turned on per device. It shows one thing at a time, in this order: an
/// instruction in force that is due for an evaluation, then the strongest
/// question with a single answer, then the recommendation. It writes
/// analysis records only, never to the reporting queue.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_focus.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

/// The device setting for the row, in the analysis store.
const reportStripKey = 'live2.strip';

/// What the row shows now, if anything.
sealed class StripItem {
  const StripItem();
}

class StripEvaluate extends StripItem {
  const StripEvaluate(this.decision);
  final AnalysisItem decision;
}

class StripQuestion extends StripItem {
  const StripQuestion(this.question);
  final ContentQuestion question;
}

class StripRecommend extends StripItem {
  const StripRecommend(this.solution);
  final SolutionSuggestion solution;
}

/// One thing at most: an evaluation due goes first, then a one-tap
/// question, then the recommendation.
StripItem? stripItem(LiveWorkspaceController controller) {
  for (final item in MatchActive.active(controller).reversed) {
    if (controller.needsEvaluation(item) && controller.canEvaluate(item)) {
      return StripEvaluate(item);
    }
  }
  if (controller.canEdit) {
    final asked = [
      for (final suggestion in controller.trackQuestions.values)
        if (!suggestion.question.isMulti) suggestion,
    ]..sort((a, b) => b.score.compareTo(a.score));
    if (asked.isNotEmpty) return StripQuestion(asked.first.question);
  }
  final recommendation = controller.recommendation;
  if (recommendation != null && controller.canDecide) {
    final busy = {
      for (final item in MatchActive.active(controller))
        '${item.detail['area']}',
    };
    if (!busy.contains(recommendation.response.area)) {
      return StripRecommend(recommendation);
    }
  }
  return null;
}

class ReportStrip extends StatelessWidget {
  const ReportStrip({
    super.key,
    required this.controller,
    required this.onClose,
    required this.onOpenAnalysis,
  });

  final LiveWorkspaceController controller;
  final VoidCallback onClose;
  final VoidCallback onOpenAnalysis;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final theme = Theme.of(context);
      final swedish = AppStrings.of(context).isSwedish;
      final item = stripItem(controller);
      return Material(
        key: const Key('report-strip'),
        color: theme.colorScheme.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 0, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: switch (item) {
                  StripEvaluate(:final decision) => _Evaluate(
                    controller: controller,
                    decision: decision,
                  ),
                  StripQuestion(:final question) => _Question(
                    controller: controller,
                    question: question,
                  ),
                  StripRecommend(:final solution) => _Recommend(
                    controller: controller,
                    solution: solution,
                    onOpen: onOpenAnalysis,
                  ),
                  null => InkWell(
                    onTap: onOpenAnalysis,
                    child: SizedBox(
                      height: 48,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          swedish
                              ? 'Analys: inget just nu'
                              : 'Analysis: nothing now',
                          key: const Key('report-strip-empty'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                },
              ),
              IconButton(
                key: const Key('report-strip-close'),
                tooltip: swedish ? 'Dölj analysraden' : 'Hide analysis row',
                icon: const Icon(Icons.close, size: 20),
                onPressed: onClose,
              ),
            ],
          ),
        ),
      );
    },
  );
}

TextStyle? _lead(BuildContext context) => Theme.of(
  context,
).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700);

class _Question extends StatelessWidget {
  const _Question({required this.controller, required this.question});
  final LiveWorkspaceController controller;
  final ContentQuestion question;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final answers = [
      for (final answer in question.allAnswers)
        if (answer.id != unclearAnswer.id) answer,
    ];
    return Column(
      key: Key('report-strip-q-${question.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(question.label.of(swedish: swedish), style: _lead(context)),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final answer in answers) ...[
                OutlinedButton(
                  key: Key('report-strip-answer-${question.id}-${answer.id}'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      unawaited(controller.answer(question, {answer.id})),
                  child: Text(answer.label.of(swedish: swedish)),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Evaluate extends StatelessWidget {
  const _Evaluate({required this.controller, required this.decision});
  final LiveWorkspaceController controller;
  final AnalysisItem decision;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    return Column(
      key: Key('report-strip-eval-${decision.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          swedish
              ? 'Hur går ${decisionCommand(decision, swedish: true)}?'
              : 'How is ${decisionCommand(decision, swedish: false)} going?',
          style: _lead(context),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final (i, (id, sv, en)) in quickResults.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton(
                  key: Key('report-strip-eval-${decision.id}-$id'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      unawaited(controller.evaluateQuick(decision, id)),
                  child: Text(
                    swedish ? sv : en,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A recommendation needs its whole instruction read first: the row only
/// names it and opens Analys, where it stands in full with Använd.
class _Recommend extends StatelessWidget {
  const _Recommend({
    required this.controller,
    required this.solution,
    required this.onOpen,
  });
  final LiveWorkspaceController controller;
  final SolutionSuggestion solution;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final command = solution.response.command.of(swedish: swedish);
    return InkWell(
      key: const Key('report-strip-recommend'),
      onTap: onOpen,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const Icon(Icons.lightbulb_outline, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                swedish ? 'Förslag: $command' : 'Suggestion: $command',
                style: _lead(context),
              ),
            ),
            Text(swedish ? 'Visa' : 'Show'),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
