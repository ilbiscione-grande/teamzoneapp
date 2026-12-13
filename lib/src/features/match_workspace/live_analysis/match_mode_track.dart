/// One of Matchläge's two question tracks (2026-12-13): **Vi har bollen**
/// on top, **De har bollen** below, always in the same place. One tap
/// registers an answer, no Klar and no confirmation; a multi-answer
/// question collects the taps and registers 2 s after the last. **?** is
/// Oklart. Not seen yet needs nothing: the question just stays. **Byt**
/// sets it aside for the next in the track; it comes back later.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

/// How long a multi-answer question waits after the last tap.
const multiSettle = Duration(seconds: 2);

/// The smallest answer button: a thumb in a hurry (§18).
const minAnswerHeight = 48.0;

class MatchTrack extends StatefulWidget {
  const MatchTrack({
    super.key,
    required this.controller,
    required this.track,
    required this.suggestion,
  });

  final LiveWorkspaceController controller;

  /// [trackUs] or [trackThem].
  final String track;

  /// The question it shows; null: nothing worth asking here now.
  final QuestionSuggestion? suggestion;

  @override
  State<MatchTrack> createState() => _MatchTrackState();
}

class _MatchTrackState extends State<MatchTrack> {
  var _picked = <String>{};
  Timer? _settle;

  ContentQuestion? get _question => widget.suggestion?.question;

  @override
  void didUpdateWidget(MatchTrack old) {
    super.didUpdateWidget(old);
    if (old.suggestion?.question.id != _question?.id) {
      _settle?.cancel();
      _picked = {};
    }
  }

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  void _tap(ContentAnswer answer) {
    final question = _question;
    if (question == null) return;
    if (!question.isMulti || answer.isExclusive) {
      _settle?.cancel();
      _picked = {};
      unawaited(widget.controller.answer(question, {answer.id}));
      return;
    }
    setState(() => _picked = tapAnswer(question, _picked, answer.id));
    _settle?.cancel();
    if (_picked.isEmpty) return;
    _settle = Timer(multiSettle, () {
      final values = {..._picked};
      if (values.isNotEmpty) {
        unawaited(widget.controller.answer(question, values));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final us = widget.track == trackUs;
    final style = situationStyle(us ? 'our_ball' : 'their_ball')!;
    final title = us
        ? (swedish ? 'VI HAR BOLLEN' : 'WE HAVE THE BALL')
        : (swedish ? 'DE HAR BOLLEN' : 'THEY HAVE THE BALL');
    final suggestion = widget.suggestion;
    final question = _question;
    final edit = widget.controller.canEdit;
    return Container(
      key: Key('mm-track-${widget.track}'),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: style.color, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(style.icon, size: 16, color: style.color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: style.color,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (question != null && edit)
                TextButton(
                  key: Key('mm-pass-${widget.track}'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 36),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => widget.controller.pass(widget.track),
                  child: Text(swedish ? 'Byt' : 'Next'),
                ),
            ],
          ),
          if (question == null || suggestion == null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                swedish ? 'Inget att fråga just nu.' : 'Nothing to ask now.',
                key: Key('mm-empty-${widget.track}'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ..._questionParts(context, suggestion, question, swedish, edit),
        ],
      ),
    );
  }

  List<Widget> _questionParts(
    BuildContext context,
    QuestionSuggestion suggestion,
    ContentQuestion question,
    bool swedish,
    bool edit,
  ) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final given = controller.state.answers[question.id]?.values ?? const {};
    // Why it comes again, in a few words; a first question needs none.
    final again = suggestion.ask == QuestionAsk.first
        ? null
        : suggestion.why.firstOrNull?.of(swedish: swedish);
    // A behaviour, not a single moment (2026-12-13): the coach answers
    // what they usually do.
    final pattern =
        suggestion.ask == QuestionAsk.first &&
        observesPattern(controller.content, question);
    final main = [
      for (final answer in question.allAnswers)
        if (answer.id != unclearAnswer.id) answer,
    ];
    final unclear = question.answer(unclearAnswer.id);
    final marked = question.isMulti && _picked.isNotEmpty ? _picked : given;
    return [
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(
          question.label.of(swedish: swedish),
          key: ValueKey('mm-q-${question.id}'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      if (again != null || pattern)
        Padding(
          padding: const EdgeInsets.only(top: 2, right: 8),
          child: Text(
            again ?? (swedish ? 'Det de brukar göra' : 'What they usually do'),
            key: Key('mm-hint-${question.id}'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final answer in main)
              _AnswerButton(
                key: Key('mm-answer-${question.id}-${answer.id}'),
                label: answer.label.of(swedish: swedish),
                marked: marked.contains(answer.id),
                onPressed: edit ? () => _tap(answer) : null,
              ),
            if (unclear != null)
              _AnswerButton(
                key: Key('mm-unclear-${question.id}'),
                label: '?',
                tooltip: swedish ? 'Oklart' : 'Unclear',
                marked: marked.contains(unclear.id),
                onPressed: edit ? () => _tap(unclear) : null,
              ),
          ],
        ),
      ),
    ];
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    super.key,
    required this.label,
    required this.marked,
    required this.onPressed,
    this.tooltip,
  });

  final String label;
  final bool marked;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final size = const Size(56, minAnswerHeight);
    final text = Text(label, textAlign: TextAlign.center);
    final button = marked
        ? FilledButton(
            style: FilledButton.styleFrom(minimumSize: size),
            onPressed: onPressed,
            child: text,
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: size),
            onPressed: onPressed,
            child: text,
          );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
