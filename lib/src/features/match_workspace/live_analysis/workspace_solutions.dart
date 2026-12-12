/// The suggested solutions in the workspace (Live Analysis 2.0, step 2a):
/// at most three short cards – the command, how sure, why in one line – and
/// a sheet with the rest. What is still to check is a tap away from its
/// question. Choosing, adapting and saving one (step 2b) is at its foot.
/// Each card names its phase of play – De har bollen, De tappar bollen …
/// – on its second line, best first; three show and the rest are one tap
/// away (2026-12-09: a heading per phase over one card each was too much
/// on a phone; before that, 2026-12-07, the cards stood under headings).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_editing.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_experience.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_solution_checks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_top.dart';

const _standingText = {
  SolutionStanding.firstChoice: ContentLabel('Förstahand', 'First choice'),
  SolutionStanding.toCheck: ContentLabel('Att undersöka', 'To check'),
  SolutionStanding.situational: ContentLabel(
    'Situationsberoende',
    'Situational',
  ),
  SolutionStanding.partial: ContentLabel('Delvis inprickad', 'Partly matched'),
};

/// Red at the package's threshold, green at 100 % (the user's wish,
/// 2026-12-07): the hue runs from 0° to 120°.
Color matchColor(int percent, int threshold) {
  final span = (100 - threshold).clamp(1, 100);
  final t = ((percent - threshold) / span).clamp(0.0, 1.0);
  return HSLColor.fromAHSL(1, 120 * t, 0.7, 0.38).toColor();
}

/// The cards, or nothing while no solution fits.
class LiveSolutions extends StatefulWidget {
  const LiveSolutions({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  State<LiveSolutions> createState() => _LiveSolutionsState();
}

/// How many cards show before "Visa fler".
const shownSolutions = 3;

class _LiveSolutionsState extends State<LiveSolutions> {
  var _all = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final solutions = controller.solutions;
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    if (solutions.isEmpty) {
      // Open flags and "Fler frågor" show even with no solution under them.
      final heading = SolutionsHeading.needed(controller)
          ? SolutionsHeading(controller: controller, label: false)
          : null;
      // Nothing more to ask here and still nothing fits: say so, rather
      // than leave the coach waiting for a suggestion.
      if (controller.current != null || controller.answers.isEmpty) {
        return heading == null
            ? const SizedBox.shrink()
            : Padding(padding: const EdgeInsets.only(top: 8), child: heading);
      }
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?heading,
            const SizedBox(height: 4),
            Text(
              swedish
                  ? 'Ingen lösning i innehållspaketet passar svaren än. Ändra '
                        'ett svar, markera Problem/Möjlighet eller skriv en egen '
                        'instruktion.'
                  : 'No solution in the content package fits the answers yet. '
                        'Change an answer, mark a Problem/Opportunity or write '
                        'your own instruction.',
              key: const Key('live2-no-solutions'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    final shown = _all ? solutions : solutions.take(shownSolutions).toList();
    final more = solutions.length - shown.length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        key: const Key('live2-solutions'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // "Lösningar", the open flags they answer and "Fler frågor".
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SolutionsHeading(controller: controller),
          ),
          for (final solution in shown)
            _SolutionCard(controller: controller, solution: solution),
          if (more > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('live2-solutions-more'),
                icon: const Icon(Icons.expand_more),
                label: Text(
                  swedish ? 'Visa fler ($more)' : 'Show more ($more)',
                ),
                onPressed: () => setState(() => _all = true),
              ),
            ),
        ],
      ),
    );
  }
}

