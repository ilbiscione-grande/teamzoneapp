/// Which tactical solutions to suggest (Live Analysis 2.0, step 2a): the
/// package's responses matched against the answers. Pure and
/// deterministic, like the engine; no AI.
///
/// * How much of it the answers hit, in per cent (2026-12-07, the user's
///   wish: suggestions earlier, less specific answers): each `requires`
///   counts twice, each check (`verify`) once; Ibland, Delvis and
///   Varierar count half. Supports only rank (a solution with every
///   requirement hit is not held down by optional supports). Shown from the package's
///   `solution_threshold` (default [defaultSolutionThreshold] %).
/// * A requirement answered otherwise, or `blocks` holding: not suggested.
/// * Not every requirement hit yet: partly matched.
/// * `situational_when` holds, or a check is known not to hold: situational.
/// * A check not answered yet: to look into.
/// * Otherwise: first choice.
/// * At most the package's `max_solutions`, the strongest first: the
///   percentage, then standing, then priority with a bonus per support that holds and, from step 3c,
///   at most a few points from earlier similar situations (experience).
/// * A keep response (`kind: keep`) is only offered once an instruction in
///   force was evaluated as working (§6); a solution already decided on is not offered
///   again while in force.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// From how many per cent a solution is shown, unless the package says.
const defaultSolutionThreshold = 30;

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

  /// Not every requirement is hit yet (below 100 %).
  partial,
}

enum CheckState { holds, partly, unknown, fails }

/// One thing the solution needs, and where it stands.
class SolutionCheck {
  const SolutionCheck(
    this.question,
    this.label,
    this.state, {
    this.wanted = const {},
  });
  final String question;
  final ContentLabel label;
  final CheckState state;

  /// The answers the solution looks for.
  final Set<String> wanted;
}

class SolutionSuggestion {
  const SolutionSuggestion(
    this.response,
    this.standing,
    this.score,
    this.checks,
    this.supportsHeld, {
    this.percent = 100,
  });

  final ContentResponse response;
  final SolutionStanding standing;
  final int score;
  final List<SolutionCheck> checks;
  final int supportsHeld;

  /// How much of the solution the answers hit, 0–100.
  final int percent;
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
    if (response.hidden || inForce.contains(response.id)) continue;
    if (response.kind == 'keep' && !evaluated) continue;
    final blocks = response.blocks;
    if (blocks != null && holds(blocks)) continue;
    final required = [
      for (final condition in response.requires)
        _fit(condition, content, state),
    ];
    if (required.any((fit) => fit.contradicted)) continue;
    final verifyChecks = [
      for (final verify in response.verify)
        SolutionCheck(
          verify.question,
          verify.label ??
              content.question(verify.question)?.label ??
              ContentLabel(verify.question, verify.question),
          _check(verify, content, state),
          wanted: verify.answers,
        ),
    ];
    final weight = required.length * 2 + verifyChecks.length;
    final hit =
        required.fold(0.0, (sum, fit) => sum + fit.value * 2) +
        verifyChecks.fold(0.0, (sum, check) => sum + _checkValue(check.state));
    final percent = weight == 0 ? 100 : (hit * 100 / weight).round();
    if (percent < content.solutionThreshold) continue;
    final situational = response.situationalWhen;
    final standing = required.any((fit) => fit.value < 1)
        ? SolutionStanding.partial
        : (situational != null && holds(situational)) ||
              verifyChecks.any((check) => check.state == CheckState.fails)
        ? SolutionStanding.situational
        : verifyChecks.any((check) => check.state != CheckState.holds)
        ? SolutionStanding.toCheck
        : SolutionStanding.firstChoice;
    final supportsHeld = response.supports.where(holds).length;
    final unknown = verifyChecks
        .where((c) => c.state == CheckState.unknown)
        .length;
    // What it builds on: the requirements' questions, then the checks.
    final seen = <String>{};
    final checks = [
      for (final leaf in response.requires.expand(_answerLeaves))
        if (seen.add(leaf.question))
          SolutionCheck(
            leaf.question,
            content.question(leaf.question)?.label ??
                ContentLabel(leaf.question, leaf.question),
            _leafState(leaf, content, state),
            wanted: leaf.answers,
          ),
      for (final check in verifyChecks)
        if (seen.add(check.question)) check,
    ];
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
        percent: percent,
      ),
    );
  }
  final order = {
    for (var i = 0; i < content.responses.length; i++)
      content.responses[i].id: i,
  };
  found.sort((a, b) {
    final byPercent = b.percent.compareTo(a.percent);
    if (byPercent != 0) return byPercent;
    final byStanding = a.standing.index.compareTo(b.standing.index);
    if (byStanding != 0) return byStanding;
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return order[a.response.id]!.compareTo(order[b.response.id]!);
  });
  return found.take(content.maxSolutions).toList();
}

