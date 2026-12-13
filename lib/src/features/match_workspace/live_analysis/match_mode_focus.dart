/// Matchläge's middle box (2026-12-13): the instruction in force with its
/// one-tap evaluation, or the one recommendation with **Använd**. Never a
/// percentage; never a solution still to look into (that one asks a
/// question in a track instead). The instruction and what it needs are
/// shown whole: nothing critical is cut short.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_solutions.dart';

/// The quick evaluation, in the order on screen.
const quickResults = [
  ('working', 'Fungerar', 'Works'),
  ('partly', 'Delvis', 'Partly'),
  ('not_working', 'Fungerar inte', 'Not working'),
  ('too_early', 'För tidigt', 'Too early'),
];

/// The instruction given last, and how many more are in force.
class MatchActive extends StatelessWidget {
  const MatchActive({super.key, required this.controller, this.item});
  final LiveWorkspaceController controller;

  /// One instruction of several, as a wide screen lists them all; null:
  /// the one given last, with how many more are in force.
  final AnalysisItem? item;

  static List<AnalysisItem> active(LiveWorkspaceController controller) => [
    for (final item in controller.inForce)
      if (LiveEvaluations.evaluable.contains(item.status)) item,
  ];

  @override
  Widget build(BuildContext context) {
    final items = active(controller);
    if (items.isEmpty) return const SizedBox.shrink();
    final one = this.item;
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final item = one ?? items.last;
    final minute = item.detail['active_minute'] ?? item.displayMinute;
    final last = controller.evaluationsOf(item).lastOrNull;
    return Card(
      key: Key('mm-active-${item.id}'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              key: Key('mm-active-open-${item.id}'),
              onTap: () =>
                  unawaited(showDecisionSheet(context, controller, item)),
              child: Row(
                children: [
                  Icon(Icons.play_arrow, color: theme.colorScheme.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      decisionCommand(item, swedish: swedish),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  // "Given", not "carried out": the players may not have.
                  Text(
                    [
                      if (minute != null)
                        swedish ? "given $minute'" : "given $minute'",
                      if (one == null && items.length > 1)
                        '+${items.length - 1}',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (last != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  swedish
                      ? 'Senast: ${quickResultLabel(last.status, swedish)}'
                      : 'Last: ${quickResultLabel(last.status, swedish)}',
                  key: Key('mm-active-last-${item.id}'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            // One row of four, the same place every time; in a narrow box
            // (a lying phone's column) two rows of two, so no word breaks.
            if (controller.canEvaluate(item))
              LayoutBuilder(
                builder: (context, box) {
                  Widget button(int i) {
                    final (id, sv, en) = quickResults[i];
                    return Expanded(
                      child: OutlinedButton(
                        key: Key('mm-eval-${item.id}-$id'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        onPressed: () =>
                            unawaited(controller.evaluateQuick(item, id)),
                        child: Text(
                          swedish ? sv : en,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                    );
                  }

                  Widget row(List<int> indexes) => Row(
                    children: [
                      for (final i in indexes) ...[
                        if (i != indexes.first) const SizedBox(width: 6),
                        button(i),
                      ],
                    ],
                  );
                  final narrow = box.maxWidth < 300 * textScaleOf(context);
                  if (!narrow) return row(const [0, 1, 2, 3]);
                  return Column(
                    children: [
                      row(const [0, 1]),
                      const SizedBox(height: 6),
                      row(const [2, 3]),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

String quickResultLabel(String? status, bool swedish) =>
    quickResults
        .where((r) => r.$1 == status)
        .map((r) => swedish ? r.$2 : r.$3)
        .firstOrNull ??
    status ??
    '';

/// The one recommendation: command, the whole instruction, why in one
/// line, what it needs, and Använd.
/// The recommendation while an instruction is in force: one row, the
/// command only. Tapped, the whole of it with Använd – nothing cut, only
/// held back until asked for.
class MatchNextRecommendation extends StatelessWidget {
  const MatchNextRecommendation({
    super.key,
    required this.controller,
    required this.solution,
  });

  final LiveWorkspaceController controller;
  final SolutionSuggestion solution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    return InkWell(
      key: const Key('mm-recommend-next'),
      onTap: () => unawaited(
        showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (sheetContext) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: ListenableBuilder(
              listenable: controller,
              builder: (_, _) => MatchRecommendation(
                controller: controller,
                solution: solution,
                onUsed: () => Navigator.of(sheetContext).pop(),
              ),
            ),
          ),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(
              Icons.lightbulb_outline,
              size: 18,
              color: categoryColor(solution.category, theme.colorScheme),
            ),
            const SizedBox(width: 6),
            Text(
              swedish ? 'Förslag: ' : 'Suggestion: ',
              style: theme.textTheme.bodyMedium,
            ),
            Expanded(
              child: Text(
                solution.response.command.of(swedish: swedish),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class MatchRecommendation extends StatelessWidget {
  const MatchRecommendation({
    super.key,
    required this.controller,
    required this.solution,
    this.onUsed,
  });

  final LiveWorkspaceController controller;
  final SolutionSuggestion solution;

  /// Called once Använd is tapped (the sheet closes itself).
  final VoidCallback? onUsed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final response = solution.response;
    final reason = solution.reason;
    final others = otherSolutions(controller).length;
    final situational = solution.category == SolutionCategory.situational;
    return Card(
      key: const Key('mm-recommend'),
      margin: EdgeInsets.zero,
      color: Color.alphaBlend(
        categoryColor(
          solution.category,
          theme.colorScheme,
        ).withValues(alpha: 0.06),
        theme.colorScheme.surfaceContainerLow,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    response.command.of(swedish: swedish),
                    key: Key('mm-recommend-${response.id}'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (situational)
                  Text(
                    swedish ? 'Ibland' : 'At times',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: categoryColor(
                        solution.category,
                        theme.colorScheme,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              response.instruction.of(swedish: swedish),
              style: theme.textTheme.bodyMedium,
            ),
            if (reason != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  reason.of(swedish: swedish),
                  key: const Key('mm-recommend-why'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            for (final need in response.prerequisites)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${swedish ? 'Kräver' : 'Needs'}: ${need.of(swedish: swedish)}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (controller.canDecide)
                  FilledButton(
                    key: const Key('mm-use'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(120, 48),
                    ),
                    onPressed: () {
                      unawaited(useSolution(context, controller, solution));
                      onUsed?.call();
                    },
                    child: Text(swedish ? 'Använd' : 'Use'),
                  ),
                const Spacer(),
                TextButton(
                  key: const Key('mm-more-solutions'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => unawaited(
                    showMatchSolutionsSheet(context, controller, solution),
                  ),
                  child: Text(
                    others > 0
                        ? (swedish ? 'Fler ($others)' : 'More ($others)')
                        : (swedish ? 'Fler' : 'More'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Använd: in force at once; a clash in the same area asks first (the
/// only dialog).
Future<void> useSolution(
  BuildContext context,
  LiveWorkspaceController controller,
  SolutionSuggestion solution,
) async {
  final replaces = await confirmConflicts(
    context,
    controller,
    solution.response.area,
  );
  if (replaces == null) return;
  await controller.useSolution(solution, replaces: replaces);
}

/// The other usable solutions: Rekommenderad and Situationsberoende.
List<SolutionSuggestion> otherSolutions(
  LiveWorkspaceController controller, [
  SolutionSuggestion? shown,
]) => [
  for (final s in controller.allSolutions)
    if (s.category != SolutionCategory.investigate &&
        s.response.id != (shown ?? controller.recommendation)?.response.id)
      s,
];

/// Fler: the other solutions to use, and the coach's own instruction.
Future<void> showMatchSolutionsSheet(
  BuildContext context,
  LiveWorkspaceController controller,
  SolutionSuggestion? shown,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (sheetContext) {
    final swedish = AppStrings.of(sheetContext).isSwedish;
    final theme = Theme.of(sheetContext);
    final others = otherSolutions(controller, shown);
    return ListView(
      key: const Key('mm-solutions-sheet'),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        for (final solution in others)
          ListTile(
            key: Key('mm-other-${solution.response.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              solution.response.command.of(swedish: swedish),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              [
                categoryText[solution.category]!.of(swedish: swedish),
                solution.response.instruction.of(swedish: swedish),
              ].join(' · '),
            ),
            trailing: controller.canDecide
                ? FilledButton.tonal(
                    key: Key('mm-use-${solution.response.id}'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(useSolution(context, controller, solution));
                    },
                    child: Text(swedish ? 'Använd' : 'Use'),
                  )
                : null,
            onTap: () => unawaited(
              showLiveSolutionSheet(sheetContext, controller, solution),
            ),
          ),
        if (others.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              swedish
                  ? 'Inga fler lösningar passar just nu.'
                  : 'No other solution fits now.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        OwnInstructionButton(controller: controller),
      ],
    );
  },
);
