/// Which deepening questions the tactical core suggests per track
/// (docs/implementation/live-analysis-tactical-core-t21.md §5, T2.1 spec
/// §9, §13). Pure and deterministic; simple weights the coach never sees.
///
/// A question is a candidate when a ground observation (or an answer)
/// brings it forward – the rules – or when its answer can change a
/// decision about a solution that is relevant now. Its worth:
///
/// * **Match picture** – the priority of each rule that brings it forward
///   (10, the varied build-up 15, the varied area and long build-up 20); a
///   `deprioritize` rule takes its priority off.
/// * **Useful solution** – a primary link to a relevant solution adds
///   [solutionWeight], [solutionOnCardWeight] more when it is on a card; a
///   secondary link [secondaryWeight].
/// * **Complement** – the solution already has a current Ja from a question
///   with another function (it identified the behaviour; this one asks
///   whether it can be used): [complementWeight].
/// * **Check** – it can confirm a prerequisite, show a risk or an obstacle
///   of a card that is at least Stöds: [checkWeight] per solution.
/// * **No decision left** – a question that can only support a solution
///   already recommended: −[noDecisionPenalty]. Another variant still
///   counts.
/// * **Overlap** – a question with the same topic already has a current Ja
///   or Nej: −[overlapPenalty]. Only true overlap; questions about the same
///   solution with other functions are not lowered (§9.3).
/// * **Lowered** – a primary Nej has lowered the solution:
///   −[loweredPenalty].
/// * **Spread** – each question already chosen for the same solution,
///   variant and function lowers the next ([samePenalty]): a soft rule,
///   never a cap.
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
const solutionWeight = 4, solutionOnCardWeight = 2, secondaryWeight = 1;
const complementWeight = 3, checkWeight = 6;
const noDecisionPenalty = 6, overlapPenalty = 12, loweredPenalty = 3;
const samePenalty = 8;

/// One suggested question and why (T2.1 §25).
class CoreQuestion {
  const CoreQuestion(
    this.question,
    this.score,
    this.solution,
    this.rules, {
    this.reasons = const [],
    this.affects = const {},
  });
  final ContentQuestion question;
  final int score;

  /// The solution it is mainly about (its first primary link), if any.
  final String? solution;

  /// The rules that brought it forward.
  final List<String> rules;

  /// Why it is worth asking now: picture, useful, complement, check,
  /// no_decision, overlap, lowered, deprioritized.
  final List<String> reasons;

  /// The solutions (and variants) its answer can affect, with the
  /// question's function for each.
  final Map<String, String> affects;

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
  final byKey = {
    for (final s in solutions.all) ...{s.key: s, s.solution.id: s},
  };
  // Cards worth checking: Stöds at least, by solution and by key.
  final worthChecking = {
    for (final s in solutions.top)
      if (s.level != CoreLevel.suggestion) ...[s.solution.id, s.key],
  };
  final lowered = _lowered(content, state, recheck);
  final settled = _settledTopics(content, state, recheck);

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
    final reasons = <String>{};
    var worth = 0;
    for (final rule in rules) {
      if (rule.type == 'deprioritize') {
        worth -= rule.priority;
        reasons.add('deprioritized');
      } else {
        worth += rule.priority;
        reasons.add('picture');
      }
    }
    final brought = reasons.contains('picture');
    var useful = 0;
    String? main;
    String? mainVariant;
    String? mainFunction;
    final checked = <String>{};
    final affects = <String, String>{};
    for (final link in question.links) {
      final key = link.variant == null
          ? link.solution
          : '${link.solution}/${link.variant}';
      if (link.type != 'context') affects[key] = link.function;
      final isRelevant = relevant.contains(link.solution);
      switch (link.type) {
        case 'supports' || 'variant':
          if (link.primary && main == null) {
            main = link.solution;
            mainVariant = link.variant;
            mainFunction = link.function;
          }
          if (!isRelevant) continue;
          if (!link.primary) {
            useful += secondaryWeight;
            continue;
          }
          useful += solutionWeight;
          reasons.add('useful');
          if (onCards.contains(link.solution)) useful += solutionOnCardWeight;
          final target = link.type == 'variant'
              ? byKey[key]
              : byKey[link.solution];
          if (target != null) {
            final yes = target.yesFunctions;
            if (yes.isNotEmpty && !yes.contains(link.function)) {
              useful += complementWeight;
              reasons.add('complement');
            }
            if (target.level == CoreLevel.recommended &&
                (link.type == 'supports' || target.key == key)) {
              useful -= noDecisionPenalty;
              reasons.add('no_decision');
            }
          }
          if (lowered.contains(link.solution)) {
            useful -= loweredPenalty;
            reasons.add('lowered');
          }
        case 'prerequisite' || 'limits' || 'risk':
          if (worthChecking.contains(key) ||
              worthChecking.contains(link.solution)) {
            if (checked.add(link.solution)) {
              useful += checkWeight;
              reasons.add('check');
            }
          } else if (isRelevant) {
            useful += secondaryWeight;
          }
      }
    }
    if (!brought && useful < solutionWeight) continue;
    if (question.topic != null && settled.contains(question.topic)) {
      useful -= overlapPenalty;
      reasons.add('overlap');
    }
    worth += useful + question.priority ~/ 25;
    candidates.add(
      _Candidate(
        question,
        worth,
        main,
        mainVariant,
        mainFunction,
        [for (final rule in rules) rule.id],
        reasons.toList(),
        affects,
      ),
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
      CoreQuestion(
        c.question,
        c.chosenScore ?? c.worth,
        c.solution,
        c.rules,
        reasons: c.reasons,
        affects: c.affects,
      ),
  ];
}

int _spreadPenalty(_Candidate candidate, List<_Candidate> chosen) {
  if (candidate.solution == null) return 0;
  var penalty = 0;
  for (final other in chosen) {
    if (other.solution != candidate.solution) continue;
    // A variant of it is another possibility, and a question with another
    // function looks into another part of it (T2.1 §9.3).
    if (other.variant == candidate.variant &&
        other.function == candidate.function) {
      penalty += samePenalty;
    }
  }
  return penalty;
}

/// Solutions a current primary Nej has lowered.
Set<String> _lowered(
  AnalysisContent content,
  EngineState state,
  Set<String> recheck,
) => {
  for (final question in content.questions)
    if (!recheck.contains(question.id) &&
        (state.answers[question.id]?.values.contains('no') ?? false))
      for (final link in question.links)
        if (link.primary && link.type == 'supports' && link.weight == null)
          link.solution,
};

/// Topics a current Ja or Nej has settled (Oklart and Ibland have not).
Set<String> _settledTopics(
  AnalysisContent content,
  EngineState state,
  Set<String> recheck,
) => {
  for (final question in content.questions)
    if (question.topic != null && !recheck.contains(question.id))
      if (state.answers[question.id]?.values.any(
            (v) => v == 'yes' || v == 'no',
          ) ??
          false)
        question.topic!,
};

class _Candidate {
  _Candidate(
    this.question,
    this.worth,
    this.solution,
    this.variant,
    this.function,
    this.rules,
    this.reasons,
    this.affects,
  );
  final ContentQuestion question;
  final int worth;
  final String? solution, variant, function;
  final List<String> rules;
  final List<String> reasons;
  final Map<String, String> affects;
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
