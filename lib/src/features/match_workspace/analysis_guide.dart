import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';

/// Guidad matchstart (live analysis step 3e): the first part of the match
/// as one short question at a time, each answered with one tap. An answer
/// is an ordinary registration (a bank observation, or the opponent's
/// formation as a structure), so patterns, suggestions, the half-time
/// picture and the review work as for any other.
///
/// Text is kept to a word or two on purpose: the leader reads it while
/// following the match, the substitutions and everything else.

/// One answer: a bank observation (`opp_press.zonal`), or with
/// [GuideQuestion.formationPhase] a formation.
class GuideAnswer {
  const GuideAnswer(this.key, this.label);
  final String key;
  final AnalysisLabel label;
}

class GuideQuestion {
  const GuideQuestion(
    this.id,
    this.title, {
    this.answers = const [],
    this.formationPhase,
  });
  final String id;
  final AnalysisLabel title;
  final List<GuideAnswer> answers;

  /// Set for a formation question: the structure phase it records in;
  /// the answers are then the format's formations.
  final String? formationPhase;

  bool get isFormation => formationPhase != null;
}

/// The questions, in the order the game shows them: how they build up,
/// how they press, how they defend, the two transitions.
const guideQuestions = <GuideQuestion>[
  GuideQuestion(
    'formation',
    AnalysisLabel('Deras formation', 'Their formation'),
    formationPhase: 'opp_build_up',
  ),
  GuideQuestion(
    'build_up',
    AnalysisLabel('Uppspel', 'Build-up'),
    answers: [
      GuideAnswer('opp_attack.short_build_up', AnalysisLabel('Kort', 'Short')),
      GuideAnswer('opp_attack.long_build_up', AnalysisLabel('Långt', 'Long')),
    ],
  ),
  GuideQuestion(
    'build_up_target',
    AnalysisLabel('De söker', 'They look for'),
    answers: [
      GuideAnswer(
        'opp_attack.seeks_holding_mid',
        AnalysisLabel('Mittfältet', 'Midfield'),
      ),
      GuideAnswer(
        'opp_attack.seeks_striker',
        AnalysisLabel('Anfallaren', 'The striker'),
      ),
      GuideAnswer(
        'opp_attack.seeks_full_back',
        AnalysisLabel('Ytterbacken', 'The full-back'),
      ),
      GuideAnswer(
        'opp_attack.seeks_winger',
        AnalysisLabel('Yttern', 'The winger'),
      ),
    ],
  ),
  GuideQuestion(
    'press_line',
    AnalysisLabel('Pressar högt', 'Press high'),
    answers: [
      GuideAnswer('opp_press.first_line_one', AnalysisLabel('1', '1')),
      GuideAnswer('opp_press.first_line_two', AnalysisLabel('2', '2')),
      GuideAnswer('opp_press.first_line_three', AnalysisLabel('3', '3')),
      GuideAnswer('opp_press.first_line_four', AnalysisLabel('4+', '4+')),
    ],
  ),
  GuideQuestion(
    'press_intensity',
    AnalysisLabel('Pressen', 'The press'),
    answers: [
      GuideAnswer(
        'opp_press.aggressive',
        AnalysisLabel('Aggressiv', 'Aggressive'),
      ),
      GuideAnswer('opp_press.passive', AnalysisLabel('Passiv', 'Passive')),
    ],
  ),
  GuideQuestion(
    'press_type',
    AnalysisLabel('Presstyp', 'Press type'),
    answers: [
      GuideAnswer('opp_press.man_oriented', AnalysisLabel('Man', 'Man')),
      GuideAnswer('opp_press.zonal', AnalysisLabel('Zon', 'Zone')),
    ],
  ),
  GuideQuestion(
    'press_direction',
    AnalysisLabel('Pressen styr', 'The press forces'),
    answers: [
      GuideAnswer('opp_press.forces_wide', AnalysisLabel('Ut', 'Wide')),
      GuideAnswer('opp_press.forces_inside', AnalysisLabel('In', 'Inside')),
    ],
  ),
  GuideQuestion(
    'back_line',
    AnalysisLabel('Backlinje', 'Back line'),
    answers: [
      GuideAnswer('opp_defence.high_line', AnalysisLabel('Hög', 'High')),
      GuideAnswer('opp_defence.low_line', AnalysisLabel('Låg', 'Low')),
    ],
  ),
  GuideQuestion(
    'defence_width',
    AnalysisLabel('Försvaret', 'The defence'),
    answers: [
      GuideAnswer(
        'opp_defence.narrow_compact',
        AnalysisLabel('Smalt', 'Narrow'),
      ),
      GuideAnswer('opp_defence.wide', AnalysisLabel('Brett', 'Wide')),
    ],
  ),
  GuideQuestion(
    'their_win',
    AnalysisLabel('De vinner bollen', 'They win the ball'),
    answers: [
      GuideAnswer(
        'after_our_loss.counter_central',
        AnalysisLabel('Kontrar centralt', 'Counter centrally'),
      ),
      GuideAnswer(
        'after_our_loss.counter_wide',
        AnalysisLabel('Kontrar på kant', 'Counter wide'),
      ),
      GuideAnswer(
        'after_our_loss.keeps_ball',
        AnalysisLabel('Behåller', 'Keep it'),
      ),
    ],
  ),
  GuideQuestion(
    'their_loss',
    AnalysisLabel('De tappar bollen', 'They lose the ball'),
    answers: [
      GuideAnswer(
        'after_our_win.counter_press',
        AnalysisLabel('Återerövrar', 'Win it back'),
      ),
      GuideAnswer(
        'after_our_win.quick_retreat',
        AnalysisLabel('Faller hem', 'Drop back'),
      ),
    ],
  ),
];

