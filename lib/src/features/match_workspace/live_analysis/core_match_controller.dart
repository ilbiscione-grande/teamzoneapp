/// The tactical core's Matchläge (T3, 2026-12-16): what the coach sees and
/// does per track – the ground picture, the deepening questions and the
/// solutions – on top of the frozen core engine (T2.2) and the existing
/// [LiveWorkspaceController] (outbox, sync, records, decisions,
/// evaluations, experiences). No tactics here: every question, solution,
/// level and order comes from the engine.
///
/// Kept on this device only: which track a phone shows, which answer
/// options are open, the question in front of the coach, the solution
/// being looked at, the instruction opened. Everything registered is
/// shared, as before.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_context.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_questions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

/// The opponent's base formation: chosen apart from the tracks (§6.1).
const baseFormationQuestion = 'q_base_formation';

/// The quick evaluation's answers (§10.1) and the statuses they are kept
/// as (the existing evaluation statuses: no database change). Oklart is
/// `too_early`, which the experience bank counts as not enough data –
/// never as a failure.
const coreEvaluationResults = {
  'working': ContentLabel('Ja', 'Yes'),
  'partly': ContentLabel('Delvis', 'Partly'),
  'not_working': ContentLabel('Nej', 'No'),
  'too_early': ContentLabel('Oklart', 'Unclear'),
};

/// The decision statuses that are in force.
const coreInForce = {
  'chosen',
  'communicated',
  'active',
  'evaluated',
  'adjusted',
};

class CoreMatchController extends ChangeNotifier {
  CoreMatchController(this.live, {this.unconfirmed = false}) {
    live.addListener(_changed);
  }

  final LiveWorkspaceController live;

  /// The content is the app's own core, not yet confirmed by the server
  /// (offline at the start, D3): registrations carry its key, and are
  /// parked rather than lost if the match turns out locked to another.
  final bool unconfirmed;

  AnalysisContent get content => live.content;
  MatchAnalysis get analysis => live.analysis;
  bool get canEdit => live.canEdit;
  bool get canDecide => live.analysis.canDecide;

  // ---- Device state ----

  /// The track a phone shows (§5.1).
  String get track => _track;
  String _track = trackUs;
  set track(String value) {
    if (value == _track) return;
    _track = value;
    notifyListeners();
  }

  /// Per track: the ground observation whose answers are open; null =
  /// closed. A new analysis starts with the first one open (§6.5).
  final _groundOpen = <String, String?>{};
  final _groundTouched = <String>{};
  bool get formationOpen => _formationOpen;
  bool _formationOpen = false;
  set formationOpen(bool value) {
    if (value == _formationOpen) return;
    _formationOpen = value;
    notifyListeners();
  }

  /// Per track: the question in front of the coach, and the ones shown
  /// before it (Tillbaka).
  final _shown = <String, String?>{};
  final _history = <String, List<String>>{};

  /// Per track: the solution the coach chose to look at (null: the
  /// engine's first choice), and whether Mer info is open.
  final _viewed = <String, String?>{};
  final _more = <String, bool>{};

  /// The one instruction opened in the row (§9.2).
  String? get expanded => _expanded;
  String? _expanded;

  // ---- What the engine says ----

  EngineState? _state;
  Set<String>? _recheck;
  final _questions = <String, List<CoreQuestion>>{};
  final _solutions = <String, CoreSolutions>{};

  EngineState get state => _state ??= engineStateFrom(analysis);

  /// Deepening answers to check again after a ground observation changed
  /// (§7.4): derived from the registrations, so every device marks the
  /// same ones. Never deleted, never counted while marked.
  Set<String> get recheck => _recheck ??= _findRecheck();

  Set<String> _findRecheck() {
    final found = <String>{};
    final items = answerItems(analysis);
    final byId = {for (final item in items) item.id: item};
    for (final item in items) {
      final question = content.question(item.definitionKey!);
      if (question == null || !isGround(question)) continue;
      final previous = item.relatedIds
          .map((id) => byId[id] ?? analysis.items[id])
          .whereType<AnalysisItem>()
          .firstOrNull;
      if (previous == null) continue;
      final before = answerValues(previous);
      if (setEquals(before, answerValues(item))) continue;
      for (final id in coreRecheck(
        content,
        state,
        question: question.id,
        before: before,
      )) {
        final answer = live.answers[id];
        if (answer != null && answer.recordedAt.isBefore(item.recordedAt)) {
          found.add(id);
        }
      }
    }
    return found;
  }

