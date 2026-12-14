/// What a question can add now (2026-12-14, kunskapsstyrd analys §3): a
/// tactical branch is something the package already has – an insight
/// (`insights`) or a solution (`responses`) – and its conditions say what
/// it still needs. No knowledge engine of its own: the branches are read
/// from the conditions as they stand, each on its own, so branches in one
/// area move on apart. Pure and deterministic; no I/O.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';

/// Why a question is worth asking for a branch, strongest first.
enum NeedKind {
  /// A requirement of a solution that is otherwise there.
  critical,

  /// A check of a solution still to look into: confirms an opportunity.
  confirm,

  /// The coach's chosen situation (Problem or Möjlighet) asks for it.
  focus,

  /// A condition of an insight something else already holds for: may
  /// show a new opportunity or threat.
  discover,
}

/// Test values (2026-12-14: initial, not final).
const criticalBonus = 25;
const confirmBonus = 20;
const focusBonus = 15;
const discoverBonus = 15;

int needBonus(NeedKind kind) => switch (kind) {
  NeedKind.critical => criticalBonus,
  NeedKind.confirm => confirmBonus,
  NeedKind.focus => focusBonus,
  NeedKind.discover => discoverBonus,
};

/// What [question] can add, with the line the coach reads (Syfte).
class QuestionNeed {
  const QuestionNeed(this.kind, this.why, {this.branch});
  final NeedKind kind;
  final ContentLabel why;

  /// The insight or solution id it serves.
  final String? branch;

  int get bonus => needBonus(kind);
}

/// How many solutions still to look into ask for their questions.
const neededSolutions = 3;

/// Question id → what it can add now, the strongest reason kept.
///
/// [solutions]: every solution over the threshold, the strongest first
/// ([allSolutionsFor]). [focus]: question id → why, from the coach's
/// chosen situations (§6).
Map<String, QuestionNeed> questionNeeds(
  AnalysisContent content,
  EngineState state,
  List<SolutionSuggestion> solutions,
) {
  final needs = <String, QuestionNeed>{};
  void add(String question, QuestionNeed need) {
    final before = needs[question];
    if (before == null || need.kind.index < before.kind.index) {
      needs[question] = need;
    }
  }

  final situations = [
    for (final id in state.situations) ?content.situation(id),
  ];
  final focusedResponses = {
    for (final situation in situations) ...situation.responses,
  };
  // Solutions still to look into: their open requirements are critical,
  // their open checks confirm. A chosen situation's own always ask.
  final investigate = solutions
      .where((s) => s.category == SolutionCategory.investigate)
      .toList();
  for (final solution in [
    ...investigate.take(neededSolutions),
    ...investigate
        .skip(neededSolutions)
        .where((s) => focusedResponses.contains(s.response.id)),
  ]) {
    final command = solution.response.command;
    final why = ContentLabel(
      'Behövs för ${command.sv}',
      'Needed for ${command.en}',
    );
    for (final check in solution.checks) {
      if (check.state != CheckState.unknown && check.state != CheckState.once) {
        continue;
      }
      add(
        check.question,
        QuestionNeed(
          check.required ? NeedKind.critical : NeedKind.confirm,
          why,
          branch: solution.response.id,
        ),
      );
    }
  }

  for (final situation in situations) {
    final label = situation.label;
    for (final question in situation.questions) {
      add(
        question,
        QuestionNeed(
          NeedKind.focus,
          ContentLabel('Fokus: ${label.sv}', 'Focus: ${label.en}'),
          branch: situation.id,
        ),
      );
    }
  }

  // Insights under way: one condition holds, none contradicts, the rest
  // not known yet.
  for (final insight in content.insights) {
    final leaves = answerLeaves(insight.when).toList();
    if (leaves.length < 2) continue;
    var holding = 0;
    var contradicted = false;
    final open = <String>[];
    for (final leaf in leaves) {
      final answer = state.answers[leaf.question];
      if (answer == null || _unclear(content, leaf.question, answer)) {
        open.add(leaf.question);
      } else if (conditionHolds(leaf, content, state)) {
        holding++;
      } else {
        contradicted = true;
      }
    }
    if (holding == 0 || contradicted || open.isEmpty) continue;
    final short = insight.short ?? insight.label;
    for (final question in open) {
      add(
        question,
        QuestionNeed(
          NeedKind.discover,
          ContentLabel('Kan visa: ${short.sv}', 'May show: ${short.en}'),
          branch: insight.id,
        ),
      );
    }
  }
  return needs;
}

bool _unclear(AnalysisContent content, String id, EngineAnswer answer) {
  final question = content.question(id);
  return question != null &&
      answer.values.every(
        (value) => question.answer(value)?.meaning == 'unclear',
      );
}
