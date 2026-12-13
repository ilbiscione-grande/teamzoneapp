/// What Matchläge shows when there is room (responsive R2–R3,
/// 2026-12-13): the match picture in one line, the other solutions and
/// the decisions made earlier. On a phone they are behind a tap; on a
/// tablet or a laptop they stand in view, in a lower voice than the
/// questions and the instruction in force (approved 2026-12-13, §6).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_focus.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_answers.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_solutions.dart';

/// The match picture in a few words: "4-4-2 · Hög · Kort uppspel · …".
/// The structure first, then one answer per phase of play.
List<String> pictureTerms(
  LiveWorkspaceController controller, {
  required bool swedish,
}) {
  final picture = MatchPicture.of(
    controller.content,
    controller.analysis,
    const PictureScope.after(),
  );
  return [
    for (final answer in [
      ...picture.structure,
      for (final answers in picture.behaviours.values) ...answers.take(1),
    ])
      answerText(answer.question, answer.values, swedish: swedish),
  ].where((term) => term.isNotEmpty).toList();
}

/// The match picture as a line that wraps, never cut. Tapped, the answers
/// open under it to be checked or changed; with [open] they always are.
class MatchPictureLine extends StatelessWidget {
  const MatchPictureLine({
    super.key,
    required this.controller,
    this.open = false,
  });

  final LiveWorkspaceController controller;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final terms = pictureTerms(controller, swedish: swedish);
    if (terms.isEmpty) return const SizedBox.shrink();
    final shown = open || controller.answersOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const Key('mm-picture'),
          borderRadius: BorderRadius.circular(8),
          onTap: open
              ? null
              : () => controller.answersOpen = !controller.answersOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: swedish ? 'MATCHBILDEN  ' : 'PICTURE  ',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              letterSpacing: 0.6,
                            ),
                          ),
                          TextSpan(
                            text: terms.join(' · '),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                      key: const Key('mm-picture-text'),
                    ),
                  ),
                  if (!open)
                    Icon(
                      shown ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (shown) LiveAnswers(controller: controller, alwaysOpen: true),
      ],
    );
  }
}

/// A small heading for the lower-priority parts.
class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

/// The other solutions to use, at most [limit], then Alla; and the
/// coach's own instruction.
class MatchAlternatives extends StatelessWidget {
  const MatchAlternatives({
    super.key,
    required this.controller,
    this.limit = 4,
  });

  final LiveWorkspaceController controller;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final others = otherSolutions(controller);
    if (others.isEmpty && !controller.canDecide) return const SizedBox.shrink();
    return Column(
      key: const Key('mm-alternatives'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(swedish ? 'Andra lösningar' : 'Other solutions'),
        for (final solution in others.take(limit))
          InkWell(
            key: Key('mm-alt-${solution.response.id}'),
            onTap: () =>
                unawaited(showLiveSolutionSheet(context, controller, solution)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        solution.response.command.of(swedish: swedish),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      categoryText[solution.category]!.of(swedish: swedish),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: categoryColor(
                          solution.category,
                          theme.colorScheme,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (others.length > limit)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('mm-alt-all'),
              onPressed: () =>
                  unawaited(showMatchSolutionsSheet(context, controller, null)),
              child: Text(
                swedish ? 'Alla (${others.length})' : 'All (${others.length})',
              ),
            ),
          ),
        OwnInstructionButton(controller: controller),
      ],
    );
  }
}

/// The decisions no longer in force, newest first: command, minute and
/// the last evaluation. Tapped, the decision itself.
class MatchPastDecisions extends StatelessWidget {
  const MatchPastDecisions({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final past = [
      for (final item in decisionItems(controller.analysis).reversed)
        if (item.status != 'suggested' &&
            !decisionsInForce.contains(item.status))
          item,
    ];
    if (past.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('mm-past'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(swedish ? 'Tidigare beslut' : 'Earlier decisions'),
        for (final item in past) _PastRow(controller: controller, item: item),
      ],
    );
  }
}

class _PastRow extends StatelessWidget {
  const _PastRow({required this.controller, required this.item});
  final LiveWorkspaceController controller;
  final AnalysisItem item;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final last = controller.evaluationsOf(item).lastOrNull;
    final minute = item.detail['active_minute'] ?? item.displayMinute;
    final theme = Theme.of(context);
    return InkWell(
      key: Key('mm-past-${item.id}'),
      onTap: () => unawaited(showDecisionSheet(context, controller, item)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  decisionCommand(item, swedish: swedish),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Text(
                [
                  if (minute != null) "$minute'",
                  if (last != null) quickResultLabel(last.status, swedish),
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
