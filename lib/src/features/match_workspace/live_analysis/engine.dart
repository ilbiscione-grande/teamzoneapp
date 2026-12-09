/// The dependency engine (Live Analysis 2.0, step 1b): from a content
/// package and the state of the match, which questions to suggest and in
/// which order, why, which focus areas apply in block 3, and which earlier
/// answers need verifying again. Pure and deterministic: no I/O, no AI.
///
/// Dependencies only move suggestions: every question can still be
/// answered from Övrigt, and nothing is ever removed.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// Added when a rule reads the question answered last: the follow-up
/// comes at once.
const followUpBonus = 15;

/// Added when the coach has marked a Problem or Möjlighet the rule reads:
/// what the coach points at comes first.
const flagBonus = 10;

/// Taken per block a question lies ahead of the current one: the blocks
/// guide, so the next block's questions wait (but stay suggested).
const blockAheadPenalty = 20;

/// Taken per block a question lies behind: an earlier block's open
/// questions stay, after the current block's.
const blockBehindPenalty = 10;

/// How many questions a block suggests when the package does not say.
const defaultSuggestionsPerBlock = 8;

/// Whether [condition] holds in [state].
bool conditionHolds(
  Condition condition,
  AnalysisContent content,
  EngineState state,
) {
  bool holds(Condition item) => conditionHolds(item, content, state);
  return switch (condition) {
    AllCondition(:final items) => items.every(holds),
    AnyCondition(:final items) => items.any(holds),
    NotCondition(:final inner) => !holds(inner),
    AnswerCondition(:final question, :final answers) =>
      state.answers[question]?.values.any(answers.contains) ?? false,
    AnsweredCondition(:final question) => state.answers.containsKey(question),
    UnansweredCondition(:final question) => !state.answers.containsKey(
      question,
    ),
    UnclearCondition(:final question) => _unclear(content, state, question),
    FlagCondition(:final type, :final area) => state.flags.any(
      (flag) => flag.type == type && (area == null || flag.area == area),
    ),
    SetPieceCondition(:final types, :final side, :final min) =>
      state.setPieces
              .where(
                (piece) =>
                    (types.isEmpty || types.contains(piece.type)) &&
                    (side == null || piece.side == side),
              )
              .length >=
          min,
    ContextCondition() => _context(condition, state.context),
    CountCondition(:final area, :final min) =>
      content.questions
              .where((q) => q.area == area && state.answers.containsKey(q.id))
              .length >=
          min,
    DecisionCondition(:final response, :final statuses) => state.decisions.any(
      (decision) =>
          decision.response == response &&
          (statuses.isEmpty || statuses.contains(decision.status)),
    ),
  };
}

bool _unclear(AnalysisContent content, EngineState state, String id) {
  final answer = state.answers[id];
  final question = content.question(id);
  if (answer == null || question == null) return false;
  return answer.values.any(
    (value) => question.answer(value)?.meaning == 'unclear',
  );
}

bool _context(ContextCondition condition, EngineContext context) {
  if (condition.blocks.isNotEmpty &&
      !condition.blocks.contains(context.block)) {
    return false;
  }
  if (condition.periods.isNotEmpty &&
      !condition.periods.contains(context.period)) {
    return false;
  }
  final minute = context.minute;
  if (condition.fromMinute != null &&
      (minute == null || minute < condition.fromMinute!)) {
    return false;
  }
  if (condition.toMinute != null &&
      (minute == null || minute > condition.toMinute!)) {
    return false;
  }
  return condition.scores.isEmpty || condition.scores.contains(context.score);
}

/// A question to ask, with its place and why.
class QuestionSuggestion {
  const QuestionSuggestion(this.question, this.score, this.why, this.rules);
  final ContentQuestion question;
  final int score;

  /// The explanations of the rules that brought it (the ground picture's
  /// questions have their block instead).
  final List<ContentLabel> why;
  final List<String> rules;
}

