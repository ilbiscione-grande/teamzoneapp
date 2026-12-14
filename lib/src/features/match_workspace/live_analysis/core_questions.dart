/// Which deepening questions the tactical core 1.0 suggests per track
/// (spec §10, §16, §27, approval 2026-12-14 points 2–3). Pure and
/// deterministic; simple weights the coach never sees.
///
/// A question is a candidate when a ground observation brings it forward
/// (the §10 tables, as `activate` rules) or when it can tell something
/// about a solution that is relevant now. Its worth:
///
/// * **Match picture** – [ruleWeight] per ground observation that brings
///   it forward (the rule's priority).
/// * **Useful solution** – a primary link to a relevant solution adds
///   [solutionWeight], more when that solution is among the cards now.
/// * **Obstacle or risk** – a question that can confirm a prerequisite,
///   show an obstacle or a risk of a solution among the cards adds
///   [checkWeight].
/// * **Information value** – a question whose solution a Ja has already
///   supported adds little ([redundantPenalty]); one whose solution a Nej
///   lowered adds less. A variant of it still counts: a Ja can open a more
///   specific possibility.
/// * **Spread** – each question already chosen for the same solution
///   and variant lowers the next ([samePenalty]): a soft rule, never a
///   hard cap. A `deprioritize` rule (§10: not relevant for the build-up
///   type) takes its priority off.
///
/// At most [maxCoreQuestions] unanswered questions per track; answered ones
/// never take a place. [pinned] keeps the question the coach is looking
/// at, so an answer elsewhere never moves it away.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

const maxCoreQuestions = 4;
const ruleWeight = 10;
const solutionWeight = 4, solutionOnCardWeight = 2, secondaryWeight = 1;
const checkWeight = 6;
const redundantPenalty = 12, loweredPenalty = 3;
const samePenalty = 8;

/// One suggested question and why.
class CoreQuestion {
  const CoreQuestion(this.question, this.score, this.solution, this.rules);
  final ContentQuestion question;
  final int score;

  /// The solution it is mainly about (its first primary link), if any.
  final String? solution;

  /// The ground rules that brought it forward.
  final List<String> rules;

  @override
  String toString() => '${question.id} $score';
}

List<CoreQuestion> coreQuestions(
  AnalysisContent content,
  EngineState state, {
  required String track,
  String? pinned,
  Set<String> recheck = const {},
  Map<String, int> experience = const {},
}) {
  final solutions = coreSolutions(
    content,
    state,
    track: track,
    experience: experience,
    recheck: recheck,
  );
  final relevant = {for (final s in solutions.all) s.solution.id};
  final onCards = {for (final s in solutions.top) s.solution.id};
  // Cards worth checking: supported at least, by solution and by key.
  final worthChecking = {
    for (final s in solutions.top)
      if (s.level != CoreLevel.suggestion) ...[s.solution.id, s.key],
  };
  final confirmed = {
    for (final s in solutions.all)
      if (s.primaryConfirmed) s.key,
  };
  final lowered = _lowered(content, state);

  final rulesFor = <String, List<ContentRule>>{};
  for (final rule in content.rules) {
    if (!conditionHolds(rule.when, content, state)) continue;
    for (final id in rule.questions) {
      (rulesFor[id] ??= []).add(rule);
    }
  }

  final candidates = <_Candidate>[];
  for (final question in content.questions) {
    if (question.track != track || isGround(question)) continue;
    // Answered, Oklart too, and answers to check again stay among the
    // answered ones: never a place among the suggestions.
    if (state.answers.containsKey(question.id)) continue;
    final rules = rulesFor[question.id] ?? const [];
    var worth = rules.fold(
      0,
      (sum, rule) => rule.type == 'deprioritize'
          ? sum - rule.priority
          : sum + rule.priority,
    );
    final brought = rules.any((rule) => rule.type != 'deprioritize');
    var useful = 0;
    String? main;
    String? mainVariant;
    for (final link in question.links) {
      final isRelevant = relevant.contains(link.solution);
      switch (link.type) {
        case 'supports' || 'variant':
          if (link.primary) {
            main ??= link.solution;
            mainVariant ??= link.variant;
          }
          if (!isRelevant) continue;
          if (!link.primary) {
            useful += secondaryWeight;
            continue;
          }
          useful += solutionWeight;
          if (onCards.contains(link.solution)) useful += solutionOnCardWeight;
          final key = link.variant == null
              ? link.solution
              : '${link.solution}/${link.variant}';
          if (link.type == 'supports' && confirmed.contains(key)) {
            useful -= redundantPenalty;
          }
          if (lowered.contains(link.solution)) useful -= loweredPenalty;
        case 'prerequisite' || 'limits' || 'risk':
          final key = link.variant == null
              ? link.solution
              : '${link.solution}/${link.variant}';
          if (worthChecking.contains(key)) {
            useful += checkWeight;
          } else if (isRelevant) {
            useful += secondaryWeight;
          }
      }
    }
    if (!brought && useful < solutionWeight) continue;
    worth += useful + question.priority ~/ 25;
    candidates.add(
      _Candidate(question, worth, main, mainVariant, [
        for (final rule in rules) rule.id,
      ]),
    );
  }

  final chosen = <_Candidate>[];
  final pin = candidates.where((c) => c.question.id == pinned).firstOrNull;
  if (pin != null) chosen.add(pin);
  while (chosen.length < maxCoreQuestions) {
    _Candidate? best;
    var bestScore = 0;
    for (final candidate in candidates) {
      if (chosen.contains(candidate)) continue;
      final score = candidate.worth - _spreadPenalty(candidate, chosen);
      if (best == null ||
          score > bestScore ||
          (score == bestScore &&
              candidate.question.id.compareTo(best.question.id) < 0)) {
        best = candidate;
        bestScore = score;
      }
    }
    if (best == null || bestScore <= 0) break;
    chosen.add(best..chosenScore = bestScore);
  }
  return [
    for (final c in chosen)
      CoreQuestion(c.question, c.chosenScore ?? c.worth, c.solution, c.rules),
  ];
}

