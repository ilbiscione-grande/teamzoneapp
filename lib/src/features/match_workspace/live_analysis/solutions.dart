/// Which tactical solutions to suggest (Live Analysis 2.0, step 2a): the
/// package's responses matched against the answers. Pure and
/// deterministic, like the engine; no AI.
///
/// * Every `requires` holds, else it is not suggested; `blocks` holds: not
///   suggested either.
/// * `situational_when` holds, or a check is known not to hold: situational.
/// * A check not answered yet: to look into.
/// * Otherwise: first choice.
/// * At most the package's `max_solutions`, the strongest first: standing,
///   then priority with a bonus per support that holds and, from step 3c,
///   at most a few points from earlier similar situations (experience).
/// * A keep response (`kind: keep`) is only offered once an instruction in
///   force was evaluated as working (§6); a solution already decided on is not offered
///   again while in force.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// Added per support that holds.
const supportBonus = 10;

/// Taken per check not yet answered.
const uncheckedPenalty = 5;

/// A decision in one of these is in force: its solution is not offered.
const decisionsInForce = {
  'chosen',
  'communicated',
  'active',
  'evaluated',
  'adjusted',
};

enum SolutionStanding {
  /// Everything it needs holds.
  firstChoice,

  /// Holds, but something is still to be checked.
  toCheck,

  /// Holds only at times, or a condition is known not to hold.
  situational,
}

enum CheckState { holds, unknown, fails }

/// One thing the solution needs, and where it stands.
class SolutionCheck {
  const SolutionCheck(this.question, this.label, this.state);
  final String question;
  final ContentLabel label;
  final CheckState state;
}

class SolutionSuggestion {
  const SolutionSuggestion(
    this.response,
    this.standing,
    this.score,
    this.checks,
    this.supportsHeld,
  );

  final ContentResponse response;
  final SolutionStanding standing;
  final int score;
  final List<SolutionCheck> checks;
  final int supportsHeld;
}

/// The solutions to suggest now, the strongest first.
List<SolutionSuggestion> suggestSolutions(
  AnalysisContent content,
  EngineState state, {
  Map<String, int> experience = const {},
}) {
  bool holds(Condition condition) => conditionHolds(condition, content, state);
  final evaluated = state.decisions.any(
    (d) => decisionsInForce.contains(d.status) && d.evaluation == 'working',
  );
  final inForce = {
    for (final decision in state.decisions)
      if (decisionsInForce.contains(decision.status)) decision.response,
  };
  final found = <SolutionSuggestion>[];
  for (final response in content.responses) {
    if (inForce.contains(response.id)) continue;
    if (response.kind == 'keep' && !evaluated) continue;
    if (!response.requires.every(holds)) continue;
    final blocks = response.blocks;
    if (blocks != null && holds(blocks)) continue;
    final checks = [
      for (final verify in response.verify)
        SolutionCheck(
          verify.question,
          verify.label ??
              content.question(verify.question)?.label ??
              ContentLabel(verify.question, verify.question),
          _check(verify, state),
        ),
    ];
    final situational = response.situationalWhen;
    final standing =
        (situational != null && holds(situational)) ||
            checks.any((check) => check.state == CheckState.fails)
        ? SolutionStanding.situational
        : checks.any((check) => check.state == CheckState.unknown)
        ? SolutionStanding.toCheck
        : SolutionStanding.firstChoice;
    final supportsHeld = response.supports.where(holds).length;
    final unknown = checks.where((c) => c.state == CheckState.unknown).length;
    found.add(
      SolutionSuggestion(
        response,
        standing,
        response.priority +
            supportsHeld * supportBonus -
            unknown * uncheckedPenalty +
            (experience[response.id] ?? 0),
        checks,
        supportsHeld,
      ),
    );
  }
  final order = {
    for (var i = 0; i < content.responses.length; i++)
      content.responses[i].id: i,
  };
  found.sort((a, b) {
    final byStanding = a.standing.index.compareTo(b.standing.index);
    if (byStanding != 0) return byStanding;
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return order[a.response.id]!.compareTo(order[b.response.id]!);
  });
  return found.take(content.maxSolutions).toList();
}

CheckState _check(ContentVerify verify, EngineState state) {
  final answer = state.answers[verify.question];
  if (answer == null) return CheckState.unknown;
  if (answer.values.contains('unclear')) return CheckState.unknown;
  return answer.values.any(verify.answers.contains)
      ? CheckState.holds
      : CheckState.fails;
}