/// A focus area in force (block 3), with how far it has come.
class FocusArea {
  const FocusArea(this.rule, this.questions, this.answered);
  final ContentRule rule;
  final List<ContentQuestion> questions;
  final int answered;

  ContentFocus get focus => rule.focus!;
}

/// An earlier answer, as it stands now.
enum AnswerStanding {
  /// Valid.
  current,

  /// What it builds on has changed since: verify it again.
  stale,

  /// Its branch no longer applies; kept in the history, not used.
  historical,
}

class BlockProgress {
  const BlockProgress(this.block, this.relevant, this.answered, this.skipped);
  final ContentBlock block;

  /// Questions in play in the block: suggested or brought by a rule.
  final int relevant;
  final int answered, skipped;
}

class EngineResult {
  const EngineResult({
    required this.suggestions,
    required this.demoted,
    required this.focus,
    required this.standing,
    required this.progress,
  });

  /// In the order to ask them, at most the package's count per block.
  final List<QuestionSuggestion> suggestions;

  /// Questions a rule has made less relevant (not suggested; in Övrigt).
  final List<ContentQuestion> demoted;

  /// Focus areas in force, the most important first.
  final List<FocusArea> focus;

  /// Every answered question's standing.
  final Map<String, AnswerStanding> standing;
  final List<BlockProgress> progress;

  QuestionSuggestion? get next => suggestions.firstOrNull;

  /// Answers to verify again, in question order.
  List<String> get toVerify => [
    for (final entry in standing.entries)
      if (entry.value == AnswerStanding.stale) entry.key,
  ];
}