int _spreadPenalty(_Candidate candidate, List<_Candidate> chosen) {
  if (candidate.solution == null) return 0;
  var penalty = 0;
  for (final other in chosen) {
    if (other.solution != candidate.solution) continue;
    // A variant of it is another possibility (approval 2026-12-14: avoid
    // questions that in practice look into the same thing).
    if (other.variant == candidate.variant) penalty += samePenalty;
  }
  return penalty;
}

/// Solutions a primary Nej has lowered.
Set<String> _lowered(AnalysisContent content, EngineState state) => {
  for (final question in content.questions)
    if (state.answers[question.id]?.values.contains('no') ?? false)
      for (final link in question.links)
        if (link.primary && link.type == 'supports') link.solution,
};

class _Candidate {
  _Candidate(
    this.question,
    this.worth,
    this.solution,
    this.variant,
    this.rules,
  );
  final ContentQuestion question;
  final int worth;
  final String? solution, variant;
  final List<String> rules;
  int? chosenScore;
}

/// After Nej: what to look into instead (§17), as hypotheses, newest
/// first. No follow-up question is created.
List<(String, ContentLabel)> coreHypotheses(
  AnalysisContent content,
  EngineState state, {
  required String track,
}) {
  final found = <(int, String, ContentLabel)>[];
  for (final question in content.questions) {
    final answer = state.answers[question.id];
    if (question.track != track || question.ifNo == null) continue;
    if (answer == null || !answer.values.contains('no')) continue;
    found.add((answer.order, question.id, question.ifNo!));
  }
  found.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final (_, id, label) in found) (id, label)];
}

/// When a ground answer changes (§27): the deepening answers that were
/// brought forward by the old value and by nothing that holds now – to
/// be checked again, never deleted. [after] is the state with the new
/// value.
Set<String> coreRecheck(
  AnalysisContent content,
  EngineState after, {
  required String question,
  required Set<String> before,
}) {
  final now = <String>{};
  final then = <String>{};
  for (final rule in content.rules) {
    if (conditionHolds(rule.when, content, after)) now.addAll(rule.questions);
    final when = rule.when;
    if (when is AnswerCondition &&
        when.question == question &&
        before.any(when.answers.contains)) {
      then.addAll(rule.questions);
    }
  }
  return {
    for (final id in then.difference(now))
      if (after.answers.containsKey(id)) id,
  };
}

/// Whether an instruction in force may have lost its relevance (§27): its
/// solution is no longer relevant in the current picture.
bool coreLostRelevance(
  AnalysisContent content,
  EngineState state,
  String solution, {
  Set<String> recheck = const {},
}) => !coreSolutions(
  content,
  state,
  recheck: recheck,
).all.any((s) => s.solution.id == solution);
