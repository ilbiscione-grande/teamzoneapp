/// The coach's chosen situation (2026-12-14, Problem och Möjlighet §6):
/// a band that says what is in focus, with Avsluta. Shown in Matchläge
/// and Fördjupat, on every device; a priority, not a lock – the rest of
/// the analysis stays where it is.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';

class FocusBand extends StatelessWidget {
  const FocusBand({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final focus = controller.focus;
    if (focus == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final swedish = AppStrings.of(context).isSwedish;
    final problem = focus.situation.type == 'problem';
    final color = problem ? scheme.errorContainer : scheme.tertiaryContainer;
    final onColor = problem
        ? scheme.onErrorContainer
        : scheme.onTertiaryContainer;
    return Material(
      key: const Key('live2-focus'),
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Icon(
              problem ? Icons.report_problem_outlined : Icons.lightbulb_outline,
              size: 18,
              color: onColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${swedish ? 'Fokus' : 'Focus'}: '
                '${focus.situation.label.of(swedish: swedish)}',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: onColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (controller.canEdit)
              TextButton(
                key: const Key('live2-focus-end'),
                style: TextButton.styleFrom(
                  foregroundColor: onColor,
                  minimumSize: const Size(48, 40),
                ),
                onPressed: () => unawaited(controller.endFocus()),
                child: Text(swedish ? 'Avsluta' : 'End'),
              ),
          ],
        ),
      ),
    );
  }
}
