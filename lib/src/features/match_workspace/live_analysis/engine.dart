/// The dependency engine (Live Analysis 2.0, step 1b): from a content
/// package and the state of the match, which questions to suggest and in
/// which order, why, which focus areas apply, and which earlier answers
/// need verifying again. Pure and deterministic: no I/O, no AI.
///
/// Knowledge, not the clock (2026-12-14): the package's blocks are three
/// levels – Grundstruktur, Beteenden och mönster, Taktiska samband och
/// möjligheter – that only order questions of equal worth. What a
/// question can add to a tactical branch ([questionNeeds]) moves it up;
/// one that adds nothing clear moves down. The minute is context and
/// history, never a condition to go on.
///
/// Dependencies only move suggestions: every question can still be
/// answered from Övrigt, and nothing is ever removed.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_branches.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// Added when a rule reads the question answered last: the follow-up
/// comes at once.
const followUpBonus = 15;

/// Added when the coach has marked a Problem or Möjlighet, or a set
/// piece, the rule reads. What the coach points at also goes first in
/// the order (2026-12-14): a priority, not a lock – the rest stays.
const flagBonus = 10;

/// How many questions a block suggests when the package does not say.
/// Kept for older packages: since 2026-12-13 no longer a cap.
const defaultSuggestionsPerBlock = 8;

/// Taken from a question asked to confirm a behaviour no solution waits
/// for: it never goes before a question not asked yet.
const confirmPenalty = 25;

/// Taken from a question beyond the ground structure that no branch
/// needs and nobody called for: no clear tactical use now (2026-12-14,
/// a test value). Below the package's threshold it is not suggested, so
/// the app can be quiet.
const noUsePenalty = 15;

/// Whether [question] asks about a behaviour (seen again before it
/// counts) rather than a state (one look is enough). The package can say;
/// otherwise the first block (the ground picture) and set pieces are
/// states, the rest patterns.
bool observesPattern(AnalysisContent content, ContentQuestion question) {
  final said = question.observes;
  if (said != null) return said == 'pattern';
  if (levelOf(content, question) == 0) return false;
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
  // Time blocks are gone (2026-12-14): a rule that asks for one never
  // holds, so an older rule cannot fire at the wrong moment. Import
  // stops such a package; reading an older one turns only the rule off.
  if (condition.blocks.isNotEmpty) return false;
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
    this.need,
  });
  final ContentQuestion question;
  final int score;
  final QuestionAsk ask;

  /// Why it is asked: what it can add first ([need]), then the rules
  /// that brought it.
  final List<ContentLabel> why;
  final List<String> rules;

  /// What it can add to a tactical branch, if anything.
  final QuestionNeed? need;
}

