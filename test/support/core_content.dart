// Shared by the tactical core tests: the package and a match state.
import 'dart:convert';
import 'dart:io';

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_questions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

Map<String, dynamic> coreJson() =>
    jsonDecode(
          File('assets/live_analysis/teamzone_core.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

Map<String, dynamic> eksjoJson() =>
    jsonDecode(File('docs/content/eksjo-a-core.json').readAsStringSync())
        as Map<String, dynamic>;

AnalysisContent coreContent({bool eksjo = false}) {
  final json = eksjo ? mergeContentJson(coreJson(), eksjoJson()) : coreJson();
  final result = validateContent(json);
  if (result.content == null) {
    throw StateError(result.issues.take(5).join('\n'));
  }
  return result.content!;
}

/// Short names: 'a_type' → q_a_base_type, 'a19' → q_a19.
String q(String short) => switch (short) {
  'formation' => 'q_base_formation',
  'a_form' => 'q_a_base_formation',
  'a_type' => 'q_a_base_type',
  'a_height' => 'q_a_base_height',
  'b_struct' => 'q_b_base_structure',
  'b_type' => 'q_b_base_type',
  'b_area' => 'q_b_base_area',
  _ => 'q_$short',
};

/// A state from answers in the order given.
EngineState match(Map<String, String> answers) {
  var order = 0;
  return EngineState(
    answers: {
      for (final entry in answers.entries)
        q(entry.key): EngineAnswer(q(entry.key), {entry.value}, order: ++order),
    },
  );
}

/// The questions suggested, as ids.
List<String> asked(
  AnalysisContent content,
  EngineState state,
  String track, {
  String? pinned,
  Set<String> recheck = const {},
}) => [
  for (final item in coreQuestions(
    content,
    state,
    track: track,
    pinned: pinned,
    recheck: recheck,
  ))
    item.question.id,
];

/// The solution cards, as keys (s_a10/behind_wb).
List<String> cards(
  AnalysisContent content,
  EngineState state,
  String track, {
  Map<String, int> experience = const {},
}) => [
  for (final item in coreSolutions(
    content,
    state,
    track: track,
    experience: experience,
  ).top)
    item.key,
];

CoreSolution? solution(
  AnalysisContent content,
  EngineState state,
  String key, {
  String? track,
  Map<String, int> experience = const {},
}) {
  for (final item in coreSolutions(
    content,
    state,
    track: track,
    experience: experience,
  ).all) {
    if (item.key == key) return item;
  }
  return null;
}
