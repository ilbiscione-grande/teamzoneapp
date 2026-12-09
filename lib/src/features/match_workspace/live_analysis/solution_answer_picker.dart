/// Picking what a solution builds on (own solutions, step E3): a question
/// from the package, grouped by area, then the answers that fit – the
/// same answers the coach taps in the analysis.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

/// The answers a solution can build on: not Oklart or Annat.
List<ContentAnswer> pickableAnswers(ContentQuestion question) => [
  for (final answer in question.allAnswers)
    if (answer.id != unclearAnswer.id && answer.id != otherAnswer.id) answer,
];

/// A question, then its answers. Returns the question and the answers
/// picked (none: nothing changes). [current] marks those already picked.
Future<(String, Set<String>)?> pickSolutionAnswers(
  BuildContext context,
  AnalysisContent content, {
  required String title,
  Map<String, Set<String>> current = const {},
  String? question,
}) async {
  final id = question ?? await _pickQuestion(context, content, title, current);
  if (id == null || !context.mounted) return null;
  final picked = content.question(id);
  if (picked == null) return null;
  final answers = await _pickAnswers(context, picked, current[id] ?? {});
  return answers == null ? null : (id, answers);
}

Future<String?> _pickQuestion(
  BuildContext context,
  AnalysisContent content,
  String title,
  Map<String, Set<String>> current,
) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheetContext) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.8,
    maxChildSize: 0.95,
    builder: (context, scroll) {
      final swedish = AppStrings.of(context).isSwedish;
      return ListView(
        controller: scroll,
        key: const Key('sol-question-list'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final area in content.areas)
            if (content.questions.any((q) => q.area == area.id))
              ExpansionTile(
                key: Key('sol-area-group-${area.id}'),
                tilePadding: EdgeInsets.zero,
                title: SituationTag(content: content, area: area.id),
                children: [
                  for (final question in content.questions)
                    if (question.area == area.id)
                      ListTile(
                        key: Key('sol-q-${question.id}'),
                        dense: true,
                        title: Text(question.label.of(swedish: swedish)),
                        trailing: current.containsKey(question.id)
                            ? const Icon(Icons.check)
                            : const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(sheetContext, question.id),
                      ),
                ],
              ),
        ],
      );
    },
  ),
);

Future<Set<String>?> _pickAnswers(
  BuildContext context,
  ContentQuestion question,
  Set<String> current,
) => showModalBottomSheet<Set<String>>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheetContext) {
    final chosen = {...current};
    return StatefulBuilder(
      builder: (context, setState) {
        final swedish = AppStrings.of(context).isSwedish;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  question.label.of(swedish: swedish),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  swedish
                      ? 'Tryck på svaren som passar.'
                      : 'Tap the answers that fit.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final answer in pickableAnswers(question))
                      FilterChip(
                        key: Key('sol-a-${answer.id}'),
                        label: Text(answer.label.of(swedish: swedish)),
                        selected: chosen.contains(answer.id),
                        onSelected: (on) => setState(
                          () => on
                              ? chosen.add(answer.id)
                              : chosen.remove(answer.id),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('sol-pick-done'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => Navigator.pop(sheetContext, chosen),
                  child: Text(swedish ? 'Klar' : 'Done'),
                ),
              ],
            ),
          ),
        );
      },
    );
  },
);
