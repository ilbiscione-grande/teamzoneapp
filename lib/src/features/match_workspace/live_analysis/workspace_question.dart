/// One question with its answers as large buttons (Live Analysis 2.0,
/// step 1d). A single choice is one tap; a multi is toggled and given with
/// Klar. Oklart and Hoppa sit apart, under the answers.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

class LiveQuestionCard extends StatefulWidget {
  const LiveQuestionCard({
    super.key,
    required this.question,
    required this.onAnswer,
    this.selected = const {},
    this.why = const [],
    this.onSkip,
    this.enabled = true,
    this.heading,
  });

  final ContentQuestion question;

  /// The answer given now, marked (when changing it).
  final Set<String> selected;
  final List<ContentLabel> why;
  final ValueChanged<Set<String>> onAnswer;
  final VoidCallback? onSkip;
  final bool enabled;

  /// Over the question: the situation it is about.
  final Widget? heading;

  @override
  State<LiveQuestionCard> createState() => _LiveQuestionCardState();
}

class _LiveQuestionCardState extends State<LiveQuestionCard> {
  late Set<String> _picked = {...widget.selected};

  @override
  void didUpdateWidget(LiveQuestionCard old) {
    super.didUpdateWidget(old);
    if (old.question.id != widget.question.id) {
      _picked = {...widget.selected};
    }
  }

  ContentQuestion get _question => widget.question;

  void _tap(ContentAnswer answer) {
    if (!_question.isMulti) {
      widget.onAnswer({answer.id});
      return;
    }
    setState(() => _picked = tapAnswer(_question, _picked, answer.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final all = _question.allAnswers;
    final main = [
      for (final answer in all)
        if (answer.id != unclearAnswer.id) answer,
    ];
    final unclear = _question.answer(unclearAnswer.id);
    final marked = _question.isMulti ? _picked : widget.selected;
    final why = widget.why.map((label) => label.of(swedish: swedish)).toSet();
    final textStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    Widget button(ContentAnswer answer, double height) {
      final chosen = marked.contains(answer.id);
      final onPressed = widget.enabled ? () => _tap(answer) : null;
      final style = FilledButton.styleFrom(
        minimumSize: Size.fromHeight(height),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      );
      final label = Text(
        answer.label.of(swedish: swedish),
        textAlign: TextAlign.center,
        style: chosen
            ? textStyle?.copyWith(color: theme.colorScheme.onPrimary)
            : textStyle,
      );
      final key = Key('live2-answer-${answer.id}');
      return chosen
          ? FilledButton(
              key: key,
              style: style,
              onPressed: onPressed,
              child: label,
            )
          : FilledButton.tonal(
              key: key,
              style: style,
              onPressed: onPressed,
              child: label,
            );
    }

    // Short answers (formations, numbers) share rows; long ones get a row
    // each, as large as a thumb.
    final grid =
        main.length > 4 &&
        main.every((answer) => answer.label.of(swedish: swedish).length <= 12);
    // A short screen (small phone, phone on its side; step 4c): long
    // answers two abreast, so they are in view without a scroll.
    final compact = MediaQuery.sizeOf(context).height < 700;
    final pairs = !grid && compact && main.length > 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.heading != null) ...[
          widget.heading!,
          const SizedBox(height: 8),
        ],
        Text(
          _question.label.of(swedish: swedish),
          key: const Key('live2-question'),
          style:
              (compact
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.headlineSmall)
                  ?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (why.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              why.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        SizedBox(height: compact ? 8 : 16),
        if (grid)
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2,
            children: [for (final answer in main) button(answer, 52)],
          )
        else if (pairs)
          for (var i = 0; i < main.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: button(main[i], 52)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: i + 1 < main.length
                          ? button(main[i + 1], 52)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            )
        else
          for (final answer in main)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: button(answer, 60),
            ),
        const SizedBox(height: 4),
        Row(
          children: [
            if (unclear != null)
              Expanded(
                child: OutlinedButton(
                  key: const Key('live2-answer-unclear'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: marked.contains(unclear.id)
                        ? theme.colorScheme.secondaryContainer
                        : null,
                  ),
                  onPressed: widget.enabled ? () => _tap(unclear) : null,
                  child: Text(unclear.label.of(swedish: swedish)),
                ),
              ),
            if (_question.isMulti) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('live2-done'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: widget.enabled && validAnswer(_question, _picked)
                      ? () => widget.onAnswer({..._picked})
                      : null,
                  child: Text(swedish ? 'Klar' : 'Done'),
                ),
              ),
            ],
            if (widget.onSkip != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                key: const Key('live2-skip'),
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: widget.enabled ? widget.onSkip : null,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.chevron_right),
                label: Text(swedish ? 'Hoppa' : 'Skip'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
