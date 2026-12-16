part of 'workspace_controller.dart';

/// Evaluating and adjusting decisions (Live Analysis 2.0, step 2c): a
/// quick evaluation in one tap, a deep one with how it was carried out
/// apart from what it gave, an adjusted instruction, and a quiet reminder
/// when an instruction has gone unevaluated for a while.
///
/// Recording an evaluation needs the analysis right; what it changes on
/// the decision (adjusted, closed) needs the plan right, as on the server.
///
/// Since 2026-12-13 (Matchläge, decision 5) an evaluation never changes
/// the decision's status by itself: the instruction stays in force until
/// the coach ends or replaces it. Evaluating and the instruction's life
/// are two things. Only the deep evaluation's explicit choice – change or
/// stop – touches the decision.
extension LiveEvaluations on LiveWorkspaceController {
  /// The statuses a decision can be evaluated in: it is on the pitch.
  static const evaluable = {'active', 'evaluated', 'adjusted'};

  /// Match time without an evaluation before the reminder shows.
  static const remindAfterSeconds = 5 * 60;

  List<AnalysisItem> evaluationsOf(AnalysisItem decision) =>
      evaluationsByDecision(analysis)[decision.id] ?? const [];

  bool canEvaluate(AnalysisItem decision) =>
      canEdit && evaluable.contains(decision.status);

  /// One tap: what it gave. The instruction stays active; it can be
  /// evaluated again. Kept as a preliminary experience (one per decision:
  /// repeated taps are not independent tests).
  Future<AnalysisItem?> evaluateQuick(
    AnalysisItem decision,
    String result,
  ) async {
    if (!canEvaluate(decision)) return null;
    final evaluation = records.evaluation(decision, result, time: _clock());
    await _record(evaluation);
    await experiences.add(
      decision.id,
      evaluation.id,
      experienceExtra(content, analysis, decision, evaluation),
      deep: false,
    );
    unawaited(_saveExperience());
    return evaluation;
  }

  /// Ångra for one evaluation (T3 §10.4): exactly that registration is
  /// voided, by its id, on every device; another leader's are untouched.
  /// The decision's experience then follows the evaluation still
  /// standing, or waits no more when none does.
  Future<void> undoEvaluation(AnalysisItem evaluation) async {
    if (!canEdit || !evaluation.isActive) return;
    final decisionId = evaluation.relatedIds.firstOrNull;
    await sync.voidItem(evaluation);
    if (decisionId == null) return;
    final decision = analysis.items[decisionId];
    final left = decision == null
        ? const <AnalysisItem>[]
        : [
            for (final item in evaluationsOf(decision))
              if (item.id != evaluation.id) item,
          ];
    if (decision == null || left.isEmpty) {
      await experiences.remove(decisionId);
    } else {
      final last = left.last;
      await experiences.add(
        decision.id,
        last.id,
        experienceExtra(content, analysis, decision, last),
        deep: last.detail['type'] == 'deep',
      );
    }
    unawaited(_saveExperience());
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
    unawaited(_saveExperience());
    final current = analysis.items[decision.id] ?? decision;
    switch (decide) {
      case 'stop':
        await close(current);
      case 'change' when instruction != null:
        await adjust(current, instruction);
      default:
      // Keep: the instruction stays as it is.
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

  /// Saves the waiting experience once its evaluation is on the server:
  /// the evaluation goes first, then the experience follows.
  Future<void> _saveExperience() async {
    try {
      await sync.flush();
    } catch (error) {
      AppErrors.caught('live_workspace.experienceFlush', error);
    }
    await _flushExperiences();
  }
}
