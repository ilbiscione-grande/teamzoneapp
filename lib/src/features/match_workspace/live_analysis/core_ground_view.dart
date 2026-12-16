/// T3.2 (2026-12-16): the opponent's base formation, apart from the
/// tracks, and each track's ground picture as three compact choices. A new
/// analysis opens the first unanswered one, one tap registers it and the
/// next opens: three observations, three taps (§6.5). Any order, Hoppa
/// (nothing registered), close, change, Oklart – and never a step that
/// blocks the rest.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';

/// Tap targets (§5.4).
const coreTapSize = 44.0;

/// The base formation: one line, its answers under it when opened.
class CoreBaseFormation extends StatelessWidget {
  const CoreBaseFormation({super.key, required this.controller});
  final CoreMatchController controller;

  @override
  Widget build(BuildContext context) {
    final question = controller.baseFormation;
    if (question == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final value = _valueLabel(controller, question, swedish: swedish);
    final open = controller.formationOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const Key('core-formation'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => controller.formationOpen = !open,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: coreTapSize),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    swedish ? 'Grundformation' : 'Base formation',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    value ?? '–',
                    key: const Key('core-formation-value'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        if (open)
          _Options(
            controller: controller,
            question: question,
            onClose: () => controller.formationOpen = false,
          ),
      ],
    );
  }
}

/// A track's ground picture: three cells, the open one's answers below.
class CoreGroundCard extends StatelessWidget {
  const CoreGroundCard({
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
    final questions = controller.ground(track);
    final open = controller.groundOpen(track);
    final openQuestion = questions.where((q) => q.id == open).firstOrNull;
    return Card(
      key: Key('core-ground-$track'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final question in questions)
                  Expanded(
                    child: _Cell(
                      controller: controller,
                      question: question,
                      open: question.id == open,
                      recheck: false,
                      onTap: () => controller.toggleGround(track, question.id),
                      swedish: swedish,
                    ),
                  ),
              ],
            ),
            if (openQuestion != null) ...[
              const SizedBox(height: 6),
              Text(
                openQuestion.label.of(swedish: swedish),
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 4),
              _Options(
                controller: controller,
                question: openQuestion,
                onSkip: controller.valuesOf(openQuestion.id) == null
                    ? () => controller.skipGround(track, openQuestion.id)
                    : null,
                onClose: () => controller.toggleGround(track, openQuestion.id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.controller,
    required this.question,
    required this.open,
    required this.recheck,
    required this.onTap,
    required this.swedish,
  });
  final CoreMatchController controller;
  final ContentQuestion question;
  final bool open, recheck;
  final VoidCallback onTap;
  final bool swedish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = _valueLabel(controller, question, swedish: swedish);
    final label = question.label.of(swedish: swedish);
    // Three to a phone's width: the full name when it is short, else the
    // package's short one.
    final name = label.length <= 14
        ? label
        : question.short?.of(swedish: swedish) ?? label;
    return InkWell(
      key: Key('core-ground-cell-${question.id}'),
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: coreTapSize + 8),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          color: open ? theme.colorScheme.secondaryContainer : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value ?? '–',
              key: Key('core-ground-value-${question.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: value == null
                    ? theme.colorScheme.onSurfaceVariant
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The answers of [question] as chips; the chosen one marked. Oklart is
/// among them; Hoppa ([onSkip]) and close are beside them.
class _Options extends StatelessWidget {
  const _Options({
    required this.controller,
    required this.question,
    required this.onClose,
    this.onSkip,
  });
  final CoreMatchController controller;
  final ContentQuestion question;
  final VoidCallback onClose;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final current = controller.valuesOf(question.id) ?? const <String>{};
    final enabled = controller.canEdit;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final answer in question.allAnswers)
          ChoiceChip(
            key: Key('core-ground-${question.id}-${answer.id}'),
            label: Text(answer.label.of(swedish: swedish)),
            selected: current.contains(answer.id),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: enabled
                ? (_) => fireAndForget(
                    controller.answerGround(question, answer.id),
                  )
                : null,
          ),
        if (onSkip != null)
          TextButton(
            key: Key('core-ground-skip-${question.id}'),
            style: TextButton.styleFrom(
              minimumSize: const Size(coreTapSize, coreTapSize),
            ),
            onPressed: onSkip,
            child: Text(swedish ? 'Hoppa' : 'Skip'),
          ),
        IconButton(
          key: Key('core-ground-close-${question.id}'),
          tooltip: swedish ? 'Stäng' : 'Close',
          icon: const Icon(Icons.close, size: 18),
          onPressed: onClose,
        ),
      ],
    );
  }
}

String? _valueLabel(
  CoreMatchController controller,
  ContentQuestion question, {
  required bool swedish,
}) {
  final values = controller.valuesOf(question.id);
  if (values == null || values.isEmpty) return null;
  return [
    for (final answer in question.allAnswers)
      if (values.contains(answer.id)) answer.label.of(swedish: swedish),
  ].join(', ');
}

/// The short text of [question]'s current answer (for Underlag).
String? answerText(
  CoreMatchController controller,
  ContentQuestion question, {
  required bool swedish,
}) => _valueLabel(controller, question, swedish: swedish);
