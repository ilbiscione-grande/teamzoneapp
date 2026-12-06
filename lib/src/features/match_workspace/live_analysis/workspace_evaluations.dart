part of 'workspace_controller.dart';

/// Evaluating and adjusting decisions (Live Analysis 2.0, step 2c): a
/// quick evaluation in one tap, a deep one with how it was carried out
/// apart from what it gave, an adjusted instruction, and a quiet reminder
/// when an instruction has gone unevaluated for a while.
///
/// Recording an evaluation needs the analysis right; what it changes on
/// the decision (evaluated, adjusted, closed) needs the plan right, as on
/// the server.
extension LiveEvaluations on LiveWorkspaceController {
  /// The statuses a decision can be evaluated in: it is on the pitch.
  static const evaluable = {'active', 'evaluated', 'adjusted'};

  /// Match time without an evaluation before the reminder shows.
  static const remindAfterSeconds = 5 * 60;

  List<AnalysisItem> evaluationsOf(AnalysisItem decision) =>
      evaluationsByDecision(analysis)[decision.id] ?? const [];

  bool canEvaluate(AnalysisItem decision) =>
      canEdit && evaluable.contains(decision.status);

  /// One tap: what it gave. Anything but "too early" marks the decision
  /// evaluated.
  Future<void> evaluateQuick(AnalysisItem decision, String result) async {
    if (!canEvaluate(decision)) return;
    await _record(records.evaluation(decision, result, time: _clock()));
    if (result != 'too_early') await _settle(decision, 'evaluated');
  }

  /// The deep evaluation; [next] decides what follows: keep, change (with
  /// [instruction]) or stop.
  Future<void> evaluateDeep(
    AnalysisItem decision, {
    required String result,
    String? execution,
    String? situations,
    List<String> effects = const [],
    String? note,
    String? next,
    String? instruction,
  }) async {
    if (!canEvaluate(decision)) return;
    final decide = canDecide ? next : null;
    final evaluation = records.evaluation(
      decision,
      result,
      time: _clock(),
      deep: true,
      execution: execution,
      situations: situations,
      effects: effects,
      note: note,
      next: decide,
    );
    await _record(evaluation);
    // Into the experience bank (3b), once the evaluation is on the server.
    await experiences.add(
      decision.id,
      evaluation.id,
      experienceExtra(content, analysis, decision, evaluation),
    );
    unawaited(_flushExperiences());
    final current = analysis.items[decision.id] ?? decision;
    switch (decide) {
      case 'stop':
        await close(current);
      case 'change' when instruction != null:
        await adjust(current, instruction);
      default:
        if (result != 'too_early') await _settle(current, 'evaluated');
    }
  }

  /// A new instruction for a decision in force; it applies from now.
  Future<void> adjust(AnalysisItem decision, String instruction) async {
    final text = instruction.trim();
    if (!canDecide || text.isEmpty || !evaluable.contains(decision.status)) {
      return;
    }
    final time = _clock();
    await sync.update(decision, {
      'status': 'adjusted',
      'detail': {
        ...decision.detail,
        'instruction': text.length > maxInstructionLength
            ? text.substring(0, maxInstructionLength)
            : text,
        'adapted': true,
        'active_from': ?time.elapsedSeconds,
        'active_minute': ?time.displayMinute,
      },
    });
  }

  /// True when [decision] has been on the pitch for a while (match time)
  /// since it began to apply or was last evaluated.
  bool needsEvaluation(AnalysisItem decision) {
    if (!evaluable.contains(decision.status)) return false;
    final now = _clock().elapsedSeconds;
    final from = (decision.detail['active_from'] as num?)?.toInt();
    if (now == null || from == null) return false;
    var since = from;
    for (final evaluation in evaluationsOf(decision)) {
      final at = evaluation.elapsedSeconds;
      if (at != null && at > since) since = at;
    }
    return now - since >= remindAfterSeconds;
  }

  Future<void> _settle(AnalysisItem decision, String status) async {
    if (!canDecide) return;
    final current = analysis.items[decision.id] ?? decision;
    if (current.status == status) return;
    await sync.update(current, {'status': status});
  }
}
