/// Matchbilden in the workspace: the answers given, by phase of play, a
/// tap to change one. On a phone it is one line – "Matchbilden · 28 svar" –
/// that opens in place (2026-12-09: the user found the wall of answer
/// chips messy on a phone); beside the question on a tablet it is open.
/// Each row says the question in full and the answer, so it reads without
/// the match in mind.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

class LiveAnswers extends StatelessWidget {
  const LiveAnswers({
    super.key,
    required this.controller,
    this.alwaysOpen = false,
  });

  final LiveWorkspaceController controller;

  /// Open with no line to tap (tablet).
  final bool alwaysOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final answers = controller.answers;
    final standing = controller.result.standing;
    final shown = [
      for (final question in controller.content.questions)
        if (answers[question.id] != null &&
            standing[question.id] != AnswerStanding.historical)
          question,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final stale = shown
        .where((q) => standing[q.id] == AnswerStanding.stale)
        .length;
    final open = alwaysOpen || controller.answersOpen;
    final byArea = <String, List<ContentQuestion>>{};
    for (final question in shown) {
      byArea.putIfAbsent(question.area, () => []).add(question);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!alwaysOpen)
          Card.outlined(
            margin: EdgeInsets.zero,
            child: InkWell(
              key: const Key('live2-answers-toggle'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => controller.answersOpen = !controller.answersOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.fact_check_outlined, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: swedish ? 'Matchbilden' : 'Match picture',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text: swedish
                                  ? ' · ${shown.length} svar'
                                  : ' · ${shown.length} answers',
                            ),
                            if (stale > 0)
                              TextSpan(
                                text: swedish
                                    ? ' · $stale att kontrollera'
                                    : ' · $stale to check',
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                          ],
                        ),
                        key: const Key('live2-answers-summary'),
                      ),
                    ),
                    Icon(open ? Icons.expand_less : Icons.expand_more),
                  ],
                ),
              ),
            ),
          ),
        if (open)
          for (final area in controller.content.areas)
            if (byArea[area.id] case final questions?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SituationTag(
                        content: controller.content,
                        area: area.id,
                        compact: true,
                      ),
                    ),
                    for (final question in questions)
                      _AnswerRow(
                        controller: controller,
                        question: question,
                        values: answerValues(answers[question.id]!),
                        stale: standing[question.id] == AnswerStanding.stale,
                      ),
                  ],
                ),
              ),
      ],
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.controller,
    required this.question,
    required this.values,
    required this.stale,
  });

  final LiveWorkspaceController controller;
  final ContentQuestion question;
  final Set<String> values;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    return InkWell(
      key: Key('live2-picture-${question.id}'),
      onTap: () =>
          unawaited(showLiveQuestionSheet(context, controller, question)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (stale)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(
                  Icons.error_outline,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
              ),
            Expanded(
              flex: 3,
              child: Text(
                question.label.of(swedish: swedish),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Text(
                answerText(question, values, swedish: swedish),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
