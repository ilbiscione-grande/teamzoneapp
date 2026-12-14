/// The way towards a solution (2026-12-14, kompletteringar §4): when the
/// answers point at a concrete possibility but something critical is not
/// known yet, the coach sees it – the solution, what it rests on, and
/// what is left to look into. One, the most relevant; it turns into the
/// recommendation once what it needs is confirmed. No button: what is
/// left is asked in the tracks.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';

/// The solution still to look into that has most to stand on: at least
/// one thing it needs already holds. A chosen situation's own go first
/// (the list's order).
SolutionSuggestion? pathToSolution(LiveWorkspaceController controller) {
  for (final solution in controller.allSolutions) {
    if (solution.category != SolutionCategory.investigate) continue;
    if (solution.checks.any((c) => c.state == CheckState.fails)) continue;
    final held = solution.checks.any(
      (c) => c.state == CheckState.holds || c.state == CheckState.once,
    );
    if (held) return solution;
  }
  return null;
}

class MatchPath extends StatelessWidget {
  const MatchPath({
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
    final response = solution.response;
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final ground = [
      for (final insight in solution.insights)
        (insight.short ?? insight.label).of(swedish: swedish),
      if (solution.insights.isEmpty)
        for (final check in solution.checks)
          if (check.state == CheckState.holds) check.label.of(swedish: swedish),
    ];
    final left = [
      for (final check in solution.checks)
        if (check.state == CheckState.unknown ||
            check.state == CheckState.partly)
          check.label.of(swedish: swedish)
        else if (check.state == CheckState.once)
          '${check.label.of(swedish: swedish)} '
              '(${swedish ? 'sett en gång' : 'seen once'})',
    ];
    return Card(
      key: const Key('mm-path'),
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: swedish ? 'MÖJLIG  ' : 'POSSIBLE  ',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 0.6,
                    ),
                  ),
                  TextSpan(
                    text: response.command.of(swedish: swedish),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              key: Key('mm-path-${response.id}'),
            ),
            if (ground.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '${swedish ? 'Grund' : 'Based on'}: ${ground.join(' · ')}',
                key: const Key('mm-path-ground'),
                style: quiet,
              ),
            ],
            if (left.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                '${swedish ? 'Återstår att undersöka' : 'Still to find out'}: '
                '${left.join(' · ')}',
                key: const Key('mm-path-left'),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