  /// The ground observations of [track], in order (§6.2–6.3).
  List<ContentQuestion> ground(String track) => [
    for (final question in content.questions)
      if (question.track == track && isGround(question)) question,
  ];

  ContentQuestion? get baseFormation => content.question(baseFormationQuestion);

  /// The current values of [question], if answered.
  Set<String>? valuesOf(String question) => state.answers[question]?.values;

  /// At most four unanswered questions for [track], the one in front kept
  /// while it is still suggested (§7.2).
  List<CoreQuestion> questions(String track) =>
      _questions[track] ??= coreQuestions(
        content,
        state,
        track: track,
        pinned: _shown[track],
        recheck: recheck,
      );

  /// The question in front of the coach in [track]: kept, else the
  /// engine's first. An answered one only when the coach went back to it.
  ContentQuestion? shown(String track) {
    final id = _shown[track];
    final list = questions(track);
    if (id != null) {
      final question = content.question(id);
      final listed = list.any((q) => q.question.id == id);
      if (question != null && (listed || state.answers.containsKey(id))) {
        return question;
      }
    }
    _shown[track] = list.firstOrNull?.question.id;
    return list.firstOrNull?.question;
  }

  /// Where the question in front is among the suggestions (dots), or -1
  /// for an answered one the coach went back to.
  int position(String track) {
    final id = shown(track)?.id;
    return questions(track).indexWhere((q) => q.question.id == id);
  }

  /// Svep or arrows: another suggested question in front, nothing
  /// answered.
  void move(String track, int delta) {
    final list = questions(track);
    if (list.isEmpty) return;
    final at = position(track);
    final to = at < 0 ? 0 : (at + delta).clamp(0, list.length - 1);
    if (to == at) return;
    _show(track, list[to].question.id);
  }

  /// Hoppa: the next suggestion, nothing registered (§7.2).
  void skip(String track) {
    final list = questions(track);
    final at = position(track);
    if (list.length < 2) return;
    _show(track, list[(at + 1) % list.length].question.id);
  }

  /// Tillbaka: the question shown before.
  bool canGoBack(String track) => (_history[track] ?? const []).isNotEmpty;

  void back(String track) {
    final history = _history[track];
    if (history == null || history.isEmpty) return;
    _shown[track] = history.removeLast();
    _questions.remove(track);
    notifyListeners();
  }

  /// Puts [question] in front (from Tidigare svar or Alla frågor).
  void open(String track, ContentQuestion question) =>
      _show(track, question.id);

  void _show(String track, String id) {
    final now = _shown[track];
    if (now == id) return;
    if (now != null) (_history[track] ??= []).add(now);
    _shown[track] = id;
    _questions.remove(track);
    notifyListeners();
  }

  /// The answered deepening questions of [track], newest first.
  List<AnalysisItem> answered(String track) => [
    for (final item in answerItems(analysis).reversed)
      if (content.question(item.definitionKey!) case final question?
          when question.track == track && !isGround(question))
        item,
  ];

  /// The solutions for [track]: at most three cards, the engine's order.
  List<CoreSolution> solutions(String track) =>
      (_solutions[track] ??= coreSolutions(
        content,
        state,
        track: track,
        recheck: recheck,
      )).top;

  /// The card shown: the coach's choice while it is still offered, else
  /// the engine's first (§8.6).
  CoreSolution? viewed(String track) {
    final list = solutions(track);
    return list.where((s) => s.key == _viewed[track]).firstOrNull ??
        list.firstOrNull;
  }

  void view(String track, CoreSolution solution) {
    _viewed[track] = solution.key == solutions(track).firstOrNull?.key
        ? null
        : solution.key;
    _more[track] = false;
    notifyListeners();
  }

  bool moreOpen(String track) => _more[track] ?? false;