/// The engine.
EngineResult evaluateEngine(AnalysisContent content, EngineState state) {
  final holding = [
    for (final rule in content.rules)
      if (conditionHolds(rule.when, content, state)) rule,
  ];
  final activators = <String, List<ContentRule>>{};
  final demoters = <String, int>{};
  for (final rule in holding) {
    if (rule.type == 'deprioritize') {
      for (final id in rule.questions) {
        demoters[id] = _max(demoters[id], rule.priority);
      }
    } else {
      for (final id in rule.targets) {
        activators.putIfAbsent(id, () => []).add(rule);
      }
    }
  }

  final blockIndex = {
    for (var i = 0; i < content.blocks.length; i++) content.blocks[i].id: i,
  };
  final current = blockIndex[state.context.block] ?? 0;
  final last = state.lastAnswered;

  final candidates = <QuestionSuggestion>[];
  final demoted = <ContentQuestion>[];
  final relevant = <String>{};
  // Where the strongest rule lists a question: the package's own order
  // for questions that score the same.
  final place = <String, int>{};
  for (final question in content.questions) {
    final rules = activators[question.id] ?? const <ContentRule>[];
    if (!question.suggested && rules.isEmpty) {
      if (demoters.containsKey(question.id)) demoted.add(question);
      continue;
    }
    final strength = [
      if (question.suggested) question.priority,
      for (final rule in rules) rule.priority,
    ].reduce((a, b) => a > b ? a : b);
    final strongest = rules.where((rule) => rule.priority == strength);
    place[question.id] = strongest.isEmpty
        ? 0
        : strongest.first.targets.indexOf(question.id);
    final demotion = demoters[question.id];
    if (demotion != null && demotion >= strength) {
      demoted.add(question);
      continue;
    }
    relevant.add(question.id);
    final again = state.reopened.contains(question.id);
    if ((state.answers.containsKey(question.id) && !again) ||
        state.skipped.contains(question.id)) {
      continue;
    }
    final followUp =
        last != null && rules.any((rule) => rule.when.questions.contains(last));
    // A Problem, Möjlighet or set piece brings its questions whatever the
    // block.
    final flagged = rules.any((rule) => rule.when.readsMarks);
    final distance = (blockIndex[question.block] ?? 0) - current;
    final blockCost = flagged || again
        ? 0
        : distance > 0
        ? distance * blockAheadPenalty
        : -distance * blockBehindPenalty;
    final score =
        strength +
        (followUp ? followUpBonus : 0) +
        (flagged ? flagBonus : 0) -
        blockCost;
    final block = content.blocks
        .where((item) => item.id == question.block)
        .firstOrNull;
    candidates.add(
      QuestionSuggestion(
        question,
        score,
        [
          if (again) _askAgain,
          for (final rule in rules) ?rule.explain,
          if (rules.isEmpty && block != null) block.label,
        ],
        [for (final rule in rules) rule.id],
      ),
    );
  }
  final order = {
    for (var i = 0; i < content.questions.length; i++)
      content.questions[i].id: i,
  };
  candidates.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byPlace = place[a.question.id]!.compareTo(place[b.question.id]!);
    if (byPlace != 0) return byPlace;
    final byPriority = b.question.priority.compareTo(a.question.priority);
    if (byPriority != 0) return byPriority;
    return order[a.question.id]!.compareTo(order[b.question.id]!);
  });
  final perBlock = <String, int>{};
  final suggestions = [
    for (final candidate in candidates)
      if ((perBlock[candidate.question.block] =
              (perBlock[candidate.question.block] ?? 0) + 1) <=
          (content.suggestionsPerBlock[candidate.question.block] ??
              defaultSuggestionsPerBlock))
        candidate,
  ];

  final focusRules = holding.where((rule) => rule.type == 'focus').toList()
    ..sort((a, b) => b.priority.compareTo(a.priority));
  final focus = [
    for (final rule in focusRules.take(content.focusAreas))
      FocusArea(rule, [
        for (final id in rule.focus!.questions) ?content.question(id),
      ], rule.focus!.questions.where(state.answers.containsKey).length),
  ];

  return EngineResult(
    suggestions: suggestions,
    demoted: demoted,
    focus: focus,
    standing: _standing(content, state, activators),
    progress: [
      for (final block in content.blocks)
        BlockProgress(
          block,
          content.questions
              .where((q) => q.block == block.id && relevant.contains(q.id))
              .length,
          content.questions
              .where(
                (q) =>
                    q.block == block.id &&
                    relevant.contains(q.id) &&
                    state.answers.containsKey(q.id),
              )
              .length,
          content.questions
              .where(
                (q) =>
                    q.block == block.id &&
                    relevant.contains(q.id) &&
                    !state.answers.containsKey(q.id) &&
                    state.skipped.contains(q.id),
              )
              .length,
        ),
    ],
  );
}

/// Each answer's standing. Historical: not a ground-picture question and
/// no rule brings it now. Stale: a question its rules read was changed
/// after it was answered.
Map<String, AnswerStanding> _standing(
  AnalysisContent content,
  EngineState state,
  Map<String, List<ContentRule>> activators,
) {
  // Every rule that could bring a question, holding or not.
  final upstream = <String, Set<String>>{};
  for (final rule in content.rules) {
    if (rule.type == 'deprioritize') continue;
    for (final id in rule.targets) {
      upstream.putIfAbsent(id, () => {}).addAll(rule.when.questions);
    }
  }
  final result = <String, AnswerStanding>{};
  for (final question in content.questions) {
    final answer = state.answers[question.id];
    if (answer == null) continue;
    if (!question.suggested && (activators[question.id]?.isEmpty ?? true)) {
      result[question.id] = AnswerStanding.historical;
      continue;
    }
    final changedAfter = (upstream[question.id] ?? const <String>{}).any((id) {
      final before = state.answers[id];
      return id != question.id &&
          before != null &&
          before.changed &&
          before.order > answer.order;
    });
    result[question.id] = changedAfter
        ? AnswerStanding.stale
        : AnswerStanding.current;
  }
  return result;
}

int _max(int? a, int b) => a == null || b > a ? b : a;

/// Why a reopened question comes back (step 4a).
const _askAgain = ContentLabel(
  'Fråga igen: de har ändrat sig här',
  'Ask again: they have changed here',
);
