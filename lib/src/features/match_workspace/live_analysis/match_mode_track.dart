/// One of Matchläge's two question tracks (2026-12-13): **Vi har bollen**
/// on top, **De har bollen** below, always in the same place. One tap
/// registers an answer, no Klar and no confirmation; a multi-answer
/// question collects the taps and registers 2 s after the last. **?** is
/// Oklart. Not seen yet needs nothing: the question just stays.
///
/// A group to swipe through (2026-12-14): a few relevant questions, one
/// in front. A swipe, ‹ › or ←/→ brings another – never an answer. An
/// answered one stays a swipe back, to look at or correct. Above the
/// question: the area, what we know there, and why it is asked.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    required this.group,
  });

  final LiveWorkspaceController controller;

  /// [trackUs] or [trackThem].
  final String track;

  /// Its questions, one in front.
  final TrackGroup group;

  @override
  State<MatchTrack> createState() => _MatchTrackState();
}

class _MatchTrackState extends State<MatchTrack> {
  var _picked = <String>{};
  Timer? _settle;
  var _drag = 0.0;
  final _focus = FocusNode(debugLabel: 'mm-track');

  ContentQuestion? get _question {
    final id = widget.group.current;
    return id == null ? null : widget.controller.content.question(id);
  }

  @override
  void didUpdateWidget(MatchTrack old) {
    super.didUpdateWidget(old);
    if (old.group.current != widget.group.current) {
      _settle?.cancel();
      _picked = {};
    }
  }