  void toggleMore(String track) {
    _more[track] = !moreOpen(track);
    notifyListeners();
  }

  // ---- The ground picture ----

  /// The ground observation whose answers show in [track]: the first
  /// unanswered one until the coach closes it or all are answered.
  String? groundOpen(String track) {
    if (_groundOpen.containsKey(track)) return _groundOpen[track];
    if (_groundTouched.contains(track)) return null;
    return ground(
      track,
    ).where((q) => !state.answers.containsKey(q.id)).firstOrNull?.id;
  }

  void toggleGround(String track, String question) {
    _groundTouched.add(track);
    _groundOpen[track] = groundOpen(track) == question ? null : question;
    notifyListeners();
  }

  /// Hoppa on a ground observation: the next one opens, nothing is
  /// registered (§6.5: skipping is not Oklart).
  void skipGround(String track, String question) {
    _groundTouched.add(track);
    final list = ground(track);
    final at = list.indexWhere((q) => q.id == question);
    _groundOpen[track] = list
        .skip(at + 1)
        .where((q) => !state.answers.containsKey(q.id))
        .firstOrNull
        ?.id;
    notifyListeners();
  }

  /// One tap: [value] for a ground observation (or the base formation);
  /// the next unanswered one opens (§6.5). A change marks what built on
  /// the old value for checking (§7.4); nothing is removed.
  Future<void> answerGround(ContentQuestion question, String value) async {
    if (question.id == baseFormationQuestion) _formationOpen = false;
    final track = question.track;
    if (track != null) {
      _groundTouched.add(track);
      final list = ground(track);
      final at = list.indexWhere((q) => q.id == question.id);
      _groundOpen[track] = list
          .skip(at + 1)
          .where((q) => !state.answers.containsKey(q.id))
          .firstOrNull
          ?.id;
    }
    await _answer(question, {value}, ground: true);
  }

  /// One tap: [value] for a deepening question; the next suggestion
  /// comes to the front and the solutions follow at once (§7.2).
  Future<void> answer(String track, ContentQuestion question, String value) {
    if (_shown[track] == question.id) {
      (_history[track] ??= []).add(question.id);
      _shown[track] = null;
    }
    return _answer(question, {value}, ground: false);
  }

  Future<void> _answer(
    ContentQuestion question,
    Set<String> values, {
    required bool ground,
  }) async {
    if (!canEdit) return;
    final previous = live.answers[question.id];
    final same = previous != null && setEquals(answerValues(previous), values);
    // The same answer to a question marked for checking confirms it.
    if (same && !recheck.contains(question.id)) {
      notifyListeners();
      return;
    }
    final item = live.records.answer(
      question,
      values,
      time: live.now(),
      previous: previous,
      again: same,
      revision: previous == null || same
          ? null
          : ground
          ? 'change'
          : 'correction',
    );
    await live.recordItem(item);
  }

  // ---- Instructions ----

  /// The decisions in force, in the order they were made (§9.2).
  List<AnalysisItem> get active => [
    for (final item in decisionItems(analysis))
      if (coreInForce.contains(item.status)) item,
  ];

  /// Ended or replaced decisions, newest first (§11).
  List<AnalysisItem> get past => [
    for (final item in decisionItems(analysis).reversed)
      if (!coreInForce.contains(item.status) && item.status != 'suggested')
        item,
  ];

  /// Whether [solution] (this variant) is already in force: no second
  /// activation (§9.1).
  bool isActive(CoreSolution solution) => active.any(
    (item) =>
        item.detail['response'] == solution.solution.id &&
        item.detail['variant'] == solution.variant?.id,
  );

