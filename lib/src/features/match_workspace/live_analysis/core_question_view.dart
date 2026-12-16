/// T3.2 (2026-12-16): the deepening, one question card per track – the
/// engine's at most four unanswered questions behind it, four big answer
/// buttons, swipe or arrows between them, Hoppa without registering,
/// Tillbaka, and the answers given so far a tap away (§7). Every other
/// question of the track is reached under Alla frågor (Fördjupat).
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_ground_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

class CoreQuestionCard extends StatelessWidget {
  const CoreQuestionCard({
    super.key,
    required this.controller,
    required this.track,
  });
  final CoreMatchController controller;
  final String track;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final list = controller.questions(track);
    final question = controller.shown(track);
    final at = controller.position(track);
    final answered = controller.answered(track);
    final checks = answered
        .where((item) => controller.recheck.contains(item.definitionKey))
        .length;
    final current = question == null ? null : controller.valuesOf(question.id);
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final head = Row(
      children: [
        Text(
          question == null
              ? (swedish ? 'Fördjupning' : 'Deepening')
              : at < 0
              ? (swedish ? 'Besvarad' : 'Answered')
              : '${at + 1}/${list.length}',
          key: Key('core-question-position-$track'),
          style: muted,
        ),
        const Spacer(),
        if (answered.isNotEmpty)
          Flexible(
            child: TextButton(
              key: Key('core-answered-$track'),
              style: TextButton.styleFrom(
                minimumSize: const Size(coreTapSize, coreTapSize),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => showCoreAnswers(context, controller, track),
              child: Text(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                [
                  swedish
                      ? '${answered.length} svar'
                      : '${answered.length} answers',
                  if (checks > 0)
                    swedish ? '$checks att kontrollera' : '$checks to check',
                ].join(' · '),
              ),
            ),
          ),
        IconButton(
          key: Key('core-all-questions-$track'),
          tooltip: swedish ? 'Alla frågor' : 'All questions',
          icon: const Icon(Icons.list, size: 20),
          onPressed: () => showCoreAllQuestions(context, controller, track),
        ),
      ],
    );
    if (question == null) {
      return Card(
        key: Key('core-question-$track'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              Text(
                swedish
                    ? 'Ingen fråga föreslås just nu.'
                    : 'No question suggested right now.',
                key: Key('core-question-none-$track'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final recheck = controller.recheck.contains(question.id);
    return Card(
      key: Key('core-question-$track'),
      margin: EdgeInsets.zero,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (details) {
          final speed = details.primaryVelocity ?? 0;
          if (speed.abs() < 200) return;
          controller.move(track, speed < 0 ? 1 : -1);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              if (recheck)
                Text(
                  swedish
                      ? 'Kontrollera – matchbilden har ändrats'
                      : 'Check – the match picture changed',
                  key: Key('core-question-recheck-$track'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  question.label.of(swedish: swedish),
                  key: Key('core-question-text-$track'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (question.hint != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 8),
                  child: Text(
                    question.hint!.of(swedish: swedish),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: CoreAnswerButtons(
                  keyPrefix: 'core-answer-$track',
                  answers: question.allAnswers,
                  selected: current ?? const {},
                  enabled: controller.canEdit,
                  swedish: swedish,
                  onAnswer: (value) =>
                      fireAndForget(controller.answer(track, question, value)),
                ),
              ),
              Row(
                children: [
                  IconButton(
                    key: Key('core-question-back-$track'),
                    tooltip: swedish ? 'Tillbaka' : 'Back',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: controller.canGoBack(track)
                        ? () => controller.back(track)
                        : null,
                  ),
                  Expanded(
                    child: _Dots(
                      count: list.length,
                      at: at,
                      onTap: (index) =>
                          controller.open(track, list[index].question),
                    ),
                  ),
                  TextButton(
                    key: Key('core-question-skip-$track'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(coreTapSize, coreTapSize),
                    ),
                    onPressed: list.length > 1
                        ? () => controller.skip(track)
                        : null,
                    child: Text(swedish ? 'Hoppa' : 'Skip'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four big buttons in one row (two by two when narrow).
class CoreAnswerButtons extends StatelessWidget {
  const CoreAnswerButtons({
    super.key,
    required this.keyPrefix,
    required this.answers,
    required this.selected,
    required this.enabled,
    required this.swedish,
    required this.onAnswer,
    this.colors = const {},
  });
  final String keyPrefix;
  final List<ContentAnswer> answers;
  final Set<String> selected;
  final bool enabled, swedish;
  final ValueChanged<String> onAnswer;

  /// Answer id → its colour (the evaluation's Ja/Delvis/Nej).
  final Map<String, Color> colors;

  @override
  Widget build(BuildContext context) {
    Widget button(ContentAnswer answer) {
      final chosen = selected.contains(answer.id);
      final color = colors[answer.id];
      final child = Text(
        answer.label.of(swedish: swedish),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
      final style = ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 4),
        ),
        backgroundColor: color == null
            ? null
            : WidgetStatePropertyAll(color.withValues(alpha: chosen ? .5 : .2)),
      );
      return chosen
          ? FilledButton(
              key: Key('$keyPrefix-${answer.id}'),
              style: style,
              onPressed: enabled ? () => onAnswer(answer.id) : null,
              child: child,
            )
          : FilledButton.tonal(
              key: Key('$keyPrefix-${answer.id}'),
              style: style,
              onPressed: enabled ? () => onAnswer(answer.id) : null,
              child: child,
            );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final perRow = box.maxWidth < 280 ? 2 : answers.length;
        final rows = <List<ContentAnswer>>[];
        for (var i = 0; i < answers.length; i += perRow) {
          rows.add(answers.sublist(i, (i + perRow).clamp(0, answers.length)));
        }
        return Column(
          children: [
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    for (final (i, answer) in row.indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(child: button(answer)),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.at, required this.onTap});
  final int count, at;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          InkResponse(
            onTap: () => onTap(i),
            radius: 16,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == at ? color.primary : null,
                  border: Border.all(color: color.outline),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Tidigare svar (§7.3): the track's answers, newest first; a tap puts
/// one on the card to look at or change.
Future<void> showCoreAnswers(
  BuildContext context,
  CoreMatchController controller,
  String track,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final swedish = AppStrings.of(context).isSwedish;
      final items = controller.answered(track);
      return _SheetList(
        key: const Key('core-answers-sheet'),
        title: swedish ? 'Tidigare svar' : 'Answers so far',
        children: [
          for (final item in items)
            if (controller.content.question(item.definitionKey!)
                case final question?)
              _QuestionTile(
                controller: controller,
                question: question,
                item: item,
                onTap: () {
                  controller.open(track, question);
                  Navigator.of(context).pop();
                },
              ),
        ],
      );
    },
  ),
);

/// Alla frågor (Fördjupat, §7.2): every deepening question of the track,
/// in its groups; a tap puts it on the card.
Future<void> showCoreAllQuestions(
  BuildContext context,
  CoreMatchController controller,
  String track,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final swedish = AppStrings.of(context).isSwedish;
      final theme = Theme.of(context);
      final answers = controller.live.answers;
      String? group;
      final children = <Widget>[];
      for (final question in controller.content.questions) {
        if (question.track != track || isGround(question)) continue;
        if (question.group != group) {
          group = question.group;
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                _groupName(group, swedish: swedish),
                style: theme.textTheme.labelLarge,
              ),
            ),
          );
        }
        children.add(
          _QuestionTile(
            controller: controller,
            question: question,
            item: answers[question.id],
            onTap: () {
              controller.open(track, question);
              Navigator.of(context).pop();
            },
          ),
        );
      }
      return _SheetList(
        key: const Key('core-all-sheet'),
        title: swedish ? 'Alla frågor' : 'All questions',
        children: children,
      );
    },
  ),
);

String _groupName(String? group, {required bool swedish}) {
  final letter = group?.split('_').first.toUpperCase();
  return letter == null
      ? (swedish ? 'Övriga' : 'Other')
      : (swedish ? 'Grupp $letter' : 'Group $letter');
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({
    required this.controller,
    required this.question,
    required this.item,
    required this.onTap,
  });
  final CoreMatchController controller;
  final ContentQuestion question;
  final AnalysisItem? item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final value = item == null
        ? null
        : answerText(controller, question, swedish: swedish);
    final recheck = controller.recheck.contains(question.id);
    return ListTile(
      key: Key('core-question-tile-${question.id}'),
      title: Text(question.label.of(swedish: swedish)),
      subtitle: value == null && !recheck
          ? null
          : Text(
              [
                ?value,
                if (recheck) swedish ? 'Kontrollera' : 'Check',
              ].join(' · '),
              style: recheck
                  ? TextStyle(color: theme.colorScheme.tertiary)
                  : null,
            ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _SheetList extends StatelessWidget {
  const _SheetList({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .7,
    maxChildSize: .95,
    builder: (context, scroll) => ListView(
      controller: scroll,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (children.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              AppStrings.of(context).isSwedish ? 'Inget ännu.' : 'Nothing yet.',
            ),
          ),
        ...children,
      ],
    ),
  );
}

/// The answer ids of [item] (re-exported for the views).
Set<String> valuesOfItem(AnalysisItem item) => answerValues(item);