  @override
  void dispose() {
    _settle?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _move(int delta) => widget.controller.moveInTrack(widget.track, delta);

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _move(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _move(1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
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
    final question = _question;
    final group = widget.group;
    final edit = widget.controller.canEdit;
    final area = question == null
        ? null
        : widget.controller.content.areas
              .where((a) => a.id == question.area)
              .firstOrNull
              ?.label
              .of(swedish: swedish);
    final index = group.index;
    final canBack = group.ids.isNotEmpty && index > 0;
    final canOn =
        group.ids.isNotEmpty &&
        index < group.ids.length - 1 &&
        group.current != null;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: GestureDetector(
        // A swipe brings another question; it never answers.
        behavior: HitTestBehavior.translucent,
        onTap: _focus.requestFocus,
        // A swipe by distance or speed; a short, slow drag is nothing.
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragUpdate: (details) => _drag += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final speed = details.primaryVelocity ?? 0;
          if (_drag < -60 || speed < -300) {
            _move(1);
          } else if (_drag > 60 || speed > 300) {
            _move(-1);
          }
          _drag = 0;
        },
        child: Container(
          key: Key('mm-track-${widget.track}'),
          padding: const EdgeInsets.fromLTRB(12, 4, 0, 10),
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
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: title,
                            style: TextStyle(
                              color: style.color,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                          if (area != null) TextSpan(text: ' – $area'),
                        ],
                      ),
                      key: Key('mm-area-${widget.track}'),
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                  if (group.ids.length > 1 ||
                      (group.ids.isNotEmpty && group.current == null)) ...[
                    _Arrow(
                      key: Key('mm-prev-${widget.track}'),
                      icon: Icons.chevron_left,
                      tooltip: swedish ? 'Föregående fråga' : 'Previous',
                      onPressed: canBack ? () => _move(-1) : null,
                    ),
                    _Dots(
                      group: group,
                      color: style.color,
                      track: widget.track,
                    ),
                    _Arrow(
                      key: Key('mm-next-${widget.track}'),
                      icon: Icons.chevron_right,
                      tooltip: swedish ? 'Nästa fråga' : 'Next',
                      onPressed: canOn ? () => _move(1) : null,
                    ),
                  ],
                ],
              ),
              if (question == null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2, right: 8),
                  child: Text(
                    swedish
                        ? 'Inget att fråga just nu.'
                        : 'Nothing to ask now.',
                    key: Key('mm-empty-${widget.track}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                ..._questionParts(
                  context,
                  group.open[question.id],
                  question,
                  swedish,
                  edit,
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _questionParts(
    BuildContext context,
    QuestionSuggestion? suggestion,
    ContentQuestion question,
    bool swedish,
    bool edit,
  ) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final given = controller.state.answers[question.id]?.values ?? const {};
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final purpose = purposeOf(
      controller.content,
      suggestion,
    )?.of(swedish: swedish);
    final known = knownInArea(controller, question, swedish: swedish);
    final hint = question.hint?.of(swedish: swedish);
    final main = [
      for (final answer in question.allAnswers)
        if (answer.id != unclearAnswer.id) answer,
    ];
    final unclear = question.answer(unclearAnswer.id);
    final marked = question.isMulti && _picked.isNotEmpty ? _picked : given;
    return [
      if (known.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 2, right: 8),
          child: Text(
            '${swedish ? 'Vi vet' : 'We know'}: ${known.join(' · ')}',
            key: Key('mm-known-${widget.track}'),
            style: quiet,
          ),
        ),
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
      if (hint != null)
        Padding(
          padding: const EdgeInsets.only(top: 2, right: 8),
          child: Text(hint, key: Key('mm-hint-${question.id}'), style: quiet),
        ),
      if (suggestion == null)
        Padding(
          padding: const EdgeInsets.only(top: 2, right: 8),
          child: Text(
            swedish
                ? 'Svarat – tryck för att rätta'
                : 'Answered – tap to correct',
            key: Key('mm-answered-${question.id}'),
            style: quiet,
          ),
        )
      else if (purpose != null)
        Padding(
          padding: const EdgeInsets.only(top: 2, right: 8),
          child: Text(
            suggestion.ask == QuestionAsk.first
                ? '${swedish ? 'Syfte' : 'Why'}: $purpose'
                : purpose,
            key: Key('mm-why-${question.id}'),
            style: quiet,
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

/// Why [suggestion] is asked, when it says something the coach does not
/// already see: the branch it serves ("Behövs för HITTA FRIA"), why it
/// comes again ("Ser du det igen?"), or the coach's own call (a Problem,
/// a set piece). A rule that only repeats what we know says nothing.
ContentLabel? purposeOf(
  AnalysisContent content,
  QuestionSuggestion? suggestion,
) {
  if (suggestion == null) return null;
  // Asked again: that comes first, or it looks like a repeat.
  if (suggestion.ask != QuestionAsk.first) return suggestion.why.firstOrNull;
  final need = suggestion.need;
  if (need != null) return need.why;
  for (final id in suggestion.rules) {
    final rule = content.rules.where((r) => r.id == id).firstOrNull;
    if (rule != null && rule.when.readsMarks) return rule.explain;
  }
  return null;
}

/// What we know in [question]'s area, at most two: the answers still
/// standing, the ground structure first (it changes least, so the line
/// stays the same between looks), then the newest; the question itself
/// left out.
List<String> knownInArea(
  LiveWorkspaceController controller,
  ContentQuestion question, {
  required bool swedish,
}) {
  final content = controller.content;
  final standing = controller.result.standing;
  final answers =
      controller.state.answers.values
          .where(
            (a) =>
                a.question != question.id &&
                standing[a.question] == AnswerStanding.current &&
                content.question(a.question)?.area == question.area &&
                !a.values.contains(unclearAnswer.id),
          )
          .toList()
        ..sort((a, b) {
          final ground = levelOf(
            content,
            content.question(a.question)!,
          ).compareTo(levelOf(content, content.question(b.question)!));
          if (ground != 0) return ground;
          return b.order.compareTo(a.order);
        });
  return [
    for (final answer in answers.take(2))
      if (content.question(answer.question) case final asked?)
        knownText(asked, answer.values, swedish: swedish),
  ];
}

/// An answer as a fact: with the question's short name when it has one
/// ("Press: Hög"); a yes/no always needs one.
String knownText(
  ContentQuestion question,
  Set<String> values, {
  required bool swedish,
}) {
  final said = [
    for (final answer in question.allAnswers)
      if (values.contains(answer.id)) answer.label.of(swedish: swedish),
  ].join(', ');
  final yesNo =
      question.type == 'yes_no_sometimes' || question.type == 'yes_partly_no';
  final name = (question.short ?? (yesNo ? question.label : null))?.of(
    swedish: swedish,
  );
  return name == null ? said : '$name: $said';
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon),
    tooltip: tooltip,
    constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
    padding: EdgeInsets.zero,
    onPressed: onPressed,
  );
}

/// Where the coach is in the group: a dot each, the one in front filled.
/// Not progress – nothing has to be answered.
class _Dots extends StatelessWidget {
  const _Dots({required this.group, required this.color, required this.track});
  final TrackGroup group;
  final Color color;
  final String track;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.outlineVariant;
    return Row(
      key: Key('mm-dots-$track'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final id in group.ids)
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: id == group.current ? color : muted,
            ),
          ),
      ],
    );
  }
}