/// The bank observation an answer registers (every key is in the bank;
/// a test holds it to that).
ObservationDefinition? guideObservation(GuideAnswer answer) =>
    observationByKey(answer.key);

/// What has been answered, on any device: an active observation of one of
/// the question's answers, or a current formation in its phase. The
/// formation's text is the answer then.
class GuideAnswered {
  const GuideAnswered(this.question, this.labels);
  final GuideQuestion question;

  /// The answers given, with how many times (`Man ×2`), as labels.
  final List<({String? key, AnalysisLabel label, int count})> labels;
}

GuideAnswered? guideAnsweredOf(GuideQuestion question, MatchAnalysis analysis) {
  if (question.isFormation) {
    final current =
        analysis.currentStructures[question.formationPhase] ?? const [];
    if (current.isEmpty) return null;
    return GuideAnswered(question, [
      for (final item in current)
        (
          key: null,
          label: AnalysisLabel(
            '${item.detail['formation'] ?? ''}',
            '${item.detail['formation'] ?? ''}',
          ),
          count: 1,
        ),
    ]);
  }
  final counts = analysis.observationCounts();
  final given = [
    for (final answer in question.answers)
      if ((counts[answer.key] ?? 0) > 0)
        (key: answer.key, label: answer.label, count: counts[answer.key]!),
  ];
  return given.isEmpty ? null : GuideAnswered(question, given);
}

/// Where the guide stands: the question to ask now, and how far it is.
/// [order] is this device's order (Vet inte än moves a question last);
/// [skipped] are those set aside (Hoppa över).
class GuideProgress {
  const GuideProgress({
    required this.current,
    required this.done,
    required this.total,
  });

  /// Null when every question is answered or skipped.
  final GuideQuestion? current;
  final int done, total;

  bool get finished => current == null;
}

GuideProgress guideProgress(
  MatchAnalysis analysis, {
  List<String>? order,
  Set<String> skipped = const {},
}) {
  final questions = guideOrdered(order);
  GuideQuestion? current;
  var done = 0;
  for (final question in questions) {
    if (skipped.contains(question.id) ||
        guideAnsweredOf(question, analysis) != null) {
      done++;
    } else {
      current ??= question;
    }
  }
  return GuideProgress(current: current, done: done, total: questions.length);
}

/// The questions in this device's order.
List<GuideQuestion> guideOrdered(List<String>? order) {
  final byId = {for (final question in guideQuestions) question.id: question};
  return [
    ...?order?.map((id) => byId[id]).nonNulls,
    for (final question in guideQuestions)
      if (!(order?.contains(question.id) ?? false)) question,
  ];
}

/// Marks a registration as the guide's answer, so a changed answer takes
/// back only what the guide registered, never what was seen on Observera.
const guideDetail = <String, dynamic>{'via': 'guide'};

/// The answers chosen now: the observations seen (on any device), or the
/// current formation.
Set<String> guideSelected(GuideQuestion question, MatchAnalysis analysis) {
  if (question.isFormation) {
    return {
      for (final item
          in analysis.currentStructures[question.formationPhase] ?? const [])
        '${item.detail['formation'] ?? ''}',
    };
  }
  final counts = analysis.observationCounts();
  return {
    for (final answer in question.answers)
      if ((counts[answer.key] ?? 0) > 0) answer.key,
  };
}

/// Choosing [key] (an observation question): the guide's earlier answers
/// to take back, and whether [key] is to be registered. The answer already
/// chosen changes nothing; with [remove] it is taken back instead.
({List<AnalysisItem> voided, bool add}) guideChoose(
  GuideQuestion question,
  MatchAnalysis analysis,
  String key, {
  bool remove = false,
}) {
  final keys = {for (final answer in question.answers) answer.key};
  final voided = [
    for (final item in analysis.items.values)
      if (item.isActive &&
          item.kind == AnalysisKind.observation &&
          keys.contains(item.definitionKey) &&
          item.detail['via'] == 'guide' &&
          (remove ? item.definitionKey == key : item.definitionKey != key))
        item,
  ];
  final add = !remove && !guideSelected(question, analysis).contains(key);
  return (voided: voided, add: add);
}

/// The order after Vet inte än on [id]: it comes back after the others.
List<String> guideDefer(List<String>? order, String id) => [
  for (final question in guideOrdered(order))
    if (question.id != id) question.id,
  id,
];

/// The opponent picture at the end: every answered question, in order.
List<GuideAnswered> guidePicture(MatchAnalysis analysis) => [
  for (final question in guideQuestions) ?guideAnsweredOf(question, analysis),
];
