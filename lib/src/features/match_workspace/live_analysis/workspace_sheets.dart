/// The workspace's sheets (Live Analysis 2.0, step 1d): a question to
/// answer or change, Problem/Möjlighet by area, set pieces, and Övrigt
/// (every question by area) – all without leaving the workspace.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_question.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

Future<void> _sheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: builder,
    );

/// [question] to answer, or to change: the answer given now is marked; a
/// tap on another replaces it (the old one stays in the history).
Future<void> showLiveQuestionSheet(
  BuildContext context,
  LiveWorkspaceController controller,
  ContentQuestion question,
) => _sheet(context, (sheetContext) {
  final swedish = AppStrings.of(sheetContext).isSwedish;
  final given = controller.answers[question.id];
  final stale = controller.result.standing[question.id] == AnswerStanding.stale;
  return SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stale)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              swedish
                  ? 'Verifiera: det den bygger på har ändrats.'
                  : 'Verify: what it builds on has changed.',
              key: const Key('live2-verify-note'),
            ),
          ),
        LiveQuestionCard(
          question: question,
          heading: QuestionHeading(
            content: controller.content,
            question: question,
          ),
          selected: given == null ? const {} : answerValues(given),
          enabled: controller.canEdit,
          onAnswer: (values) {
            Navigator.of(sheetContext).pop();
            unawaited(controller.answer(question, values));
          },
        ),
      ],
    ),
  );
});

/// Problem (`problem`) or Möjlighet (`opportunity`): one tap on a
/// concrete situation ("Vi fastnar i uppspelet", 2026-12-14), or – below,
/// and for a package without situations – on the area.
Future<void> showLiveFlagSheet(
  BuildContext context,
  LiveWorkspaceController controller,
  String type,
) => _sheet(context, (sheetContext) {
  final theme = Theme.of(sheetContext);
  final swedish = AppStrings.of(sheetContext).isSwedish;
  final areas = controller.content.areas.where((area) => area.flaggable);
  final situations = controller.content.situations.where(
    (situation) => situation.type == type,
  );
  final current = controller.focus?.situation.id;
  return ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    children: [
      Text(
        situations.isNotEmpty
            ? (type == 'problem'
                  ? (swedish ? 'Vilket problem?' : 'Which problem?')
                  : (swedish ? 'Vilken möjlighet?' : 'Which opportunity?'))
            : type == 'problem'
            ? (swedish ? 'Problem – var?' : 'Problem – where?')
            : (swedish ? 'Möjlighet – var?' : 'Opportunity – where?'),
        style: theme.textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      for (final situation in situations)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FilledButton(
            key: Key('live2-situation-${situation.id}'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              alignment: Alignment.centerLeft,
            ),
            onPressed: situation.id == current
                ? null
                : () {
                    Navigator.of(sheetContext).pop();
                    unawaited(controller.chooseSituation(situation));
                  },
            child: Text(situation.label.of(swedish: swedish)),
          ),
        ),
      if (situations.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          swedish ? 'Eller ett område' : 'Or an area',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
      ],
      for (final area in areas)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FilledButton.tonal(
            key: Key('live2-area-${area.id}'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: () {
              Navigator.of(sheetContext).pop();
              unawaited(controller.flag(type, area));
            },
            child: Text(area.label.of(swedish: swedish)),
          ),
        ),
    ],
  );
});

/// A set piece: whose, then the type (one tap registers).
Future<void> showLiveSetPieceSheet(
  BuildContext context,
  LiveWorkspaceController controller,
) => _sheet(context, (sheetContext) {
  var side = 'them';
  return StatefulBuilder(
    builder: (context, setState) {
      final swedish = AppStrings.of(context).isSwedish;
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SegmentedButton<String>(
            key: const Key('live2-set-piece-side'),
            segments: [
              for (final entry in setPieceSides.entries)
                ButtonSegment(
                  value: entry.key,
                  label: Text(entry.value.of(swedish: swedish)),
                ),
            ],
            selected: {side},
            onSelectionChanged: (value) => setState(() => side = value.first),
          ),
          const SizedBox(height: 12),
          for (final type in setPieceTypes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton.tonal(
                key: Key('live2-set-piece-${type.id}'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(controller.setPiece(type, side));
                },
                child: Text(type.label.of(swedish: swedish)),
              ),
            ),
        ],
      );
    },
  );
});

/// Övrigt: every question by area, suggested or not. Answered ones show
/// their answer; a tap answers or changes.
Future<void> showLiveOtherSheet(
  BuildContext context,
  LiveWorkspaceController controller,
) => _sheet(
  context,
  (sheetContext) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.85,
    maxChildSize: 0.95,
    builder: (context, scroll) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final swedish = AppStrings.of(context).isSwedish;
        final answers = controller.answers;
        return ListView(
          controller: scroll,
          key: const Key('live2-other-list'),
          children: [
            for (final area in controller.content.areas)
              ExpansionTile(
                key: Key('live2-other-area-${area.id}'),
                title: SituationTag(content: controller.content, area: area.id),
                children: [
                  // Step 4a: the opponent changed here – ask its questions
                  // again, without starting over.
                  if (controller.canEdit &&
                      controller.content.questions.any(
                        (q) => q.area == area.id && answers.containsKey(q.id),
                      ))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: Key('live2-reopen-${area.id}'),
                        icon: const Icon(Icons.restart_alt),
                        label: Text(
                          swedish
                              ? 'De har ändrat sig här – fråga igen'
                              : 'They changed here – ask again',
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          unawaited(controller.reopen(area));
                        },
                      ),
                    ),
                  for (final question in controller.content.questions)
                    if (question.area == area.id)
                      ListTile(
                        key: Key('live2-other-${question.id}'),
                        title: Text(question.label.of(swedish: swedish)),
                        subtitle: answers[question.id] == null
                            ? null
                            : Text(
                                answerText(
                                  question,
                                  answerValues(answers[question.id]!),
                                  swedish: swedish,
                                ),
                              ),
                        trailing: answers[question.id] == null
                            ? null
                            : const Icon(Icons.check, size: 18),
                        onTap: () => unawaited(
                          showLiveQuestionSheet(context, controller, question),
                        ),
                      ),
                ],
              ),
          ],
        );
      },
    ),
  ),
);

/// The answer's text, as the package reads now.
String answerText(
  ContentQuestion question,
  Set<String> values, {
  required bool swedish,
}) => [
  for (final answer in question.allAnswers)
    if (values.contains(answer.id)) answer.label.of(swedish: swedish),
].join(', ');