  /// Aktivera (§9.1): in force at once, no dialog, with the match picture
  /// as it is now (§12). A changed order later never touches it.
  Future<void> activate(CoreSolution solution) async {
    if (!canEdit || !canDecide || isActive(solution)) return;
    final time = live.now();
    final team = solution.teamInstruction;
    final instruction = (team ?? solution.instruction).of(swedish: true);
    final match = live.match;
    _more[solution.solution.track ?? ''] = false;
    final item = live.records.decision(
      response: solution.solution.id,
      version: solution.solution.version,
      area: solution.solution.area,
      name: solution.solution.name,
      command: solution.command,
      instruction: instruction,
      status: 'active',
      time: time,
      context: {
        ...coreActivationContext(content, state, solution),
        'period': ?time.period,
        'minute': ?time.displayMinute,
        'score': {'us': match.us, 'them': match.them},
      },
      extra: {
        'variant': ?solution.variant?.id,
        'track': ?solution.solution.track,
        if (team != null) 'team_instruction': true,
        'active_from': ?time.elapsedSeconds,
        'active_minute': ?time.displayMinute,
      },
    );
    await live.recordItem(item);
  }

  void expand(String? decisionId) {
    _expanded = _expanded == decisionId ? null : decisionId;
    notifyListeners();
  }

  /// The quick evaluation (§10): registered at once, the instruction
  /// folds and stays in force. Gives the registration, for Ångra.
  Future<AnalysisItem?> evaluate(AnalysisItem decision, String result) async {
    _expanded = null;
    notifyListeners();
    return live.evaluateQuick(decision, result);
  }

  /// Ångra: exactly [evaluation], nothing else (§10.4).
  Future<void> undoEvaluation(AnalysisItem evaluation) =>
      live.undoEvaluation(evaluation);

  /// Avsluta (§11): out of the row; the decision, its evaluations and its
  /// match picture stay.
  Future<void> end(AnalysisItem decision) async {
    _expanded = null;
    await live.close(decision);
  }

  List<AnalysisItem> evaluationsOf(AnalysisItem decision) =>
      live.evaluationsOf(decision);

  /// The evaluation question of the decision's solution (§9.3).
  ContentLabel? evaluationQuestion(AnalysisItem decision) =>
      content.response('${decision.detail['response']}')?.evaluation;

  /// The decision may no longer fit (§7.4): a ground observation of its
  /// track changed since it was activated, or its solution is no longer
  /// relevant. A mark only: it stays in force.
  bool mayBeStale(AnalysisItem decision) {
    final context = decision.detail['context'];
    final then = context is Map ? context['answers'] : null;
    if (then is Map) {
      for (final question in [
        ?baseFormation,
        ...ground('${decision.detail['track'] ?? context!['track']}'),
      ]) {
        final before = then[question.id];
        final now = valuesOf(question.id);
        if (before is! List || now == null) continue;
        if (!setEquals(before.whereType<String>().toSet(), now)) return true;
      }
    }
    final response = '${decision.detail['response']}';
    if (content.response(response) == null) return false;
    return coreLostRelevance(content, state, response, recheck: recheck);
  }

  void _changed() {
    _state = null;
    _recheck = null;
    _questions.clear();
    _solutions.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    live.removeListener(_changed);
    super.dispose();
  }
}

/// The track of a decision, for its colour (§9.2).
String? decisionTrack(AnalysisItem decision, AnalysisContent content) {
  final track = decision.detail['track'];
  if (track is String) return track;
  return content.response('${decision.detail['response']}')?.track;
}

/// Whether [item] means the same in [content] (D4): its question,
/// answers or solution exist there. Used to send parked registrations
/// again under the match's locked version.
bool meansTheSameIn(AnalysisContent content, AnalysisItem item) {
  switch (item.kind) {
    case LiveKind.answer:
      final question = content.question(item.definitionKey ?? '');
      if (question == null) return false;
      return answerValues(item).every((v) => question.answer(v) != null);
    case LiveKind.decision:
      final response = '${item.detail['response']}';
      return response == ownResponse || content.response(response) != null;
    case LiveKind.evaluation:
      return true;
    default:
      return false;
  }
}

/// Unawaited on purpose: a tap never waits for the network.
void fireAndForget(Future<void> future) => unawaited(future);

/// Whether [analysis] was begun with the old method (§14): an item names
/// a content version without the core's checksum (`key@version#sum`).
/// Such a match keeps its version and its view; a new one gets the core.
bool analysedWithOldMethod(MatchAnalysis analysis) {
  for (final item in analysis.items.values) {
    final content = item.detail['content'];
    if (content is String && content.isNotEmpty && !content.contains('#')) {
      return true;
    }
  }
  return false;
}
