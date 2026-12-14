/// What an instruction remembers of the match picture when the coach
/// activates it (spec §24, approval 2026-12-14 point 11): a snapshot in
/// the decision's `detail.context`, never rewritten when answers change
/// later. The experience bank reads `answers` and `score` from it.
///
/// The detail is at most 4096 characters on the server, and nothing may
/// be cut afterwards, so the snapshot is built small: the base formation
/// and the answers of the instruction's own track (at most 3 + 36
/// questions, a few short ids each). [coreContextLimit] leaves room for
/// the instruction (≤ 500 characters) and the rest of the detail; the
/// test fills every question to show it holds.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// The most characters the context may take in the detail.
const coreContextLimit = 3000;

Map<String, dynamic> coreActivationContext(
  AnalysisContent content,
  EngineState state,
  CoreSolution solution, {
  Map<String, int>? score,
}) {
  final track = solution.solution.track;
  final answers = <String, List<String>>{};
  for (final question in content.questions) {
    final ofTrack = question.track == null || question.track == track;
    final answer = state.answers[question.id];
    if (!ofTrack || answer == null || answer.values.isEmpty) continue;
    answers[question.id] = answer.values.toList()..sort();
  }
  return {
    'track': ?track,
    'answers': answers,
    'score': ?score,
    'level': solution.level.name,
    'fit': solution.fit.name,
    if (solution.situational) 'situational': true,
    if (solution.check != null) 'check': true,
    if (solution.risks.isNotEmpty) 'risk': true,
    if (solution.criticalRisk) 'critical_risk': true,
    if (solution.obstacle) 'obstacle': true,
    'intent': ?solution.intent,
    'variant': ?solution.variant?.id,
    'because': solution.because.toSet().toList(),
  };
}
