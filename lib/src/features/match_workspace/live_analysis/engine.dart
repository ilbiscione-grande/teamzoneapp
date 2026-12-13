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
/// Kept for older packages: since 2026-12-13 no longer a cap.
const defaultSuggestionsPerBlock = 8;

/// Added to a question a solution waits for (to confirm or check): the
/// question comes before a solution that is not yet sure (2026-12-13,
/// Matchläge: verification asks, it does not compete).
const wantedBonus = 20;

/// A behaviour is asked about again no sooner than this many match
/// minutes after it was seen: seen again means another moment.
const confirmAfterMinutes = 5;

/// Taken from a question asked to confirm a behaviour no solution waits
/// for: it never goes before a question not asked yet.
const confirmPenalty = 25;

/// Taken from a question nobody called for once the guided blocks are
/// over: evaluation, changes and opportunities come first, but the
/// ground picture and behaviours can still come.
const latePenalty = 15;

/// Whether [question] asks about a behaviour (seen again before it
/// counts) rather than a state (one look is enough). The package can say;
/// otherwise the first block (the ground picture) and set pieces are
/// states, the rest patterns.
bool observesPattern(AnalysisContent content, ContentQuestion question) {
  final said = question.observes;
  if (said != null) return said == 'pattern';
  if (question.block == content.blocks.firstOrNull?.id) return false;
  final area = content.areas.where((a) => a.id == question.area).firstOrNull;
  return area?.situation != 'set_piece';
}

/// Whether [answer] counts as confirmed: a state at once, a pattern when
/// the same answer has been given twice (by any leader), Oklart never.
bool answerConfirmed(AnalysisContent content, EngineAnswer answer) {
  final question = content.question(answer.question);
  if (question == null || !observesPattern(content, question)) return true;
  return answer.seen >= 2;
}

/// Why a question is asked again.
enum QuestionAsk {
  /// Not answered yet.
  first,

  /// A behaviour seen once that a solution builds on: seen again?
  confirm,

  /// After half-time: the ground picture, the same as before?
  halftime,

  /// What it builds on has changed since it was answered.
  verify,

  /// The coach said the opponent changed here.
  reopened,
}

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
  const QuestionSuggestion(
    this.question,
    this.score,
    this.why,
    this.rules, {
    this.ask = QuestionAsk.first,
  });
  final ContentQuestion question;
  final int score;
  final QuestionAsk ask;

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

  /// In the order to ask them: every question worth asking now (at or
  /// over the package's `min_question_score`, or called for).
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
///
/// [wanted]: questions a solution waits for (to check or confirm), with
/// the reason to show (from [questionsWanted] in solutions.dart).
EngineResult evaluateEngine(
  AnalysisContent content,
  EngineState state, {
  Map<String, ContentLabel> wanted = const {},
}) {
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
  final standing = _standing(content, state, activators);
  final minute = state.context.minute;
  final period = state.context.period ?? 1;
  final lastBlock = content.blocks.lastOrNull;
  // The guided blocks are over (first half past the last block, or the
  // second half): what nobody called for weighs less.
  final late =
      period >= 2 ||
      (minute != null && lastBlock != null && minute > lastBlock.toMinute);
  final firstBlock = content.blocks.firstOrNull?.id;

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
    final answer = state.answers[question.id];
    final ask = answer == null
        ? QuestionAsk.first
        : state.reopened.contains(question.id)
        ? QuestionAsk.reopened
        : standing[question.id] == AnswerStanding.stale
        ? QuestionAsk.verify
        : wanted.containsKey(question.id) &&
              !answerConfirmed(content, answer) &&
              _confirmDue(answer, minute)
        ? QuestionAsk.confirm
        : period >= 2 &&
              (answer.period ?? 1) < period &&
              question.block == firstBlock
        ? QuestionAsk.halftime
        : null;
    if (ask == null || state.skipped.contains(question.id)) continue;
    final again = ask == QuestionAsk.reopened;
    final followUp =
        last != null && rules.any((rule) => rule.when.questions.contains(last));
    // A Problem, Möjlighet or set piece brings its questions whatever the
    // block.
    final flagged = rules.any((rule) => rule.when.readsMarks);
    // A solution waits for it: to check it, or – once it is due, at
    // least [confirmAfterMinutes] later – to see a behaviour again.
    // Verifying comes before opening new branches (2026-12-13).
    final isWanted = wanted.containsKey(question.id);
    final confirming = ask == QuestionAsk.confirm && !isWanted;
    // Called for: by the coach (a mark, ask again), by a solution, or by
    // the match itself (a change upstream, half-time). A behaviour to
    // confirm that no solution waits for is not: it waits its turn.
    final called =
        flagged || isWanted || (ask != QuestionAsk.first && !confirming);
    final distance = (blockIndex[question.block] ?? 0) - current;
    final blockCost = called
        ? 0
        : distance > 0
        ? distance * blockAheadPenalty
        : -distance * blockBehindPenalty;
    final score =
        strength +
        (followUp ? followUpBonus : 0) +
        (flagged ? flagBonus : 0) +
        (isWanted ? wantedBonus : 0) -
        (confirming ? confirmPenalty : 0) -
        blockCost -
        (late && !called ? latePenalty : 0);
    // Not worth the coach's attention now: left out until it is.
    if (!called && score < content.minQuestionScore) continue;
    final block = content.blocks
        .where((item) => item.id == question.block)
        .firstOrNull;
    candidates.add(
      QuestionSuggestion(
        question,
        score,
        [
          if (again) _askAgain,
          if (ask == QuestionAsk.verify) _verify,
          if (ask == QuestionAsk.confirm) _confirm,
          if (ask == QuestionAsk.halftime) _halftime,
          ?wanted[question.id],
          for (final rule in rules) ?rule.explain,
          if (rules.isEmpty && block != null) block.label,
        ],
        [for (final rule in rules) rule.id],
        ask: ask,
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
  // No quota per block (2026-12-13, Matchläge §7): how many show at
  // once is the view's business; what is worth asking is the threshold's.
  final suggestions = candidates;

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
    standing: standing,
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
          before.changedOrder > answer.order;
    });
    result[question.id] = changedAfter
        ? AnswerStanding.stale
        : AnswerStanding.current;
  }
  return result;
}

int _max(int? a, int b) => a == null || b > a ? b : a;

/// Long enough since [answer] to look for the behaviour again; with no
/// clock, at once.
bool _confirmDue(EngineAnswer answer, int? minute) {
  final at = answer.minute;
  return at == null || minute == null || minute - at >= confirmAfterMinutes;
}

const _verify = ContentLabel(
  'Kontrollera: det den bygger på har ändrats',
  'Check: what it builds on has changed',
);
const _confirm = ContentLabel('Ser du det igen?', 'Seen it again?');
const _halftime = ContentLabel(
  'Efter halvtid: samma som förut?',
  'After half-time: the same as before?',
);

/// Why a reopened question comes back (step 4a).
const _askAgain = ContentLabel(
  'Fråga igen: de har ändrat sig här',
  'Ask again: they have changed here',
);
