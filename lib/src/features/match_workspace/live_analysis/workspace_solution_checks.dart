/// What a solution builds on, in its sheet (2026-12-07, the user's wish):
/// each question with the answer already given in view, and what the
/// solution looks for when it differs. A tap opens the answers right
/// there, the current one marked, to change it without leaving the sheet.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_question.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';

class SolutionCheckRow extends StatefulWidget {
  const SolutionCheckRow({
    super.key,
    required this.controller,
    required this.check,
  });

  final LiveWorkspaceController controller;
  final SolutionCheck check;

  @override
  State<SolutionCheckRow> createState() => _SolutionCheckRowState();
}

class _SolutionCheckRowState extends State<SolutionCheckRow> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final controller = widget.controller;
    final check = widget.check;
    final question = controller.content.question(check.question);
    final given = controller.answers[check.question];
    final values = given == null ? const <String>{} : answerValues(given);
    final now = question == null || values.isEmpty
        ? null
        : answerText(question, values, swedish: swedish);
    final wanted = question == null
        ? ''
        : answerText(question, check.wanted, swedish: swedish);
    final (icon, color) = switch (check.state) {
      CheckState.holds => (Icons.check_circle, Colors.green.shade700),
      // A behaviour seen once: holds, not confirmed yet.
      CheckState.once => (Icons.check_circle_outline, Colors.green.shade700),
      CheckState.partly => (Icons.adjust, Colors.orange.shade800),
      CheckState.unknown => (
        Icons.help_outline,
        theme.colorScheme.onSurfaceVariant,
      ),
      CheckState.fails => (Icons.cancel_outlined, theme.colorScheme.error),
    };
    final lines = [
      now == null
          ? (swedish ? 'Inte besvarad än' : 'Not answered yet')
          : (swedish ? 'Ditt svar: $now' : 'Your answer: $now'),
      if (check.state == CheckState.once)
        swedish ? 'Sett en gång – se det igen' : 'Seen once – see it again',
      if (check.state != CheckState.holds &&
          check.state != CheckState.once &&
          wanted.isNotEmpty)
        swedish ? 'Passar: $wanted' : 'Fits: $wanted',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: Key('live2-check-${check.question}'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: color),
          title: Text(check.label.of(swedish: swedish)),
          subtitle: Text(
            lines.join(' · '),
            key: Key('live2-check-answer-${check.question}'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: now == null ? theme.colorScheme.onSurfaceVariant : null,
            ),
          ),
          trailing: question == null
              ? null
              : Text(
                  _open
                      ? (swedish ? 'Stäng' : 'Close')
                      : now == null
                      ? (swedish ? 'Svara' : 'Answer')
                      : (swedish ? 'Ändra' : 'Change'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
          onTap: question == null ? null : () => setState(() => _open = !_open),
        ),
        if (_open && question != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LiveQuestionCard(
              key: Key('live2-check-card-${check.question}'),
              question: question,
              selected: values,
              enabled: controller.canEdit,
              onAnswer: (picked) {
                setState(() => _open = false);
                unawaited(controller.answer(question, picked));
              },
            ),
          ),
      ],
    );
  }
}
