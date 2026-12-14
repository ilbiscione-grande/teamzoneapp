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
/// * Since 2026-12-13 (Matchläge) the coach sees a category, never the
///   percentage: Rekommenderad only when every requirement and check is
///   confirmed – a behaviour seen once is not; Situationsberoende when it
///   holds at times; Undersök vidare when something is still unknown,
///   and then [questionsWanted] asks for it. A Problem or Möjlighet in
///   the solution's area ranks it higher within its category; so does
///   experience. Neither changes the category.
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

/// What the coach sees instead of a percentage (2026-12-13), best first.
enum SolutionCategory {
  /// Every requirement and check holds and is confirmed.
  recommended,

  /// Holds, but only at times or with a check that does not hold.
  situational,

  /// Something it needs is not known or not confirmed yet: ask first.
  investigate,
}

/// Added when the coach marked a Problem or Möjlighet in the solution's
/// own area; [flagSituationBonus] in the same phase of play.
const flagAreaBonus = 15;
const flagSituationBonus = 5;

/// How many of the solutions to look into ask for their questions.
const wantedSolutions = 3;

/// [once]: a behaviour seen once – holds, but not confirmed yet.
enum CheckState { holds, once, partly, unknown, fails }

/// One thing the solution needs, and where it stands.
class SolutionCheck {
  const SolutionCheck(
    this.question,
    this.label,
    this.state, {
    this.wanted = const {},
    this.required = false,
  });
  final String question;
  final ContentLabel label;
  final CheckState state;

  /// One of the solution's `requires` (critical), not a check.
  final bool required;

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
    this.category = SolutionCategory.recommended,
    this.insights = const [],
  });

  final ContentResponse response;
  final SolutionStanding standing;
  final int score;
  final List<SolutionCheck> checks;
  final int supportsHeld;

  /// How much of the solution the answers hit, 0–100. Internal: orders
  /// the list, never shown (2026-12-13).
  final int percent;
  final SolutionCategory category;

  /// The tactical insights behind it that hold now.
  final List<ContentInsight> insights;

  /// The one line why: the first insight that holds, else the
  /// solution's own.
  ContentLabel? get reason =>
      insights.firstOrNull?.short ??
      insights.firstOrNull?.label ??
      response.why;
}

/// The solutions to suggest now, the strongest first: at most the
/// package's `max_solutions` of [allSolutionsFor].
List<SolutionSuggestion> suggestSolutions(
  AnalysisContent content,
  EngineState state, {
  Map<String, int> experience = const {},
}) => allSolutionsFor(
  content,
  state,
  experience: experience,
).take(content.maxSolutions).toList();

/// Every solution over the package's threshold, the strongest first.
List<SolutionSuggestion> allSolutionsFor(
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
    final open =
        required.any((fit) => fit.open) ||
        verifyChecks.any(
          (c) => c.state == CheckState.unknown || c.state == CheckState.once,
        );
    final category = open
        ? SolutionCategory.investigate
        : required.any((fit) => fit.value < 1) ||
              (response.situationalWhen != null &&
                  holds(response.situationalWhen!)) ||
              verifyChecks.any(
                (c) =>
                    c.state == CheckState.fails || c.state == CheckState.partly,
              )
        ? SolutionCategory.situational
        : SolutionCategory.recommended;
    final area = content.areas.where((a) => a.id == response.area).firstOrNull;
    final flagged = state.flags.any((flag) => flag.area == response.area)
        ? flagAreaBonus
        : state.flags.any((flag) {
            final situation = content.areas
                .where((a) => a.id == flag.area)
                .firstOrNull
                ?.situation;
            return situation != null && situation == area?.situation;
          })
        ? flagSituationBonus
        : 0;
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
      for (final leaf in response.requires.expand(answerLeaves))
        if (seen.add(leaf.question))
          SolutionCheck(
            leaf.question,
            content.question(leaf.question)?.label ??
                ContentLabel(leaf.question, leaf.question),
            _leafState(leaf, content, state),
            wanted: leaf.answers,
            required: true,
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
            (experience[response.id] ?? 0) +
            flagged,
        checks,
        supportsHeld,
        percent: percent,
        category: category,
        insights: [
          for (final id in response.insights)
            if (content.insight(id) case final insight?
                when holds(insight.when))
              insight,
        ],
      ),
    );
  }
  final order = {
    for (var i = 0; i < content.responses.length; i++)
      content.responses[i].id: i,
  };
  // The coach's chosen situations (2026-12-14): their solutions first in
  // their category. The category stays: a solution still to look into
  // is never put before a recommended one.
  final focused = {
    for (final id in state.situations) ...?content.situation(id)?.responses,
  };
  // The category first: experience and marks only order within it.
  found.sort((a, b) {
    final byCategory = a.category.index.compareTo(b.category.index);
    if (byCategory != 0) return byCategory;
    final byFocus = (focused.contains(b.response.id) ? 1 : 0).compareTo(
      focused.contains(a.response.id) ? 1 : 0,
    );
    if (byFocus != 0) return byFocus;
    final byPercent = b.percent.compareTo(a.percent);
    if (byPercent != 0) return byPercent;
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byStanding = a.standing.index.compareTo(b.standing.index);
    if (byStanding != 0) return byStanding;
    return order[a.response.id]!.compareTo(order[b.response.id]!);
  });
  return found;
}