/// The level of [question] (0 Grundstruktur, 1 Beteenden och mönster,
/// 2 Taktiska samband och möjligheter): the package's blocks in order.
int levelOf(AnalysisContent content, ContentQuestion question) {
  final index = content.blocks.indexWhere((b) => b.id == question.block);
  return index < 0 ? 0 : index;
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

class EngineResult {
  const EngineResult({
    required this.suggestions,
    required this.demoted,
    required this.focus,
    required this.standing,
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

  QuestionSuggestion? get next => suggestions.firstOrNull;

  /// Answers to verify again, in question order.
  List<String> get toVerify => [
    for (final entry in standing.entries)
      if (entry.value == AnswerStanding.stale) entry.key,
  ];
}

/// The engine.
///
/// [needs]: what each question can add to a tactical branch now, from
/// [questionNeeds].
EngineResult evaluateEngine(
  AnalysisContent content,
  EngineState state, {
  Map<String, QuestionNeed> needs = const {},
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

  final last = state.lastAnswered;
  final standing = _standing(content, state, activators);
  // The coach's chosen situations (2026-12-14): their questions are
  // marked like a rule reading a mark – first, never a lock.
  final focused = {
    for (final id in state.situations) ...?content.situation(id)?.questions,
  };
  final period = state.context.period ?? 1;

  final candidates = <QuestionSuggestion>[];
  final marked = <String>{};
  final demoted = <ContentQuestion>[];
  final relevant = <String>{};
  // Where the strongest rule lists a question: the package's own order
  // for questions that score the same.
  final place = <String, int>{};
  for (final question in content.questions) {
    final rules = activators[question.id] ?? const <ContentRule>[];
    final inFocus = focused.contains(question.id);
    if (!question.suggested && rules.isEmpty && !inFocus) {
      if (demoters.containsKey(question.id)) demoted.add(question);
      continue;
    }
    final strength = [
      if (question.suggested || inFocus) question.priority,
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
        : needs.containsKey(question.id) &&
              !answerConfirmed(content, answer) &&
              _confirmDue(answer, state)
        ? QuestionAsk.confirm
        : period >= 2 &&
              (answer.period ?? 1) < period &&
              levelOf(content, question) == 0
        ? QuestionAsk.halftime
        : null;
    if (ask == null || state.skipped.contains(question.id)) continue;
    final again = ask == QuestionAsk.reopened;
    final followUp =
        last != null && rules.any((rule) => rule.when.questions.contains(last));
    // A Problem, Möjlighet or set piece brings its questions whatever
    // the level.
    final flagged = inFocus || rules.any((rule) => rule.when.readsMarks);
    // What it can add to a branch: a solution's requirement or check, the
    // coach's situation, an insight under way (2026-12-14). Verifying
    // comes before opening new branches (2026-12-13).
    final need = needs[question.id];
    final confirming = ask == QuestionAsk.confirm && need == null;
    // Called for: by the coach (a mark, ask again), by a branch, or by
    // the match itself (a change upstream, half-time). A behaviour to
    // confirm that no branch waits for is not: it waits its turn.
    final called =
        flagged || need != null || (ask != QuestionAsk.first && !confirming);
    // Beyond the ground structure, with no branch and no call: no clear
    // tactical use now.
    final noUse = !called && levelOf(content, question) > 0;
    final score =
        strength +
        (followUp ? followUpBonus : 0) +
        (flagged ? flagBonus : 0) +
        (need?.bonus ?? 0) -
        (confirming ? confirmPenalty : 0) -
        (noUse ? noUsePenalty : 0);
    // Not worth the coach's attention now: left out until it is.
    if (!called && score < content.minQuestionScore) continue;
    if (flagged) marked.add(question.id);
    candidates.add(
      QuestionSuggestion(
        question,
        score,
        [
          if (again) _askAgain,
          if (ask == QuestionAsk.verify) _verify,
          if (ask == QuestionAsk.confirm) _confirm,
          if (ask == QuestionAsk.halftime) _halftime,
          ?need?.why,
          for (final rule in rules) ?rule.explain,
        ],
        [for (final rule in rules) rule.id],
        ask: ask,
        need: need,
      ),
    );
  }
  final order = {
    for (var i = 0; i < content.questions.length; i++)
      content.questions[i].id: i,
  };
  candidates.sort((a, b) {
    final byMark = (marked.contains(b.question.id) ? 1 : 0).compareTo(
      marked.contains(a.question.id) ? 1 : 0,
    );
    if (byMark != 0) return byMark;
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    // Equal worth: the ground structure first.
    final byLevel = levelOf(
      content,
      a.question,
    ).compareTo(levelOf(content, b.question));
    if (byLevel != 0) return byLevel;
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
  );
}

/// Each answer's standing. Historical: not a ground-picture question and
/// no rule brings it now. Stale: a question its rules read was changed
/// after it was answered, and no rule that reads the changed question
/// brings it any more (2026-12-14: only what the change affects is
/// looked at again – a press that drops from high to mid does not undo
/// what we know about their build-up).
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
  // Whether a rule reading [changed] still brings [question].
  bool stillBrought(String question, String changed) =>
      (activators[question] ?? const <ContentRule>[]).any(
        (rule) => rule.when.questions.contains(changed),
      );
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
          before.changedOrder > answer.order &&
          !stillBrought(question.id, id);
    });
    result[question.id] = changedAfter
        ? AnswerStanding.stale
        : AnswerStanding.current;
  }
  return result;
}

int _max(int? a, int b) => a == null || b > a ? b : a;

/// Whether to look for the behaviour again: only once something else
/// has been registered since (2026-12-14: another moment in the match,
/// not a number of minutes), so a second tap is never a confirmation.
bool _confirmDue(EngineAnswer answer, EngineState state) =>
    state.answers.values.any(
      (other) =>
          other.question != answer.question && other.order > answer.order,
    );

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