class _SolutionCard extends StatelessWidget {
  const _SolutionCard({required this.controller, required this.solution});
  final LiveWorkspaceController controller;
  final SolutionSuggestion solution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final response = solution.response;
    final color = matchColor(
      solution.percent,
      controller.content.solutionThreshold,
    );
    final situation = controller.content.areas
        .where((item) => item.id == response.area)
        .firstOrNull
        ?.situation;
    final style = situationStyle(situation);
    return Card(
      key: Key('live2-solution-${response.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      color: Color.alphaBlend(
        color.withValues(alpha: 0.08),
        theme.colorScheme.surfaceContainerLow,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 2),
      ),
      child: InkWell(
        onTap: () =>
            unawaited(showLiveSolutionSheet(context, controller, solution)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      response.command.of(swedish: swedish),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Row(
                      key: Key('live2-solution-phase-${response.id}'),
                      children: [
                        if (style != null) ...[
                          Icon(style.icon, size: 14, color: style.color),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            [
                              if (situation != null)
                                situationLabel(situation).of(swedish: swedish),
                              _standingText[solution.standing]!.of(
                                swedish: swedish,
                              ),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    ExperienceLine(summary: controller.summaries[response.id]),
                  ],
                ),
              ),
              _Percent(percent: solution.percent, color: color),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// How much of the solution the answers hit, in its colour.
class _Percent extends StatelessWidget {
  const _Percent({required this.percent, required this.color});
  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: SizedBox.square(
      dimension: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: percent / 100,
            strokeWidth: 4,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
          Text(
            '$percent',
            key: const Key('live2-solution-percent'),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The whole solution: what to do, why, what it needs (✓ ? ✗) with the
/// answers given, risks and when to stop. It follows the answers: a
/// change made in it shows at once.
Future<void> showLiveSolutionSheet(
  BuildContext context,
  LiveWorkspaceController controller,
  SolutionSuggestion solution,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (sheetContext) => ListenableBuilder(
    listenable: controller,
    builder: (_, _) => _sheet(sheetContext, controller, solution),
  ),
);

Widget _sheet(
  BuildContext sheetContext,
  LiveWorkspaceController controller,
  SolutionSuggestion opened,
) {
  final theme = Theme.of(sheetContext);
  final swedish = AppStrings.of(sheetContext).isSwedish;
  final response = opened.response;
  final now = controller.solutions
      .where((item) => item.response.id == response.id)
      .firstOrNull;
  final solution = now ?? opened;
  String text(ContentLabel label) => label.of(swedish: swedish);
  Widget section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );
  Widget bullet(ContentLabel label) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text('• ${text(label)}'),
  );
  return DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.8,
    maxChildSize: 0.95,
    builder: (_, scroll) => ListView(
      key: const Key('live2-solution-sheet'),
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        SituationTag(content: controller.content, area: response.area),
        const SizedBox(height: 8),
        Text(
          text(response.command),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          now == null
              ? (swedish
                    ? '${text(response.name)} · Passar inte svaren längre'
                    : '${text(response.name)} · No longer fits the answers')
              : '${text(response.name)} · ${solution.percent} % · '
                    '${text(_standingText[solution.standing]!)}',
          key: const Key('live2-solution-standing'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: matchColor(
              solution.percent,
              controller.content.solutionThreshold,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(text(response.instruction), style: theme.textTheme.bodyLarge),
        if (response.why != null)
          section(swedish ? 'Varför' : 'Why', [Text(text(response.why!))]),
        // In match tempo the choice comes before the reading (step 4c).
        SolutionActions(
          controller: controller,
          solution: solution,
          sheetContext: sheetContext,
        ),
        if (response.effect != null)
          section(swedish ? 'Förväntad effekt' : 'Expected effect', [
            Text(text(response.effect!)),
          ]),
        if (solution.checks.isNotEmpty)
          section(
            swedish
                ? 'Bygger på – tryck för att ändra'
                : 'Built on – tap to change',
            [
              for (final check in solution.checks)
                SolutionCheckRow(
                  key: ValueKey(check.question),
                  controller: controller,
                  check: check,
                ),
              for (final prerequisite in response.prerequisites)
                bullet(prerequisite),
            ],
          )
        else if (response.prerequisites.isNotEmpty)
          section(swedish ? 'Förutsättningar' : 'Conditions', [
            for (final prerequisite in response.prerequisites)
              bullet(prerequisite),
          ]),
        ExperienceSection(summary: controller.summaries[response.id]),
        if (response.risks.isNotEmpty)
          section(swedish ? 'Risker' : 'Risks', [
            for (final risk in response.risks) bullet(risk),
          ]),
        if (response.abort != null)
          section(swedish ? 'Avbryt om' : 'Stop if', [
            Text(text(response.abort!)),
          ]),
        // E4: the coach who plans matches rewrites it for the team; the
        // match that is running keeps what it has.
        if (controller.canDecide && controller.analysis.teamId != null)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: OutlinedButton.icon(
              key: const Key('live2-solution-rewrite'),
              icon: const Icon(Icons.edit_outlined),
              label: Text(
                swedish
                    ? 'Skriv om för laget (från nästa match)'
                    : 'Rewrite for the team (from the next match)',
              ),
              onPressed: () => unawaited(
                editTeamSolution(
                  sheetContext,
                  teamId: controller.analysis.teamId!,
                  start: (store) => switch (store.solution(response.id)) {
                    final found? => SolutionDraft.fromJson(found.json),
                    null => null,
                  },
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