/// The questions the strongest solutions to look into wait for – not
/// answered, Oklart, or a behaviour seen once – with why (2026-12-13: a
/// solution that is not sure asks a question rather than competing with
/// the recommended ones).
Map<String, ContentLabel> questionsWanted(
  AnalysisContent content,
  List<SolutionSuggestion> solutions,
) {
  final wanted = <String, ContentLabel>{};
  for (final solution
      in solutions
          .where((s) => s.category == SolutionCategory.investigate)
          .take(wantedSolutions)) {
    final command = solution.response.command;
    for (final check in solution.checks) {
      if (check.state != CheckState.unknown && check.state != CheckState.once) {
        continue;
      }
      wanted.putIfAbsent(
        check.question,
        () => ContentLabel(
          'Behövs för ${command.sv}',
          'Needed for ${command.en}',
        ),
      );
    }
  }
  return wanted;
}

CheckState _check(
  ContentVerify verify,
  AnalysisContent content,
  EngineState state,
) => _answerState(verify.question, verify.answers, content, state);

double _checkValue(CheckState state) => switch (state) {
  CheckState.holds || CheckState.once => 1,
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
  if (answer.values.any(wanted.contains)) {
    return answerConfirmed(content, answer)
        ? CheckState.holds
        : CheckState.once;
  }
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
/// whether an answer says it does not, and whether it is still open (not
/// answered, Oklart, or a behaviour seen once).
({double value, bool contradicted, bool open}) _fit(
  Condition condition,
  AnalysisContent content,
  EngineState state,
) {
  switch (condition) {
    case AnswerCondition(:final question, :final answers):
      return switch (_answerState(question, answers, content, state)) {
        CheckState.holds => (value: 1.0, contradicted: false, open: false),
        CheckState.once => (value: 1.0, contradicted: false, open: true),
        CheckState.partly => (value: 0.5, contradicted: false, open: false),
        CheckState.unknown => (value: 0.0, contradicted: false, open: true),
        CheckState.fails => (value: 0.0, contradicted: true, open: false),
      };
    case AllCondition(:final items) when items.isNotEmpty:
      final fits = [for (final item in items) _fit(item, content, state)];
      return (
        value: fits.fold(0.0, (sum, fit) => sum + fit.value) / fits.length,
        contradicted: fits.any((fit) => fit.contradicted),
        open: fits.any((fit) => fit.open),
      );
    case AnyCondition(:final items) when items.isNotEmpty:
      final fits = [for (final item in items) _fit(item, content, state)];
      final best = fits.map((fit) => fit.value).reduce((a, b) => a > b ? a : b);
      return (
        value: best,
        // Nothing hits and an answer says otherwise.
        contradicted:
            fits.every((fit) => fit.value == 0) &&
            fits.any((fit) => fit.contradicted),
        // Open unless one item holds for sure.
        open: !fits.any((fit) => fit.value == best && !fit.open),
      );
    default:
      final holdsNow = conditionHolds(condition, content, state);
      return (
        value: holdsNow ? 1.0 : 0.0,
        contradicted: false,
        open: !holdsNow,
      );
  }
}

/// The answers a condition asks for, for the list of what it builds on.
/// The answer conditions inside [condition] (through all and any).
Iterable<AnswerCondition> answerLeaves(Condition condition) =>
    switch (condition) {
      AnswerCondition() => [condition],
      AllCondition(:final items) ||
      AnyCondition(:final items) => items.expand(answerLeaves),
      _ => const [],
    };
