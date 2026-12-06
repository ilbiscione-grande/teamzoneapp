part of 'workspace_controller.dart';

/// Deciding on solutions (Live Analysis 2.0, step 2b): choose (or save for
/// later), communicate, activate, close; replace one in force; the coach's
/// own instruction. Every decision carries the match as it was when it was
/// made. Deciding needs the plan right (match.plan); saving for later
/// needs only the analysis right.
extension LiveDecisions on LiveWorkspaceController {
  bool get canDecide => analysis.canDecide;

  /// Decisions in force (chosen, communicated, active …), oldest first.
  List<AnalysisItem> get inForce => [
    for (final item in decisionItems(analysis))
      if (decisionsInForce.contains(item.status)) item,
  ];

  /// Solutions saved for later.
  List<AnalysisItem> get saved => [
    for (final item in decisionItems(analysis))
      if (item.status == 'suggested') item,
  ];

  /// The decisions in force in [area]: choosing another there may work
  /// against them.
  List<AnalysisItem> conflicts(String area) => [
    for (final item in inForce)
      if (item.detail['area'] == area) item,
  ];

  /// [solution] chosen ([decide]) or saved for later, with [instruction]
  /// (the package's, or as the coach adapted it). [replaces] are decisions
  /// it takes over from: they stay in the history as replaced.
  Future<void> decideSolution(
    SolutionSuggestion solution, {
    required bool decide,
    String? instruction,
    List<AnalysisItem> replaces = const [],
  }) async {
    if (!canEdit || (decide && !canDecide)) return;
    final response = solution.response;
    final given = response.instruction.of(swedish: true);
    final text = (instruction ?? given).trim();
    await _replace(replaces);
    await _record(
      records.decision(
        response: response.id,
        version: response.version,
        area: response.area,
        name: response.name,
        command: response.command,
        instruction: text,
        adapted: text != given,
        status: decide ? 'chosen' : 'suggested',
        time: _clock(),
        context: _snapshot(solution),
        replaces: [for (final item in replaces) item.id],
      ),
    );
  }

  /// The coach's own instruction, decided at once.
  Future<void> decideOwn(
    String command,
    String instruction,
    ContentArea area, {
    List<AnalysisItem> replaces = const [],
  }) async {
    final name = command.trim();
    if (!canEdit || !canDecide || name.isEmpty) return;
    await _replace(replaces);
    await _record(
      records.decision(
        response: ownResponse,
        area: area.id,
        name: ContentLabel(name, name),
        command: ContentLabel(name, name),
        instruction: instruction.trim(),
        own: true,
        status: 'chosen',
        time: _clock(),
        context: _snapshot(null),
        replaces: [for (final item in replaces) item.id],
      ),
    );
  }

  /// A saved solution decided on after all.
  Future<void> decideSaved(AnalysisItem item) async {
    if (!canDecide || item.status != 'suggested') return;
    await sync.update(item, {'status': 'chosen'});
  }

  /// The next step while in force: chosen → communicated → active.
  String? nextStep(AnalysisItem item) {
    final at = decisionSteps.indexOf(item.status ?? '');
    return at < 0 || at == decisionSteps.length - 1
        ? null
        : decisionSteps[at + 1];
  }

  Future<void> advance(AnalysisItem item) async {
    final next = nextStep(item);
    if (next == null || !canDecide) return;
    // When it began to apply: the evaluation reminder counts from there.
    final time = _clock();
    await sync.update(item, {
      'status': next,
      if (next == 'active')
        'detail': {
          ...item.detail,
          'active_from': ?time.elapsedSeconds,
          'active_minute': ?time.displayMinute,
        },
    });
  }

  /// Done with: it stays in the history as closed, and can be suggested
  /// again.
  Future<void> close(AnalysisItem item) async {
    if (!canDecide) return;
    await sync.update(item, {'status': 'closed'});
  }

  Future<void> _replace(List<AnalysisItem> items) async {
    for (final item in items) {
      await sync.update(item, {'status': 'replaced'});
    }
  }

  /// The match as it is: time, score, block, and the answers the solution
  /// builds on (all current answers for an own instruction, at most 12).
  Map<String, dynamic> _snapshot(SolutionSuggestion? solution) {
    final time = _clock();
    final response = solution?.response;
    final read = <String>{
      if (response != null) ...[
        for (final condition in response.requires) ...condition.questions,
        for (final condition in response.supports) ...condition.questions,
        ...?response.situationalWhen?.questions,
        for (final verify in response.verify) verify.question,
      ],
    };
    final answers = state.answers;
    final picked = response == null
        ? answers.keys.take(12)
        : read.where(answers.containsKey);
    return {
      'period': ?time.period,
      'minute': ?time.displayMinute,
      'score': {'us': _match.us, 'them': _match.them},
      'block': ?block,
      if (solution != null) 'standing': solution.standing.name,
      'answers': {
        for (final id in picked) id: answers[id]!.values.toList()..sort(),
      },
    };
  }
}