CheckState _check(
  ContentVerify verify,
  AnalysisContent content,
  EngineState state,
) => _answerState(verify.question, verify.answers, content, state);

double _checkValue(CheckState state) => switch (state) {
  CheckState.holds => 1,
  CheckState.partly => 0.5,
  CheckState.unknown || CheckState.fails => 0,
};

/// Ibland, Delvis and Varierar: half a hit.
bool _partly(AnalysisContent content, String question, String value) =>
    value == 'sometimes' ||
    value == 'partly' ||
    content.question(question)?.answer(value)?.meaning == 'varies';

CheckState _answerState(
  String question,
  Set<String> wanted,
  AnalysisContent content,
  EngineState state,
) {
  final answer = state.answers[question];
  if (answer == null || answer.values.contains('unclear')) {
    return CheckState.unknown;
  }
  if (answer.values.any(wanted.contains)) return CheckState.holds;
  if (answer.values.any((value) => _partly(content, question, value))) {
    return CheckState.partly;
  }
  return CheckState.fails;
}

CheckState _leafState(
  AnswerCondition leaf,
  AnalysisContent content,
  EngineState state,
) => _answerState(leaf.question, leaf.answers, content, state);

/// How far [condition] holds (1, ½ for Ibland/Delvis/Varierar, 0 not yet),
/// and whether an answer says it does not.
({double value, bool contradicted}) _fit(
  Condition condition,
  AnalysisContent content,
  EngineState state,
) {
  switch (condition) {
    case AnswerCondition(:final question, :final answers):
      return switch (_answerState(question, answers, content, state)) {
        CheckState.holds => (value: 1.0, contradicted: false),
        CheckState.partly => (value: 0.5, contradicted: false),
        CheckState.unknown => (value: 0.0, contradicted: false),
        CheckState.fails => (value: 0.0, contradicted: true),
      };
    case AllCondition(:final items) when items.isNotEmpty:
      final fits = [for (final item in items) _fit(item, content, state)];
      return (
        value: fits.fold(0.0, (sum, fit) => sum + fit.value) / fits.length,
        contradicted: fits.any((fit) => fit.contradicted),
      );
    case AnyCondition(:final items) when items.isNotEmpty:
      final fits = [for (final item in items) _fit(item, content, state)];
      return (
        value: fits.map((fit) => fit.value).reduce((a, b) => a > b ? a : b),
        // Nothing hits and an answer says otherwise.
        contradicted:
            fits.every((fit) => fit.value == 0) &&
            fits.any((fit) => fit.contradicted),
      );
    default:
      return (
        value: conditionHolds(condition, content, state) ? 1.0 : 0.0,
        contradicted: false,
      );
  }
}

/// The answers a condition asks for, for the list of what it builds on.
Iterable<AnswerCondition> _answerLeaves(Condition condition) =>
    switch (condition) {
      AnswerCondition() => [condition],
      AllCondition(:final items) ||
      AnyCondition(:final items) => items.expand(_answerLeaves),
      _ => const [],
    };
