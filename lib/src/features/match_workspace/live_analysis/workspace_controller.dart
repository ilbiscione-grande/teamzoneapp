/// What the workspace does (Live Analysis 2.0, step 1d): answers, changes,
/// skips, Problem/Möjlighet, set pieces and Ångra, on top of the match's
/// [AnalysisSync] (outbox first, so nothing waits for the network). The
/// engine runs again after every change.
///
/// Kept on this device only: questions skipped (Hoppa) and the block the
/// coach chose. Ångra undoes this device's own last step in this session.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experience_match.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

part 'workspace_decisions.dart';
part 'workspace_evaluations.dart';
part 'workspace_summaries.dart';

/// Where the match is, from the match clock and the score.
class WorkspaceMatch {
  const WorkspaceMatch({this.period, this.minute, this.us = 0, this.them = 0});
  final int? period, minute;
  final int us, them;
}

/// One step Ångra can take back.
sealed class _Step {
  const _Step();
}

class _Recorded extends _Step {
  const _Recorded(this.id);
  final String id;
}

class _Skipped extends _Step {
  const _Skipped(this.question);
  final String question;
}

class LiveWorkspaceController extends ChangeNotifier {
  LiveWorkspaceController({
    required this.sync,
    required this.content,
    required this._clock,
    this._store = const SharedPreferencesAnalysisStore(),
    LiveRecords? records,
    TacticalExperienceSource? experiences,
  }) : records = records ?? LiveRecords(content),
       _experienceSource = experiences ?? TacticalExperienceFeature.source {
    sync.addListener(_changed);
    unawaited(_loadSkipped());
    unawaited(_flushExperiences());
  }

  final AnalysisSync sync;
  final AnalysisContent content;
  final LiveRecords records;
  final AnalysisTime Function() _clock;
  final AnalysisLocalStore _store;
  final TacticalExperienceSource _experienceSource;

  /// Experiences waiting for the network (step 3b).
  late final experiences = ExperienceQueue(
    eventId: sync.eventId,
    source: _experienceSource,
    store: _store,
  );

  WorkspaceMatch _match = const WorkspaceMatch();
  final _skipped = <String>{};

  /// Area → when the coach said the opponent changed there (step 4a): its
  /// answers from before are asked again. Kept on this device.
  final _reopened = <String, DateTime>{};
  final _steps = <_Step>[];

  /// The block chosen by the coach, and the block the minute gave then: a
  /// choice holds until the minute moves on to another block.
  String? _chosen, _chosenAt;

  /// The question on screen: it is not swapped while open (§6), only when
  /// answered, skipped, or the coach asks for something else.
  String? _shown;

  /// Blocks where the coach asked for more than the package's share.
  final _more = <String>{};
  EngineResult? _result;
  List<SolutionSuggestion>? _solutions;

  /// The team's experiences (step 3c), what they show against the match
  /// now, and whether they have been asked for.
  List<Experience> _bank = const [];
  Map<String, ExperienceSummary>? _summaries;
  bool _bankAsked = false;
  bool _disposed = false;

  String get _skippedKey => 'live2.skipped.${sync.eventId}';
  String get _reopenedKey => 'live2.reopened.${sync.eventId}';

  MatchAnalysis get analysis => sync.analysis;
  bool get canEdit => analysis.canEdit;
  WorkspaceMatch get match => _match;
  Set<String> get skipped => Set.unmodifiable(_skipped);
  bool get canUndo => _steps.isNotEmpty && canEdit;

  /// Whether Matchbilden is open on a phone: kept here, so it stays open
  /// while the list scrolls it away and back.
  bool get answersOpen => _answersOpen;
  var _answersOpen = false;
  set answersOpen(bool open) {
    if (open == _answersOpen) return;
    _answersOpen = open;
    notifyListeners();
  }

  set match(WorkspaceMatch value) {
    _match = value;
    if (_chosen != null && _autoBlock != _chosenAt) _chosen = null;
    _changed();
  }

  String? get _autoBlock => _match.minute == null
      ? content.blocks.firstOrNull?.id
      : blockAt(content, _match.minute!)?.id;

  /// The block the workspace is in.
  String? get block => _chosen ?? _autoBlock;

  void chooseBlock(String id) {
    if (id == block) return;
    _chosen = id;
    _chosenAt = _autoBlock;
    _shown = null;
    _changed();
  }

  EngineState get state => engineStateFrom(
    analysis,
    skipped: _skipped,
    reopened: reopenedQuestions,
    context: EngineContext(
      block: block,
      period: _match.period,
      minute: _match.minute,
      score: scoreState(_match.us, _match.them),
    ),
  );

  EngineResult get result => _result ??= evaluateEngine(content, state);

  /// The solutions to suggest now (step 2a), the strongest first.
  List<SolutionSuggestion> get solutions => _solutions ??= suggestSolutions(
    content,
    state,
    experience: {
      for (final entry in summaries.entries) entry.key: entry.value.bonus,
    },
  );

  /// Earlier similar situations per solution (step 3c).
  Map<String, ExperienceSummary> get summaries => _summaries ??=
      summarizeExperiences(content, currentFactors(content, analysis), _bank);

  /// The team's experiences as last read (or kept on the device).
  List<Experience> get bank => _bank;

  Map<String, AnalysisItem> get answers => currentAnswerItems(analysis);
  List<AnalysisItem> get flags => openFlags(analysis);

  /// The question to ask now, or null when the block has nothing left –
  /// or has had its share (see [shareTaken]).
  ContentQuestion? get current {
    final shown = _shown == null ? null : content.question(_shown!);
    if (shown != null &&
        (!answers.containsKey(shown.id) ||
            reopenedQuestions.contains(shown.id)) &&
        !_skipped.contains(shown.id)) {
      return shown;
    }
    final next = shareTaken
        ? result.suggestions.where(_calledFor).firstOrNull?.question
        : result.next?.question;
    _shown = next?.id;
    return next;
  }

  /// How many questions the block has put forward: answers given in its
  /// minutes (or to its questions, with no clock) and questions skipped.
  int _putForward(String block) {
    String? blockOf(AnalysisItem item) {
      final seconds = item.elapsedSeconds;
      if (seconds != null) return blockAt(content, seconds ~/ 60)?.id;
      return content.question(item.definitionKey ?? '')?.block;
    }

    return answers.values.where((item) => blockOf(item) == block).length +
        _skipped.where((id) => content.question(id)?.block == block).length;
  }

  /// The block has had the package's share of questions
  /// (`suggestions_per_block`, §12: the lever on screen time). Then only
  /// what the coach called for comes forward by itself – questions brought
  /// by a Problem or Möjlighet, and questions asked again – until
  /// [askMore].
  bool get shareTaken {
    final id = block;
    final share = content.suggestionsPerBlock[id];
    return id != null &&
        share != null &&
        !_more.contains(id) &&
        _putForward(id) >= share;
  }

  /// More questions in the block than its share.
  void askMore() {
    final id = block;
    if (id == null) return;
    _more.add(id);
    _shown = null;
    _changed();
  }

  bool _calledFor(QuestionSuggestion suggestion) =>
      reopenedQuestions.contains(suggestion.question.id) ||
      suggestion.rules.any((id) {
        final rule = content.rules.where((rule) => rule.id == id).firstOrNull;
        return rule != null && _mentionsMark(rule.when);
      });

  /// What comes after [current], for a glance ahead.
  List<QuestionSuggestion> upcoming([int count = 3]) {
    final id = current?.id;
    return [
      for (final suggestion in result.suggestions)
        if (suggestion.question.id != id) suggestion,
    ].take(count).toList();
  }

  /// Why [question] is asked, if the engine says.
  List<ContentLabel> why(ContentQuestion question) => [
    for (final suggestion in result.suggestions)
      if (suggestion.question.id == question.id) ...suggestion.why,
  ];

  /// Puts [question] on screen (from the list ahead or Övrigt).
  void show(ContentQuestion question) {
    _shown = question.id;
    if (_skipped.remove(question.id)) unawaited(_saveSkipped());
    _changed();
  }

  /// [values] as the answer to [question]; a change replaces the answer
  /// before (kept in the history). The same answer again changes nothing,
  /// unless the answer was to verify: then it confirms it.
  Future<void> answer(ContentQuestion question, Set<String> values) async {
    if (!canEdit || !validAnswer(question, values)) return;
    final previous = answers[question.id];
    if (previous != null &&
        setEquals(answerValues(previous), values) &&
        result.standing[question.id] != AnswerStanding.stale &&
        !reopenedQuestions.contains(question.id)) {
      return;
    }
    final item = records.answer(
      question,
      values,
      time: _clock(),
      previous: previous,
    );
    if (_skipped.remove(question.id)) unawaited(_saveSkipped());
    if (_shown == question.id) _shown = null;
    await _record(item);
  }

  /// Hoppa: set aside on this device; still in Övrigt.
  void skip(ContentQuestion question) {
    if (!_skipped.add(question.id)) return;
    _steps.add(_Skipped(question.id));
    if (_shown == question.id) _shown = null;
    unawaited(_saveSkipped());
    _changed();
  }

  /// Problem (`problem`) or Möjlighet (`opportunity`) in [area]: what the
  /// engine brings for it comes first, at once.
  Future<void> flag(String type, ContentArea area) async {
    if (!canEdit) return;
    _shown = null;
    await _record(records.flag(type, area, time: _clock()));
  }

  /// A flag dealt with: it stays in the history, resolved.
  Future<void> resolve(AnalysisItem flag) async {
    if (!canEdit) return;
    _shown = null;
    await sync.update(flag, {'status': 'resolved'});
  }

  /// A set piece: what the engine brings for it comes first, at once.
  Future<void> setPiece(SetPieceType type, String side) async {
    if (!canEdit) return;
    _shown = null;
    await _record(records.setPiece(type, side, time: _clock()));
  }

  /// Takes back this device's last step: a registration is voided (an
  /// answer before it is current again), a skip is undone.
  Future<void> undo() async {
    if (!canUndo) return;
    final step = _steps.removeLast();
    switch (step) {
      case _Recorded(:final id):
        final item = analysis.items[id];
        if (item != null && item.isActive) await sync.voidItem(item);
      case _Skipped(:final question):
        _skipped.remove(question);
        _shown = question;
        unawaited(_saveSkipped());
    }
    _changed();
  }

  Future<void> _record(AnalysisItem item) async {
    _steps.add(_Recorded(item.id));
    await sync.record(item);
  }

  Future<void> _loadSkipped() async {
    try {
      final text = await _store.read(_skippedKey);
      if (text != null) {
        _skipped.addAll((jsonDecode(text) as List).whereType<String>());
      }
      final reopened = await _store.read(_reopenedKey);
      if (reopened != null) {
        for (final entry in (jsonDecode(reopened) as Map).entries) {
          final at = DateTime.tryParse('${entry.value}');
          if (at != null) _reopened['${entry.key}'] = at;
        }
      }
    } catch (error) {
      AppErrors.caught('live_workspace.loadSkipped', error);
    }
    _changed();
  }

  /// Answered questions to ask again: in a reopened area, answered before
  /// it was reopened.
  Set<String> get reopenedQuestions {
    if (_reopened.isEmpty) return const {};
    return {
      for (final entry in answers.entries)
        if (_reopened[content.question(entry.key)?.area] case final DateTime at
            when entry.value.recordedAt.isBefore(at))
          entry.key,
    };
  }

  /// When [area] was reopened, if it was.
  DateTime? reopenedAt(String area) => _reopened[area];

  /// The opponent changed in [area] (second half, a substitution, a new
  /// shape): its questions are asked again, one at a time. The answers
  /// stand until answered again, so nothing starts over; the history keeps
  /// both.
  Future<void> reopen(ContentArea area) async {
    if (!canEdit) return;
    _reopened[area.id] = DateTime.now().toUtc();
    final unskipped = [
      for (final id in _skipped)
        if (content.question(id)?.area == area.id) id,
    ];
    _skipped.removeAll(unskipped);
    _shown = null;
    _changed();
    try {
      await _store.write(
        _reopenedKey,
        jsonEncode({
          for (final entry in _reopened.entries)
            entry.key: entry.value.toIso8601String(),
        }),
      );
      if (unskipped.isNotEmpty) await _saveSkipped();
    } catch (error) {
      AppErrors.caught('live_workspace.reopen', error);
    }
  }

  Future<void> _saveSkipped() async {
    try {
      await _store.write(_skippedKey, jsonEncode(_skipped.toList()));
    } catch (error) {
      AppErrors.caught('live_workspace.saveSkipped', error);
    }
  }

  /// Saves the experiences whose evaluation is on the server.
  Future<void> _flushExperiences() async {
    try {
      final saved = await experiences.flush((id) {
        final item = analysis.items[id];
        return !_disposed && item != null && !item.pending && item.isActive;
      });
      if (saved > 0) await _loadBank(fresh: true);
    } catch (error) {
      AppErrors.caught('live_workspace.experiences', error);
    }
  }

  String get _bankKey => 'live2.bank.${analysis.teamId}';

  /// The team's experiences: what the device kept first, then the server's.
  /// [fresh]: only the server (after saving one).
  Future<void> _loadBank({bool fresh = false}) async {
    final teamId = analysis.teamId;
    if (teamId == null) return;
    _bankAsked = true;
    if (!fresh) {
      try {
        final kept = await _store.read(_bankKey);
        if (kept != null) _setBank(jsonDecode(kept) as List);
      } catch (error) {
        AppErrors.caught('live_workspace.bankKept', error);
      }
    }
    try {
      final rows = await _experienceSource.list(teamId);
      _setBank(rows);
      await _store.write(_bankKey, jsonEncode(rows));
    } catch (error) {
      // Offline, or no right to read it: what was kept stands.
      AppErrors.caught('live_workspace.bank', error);
    }
  }

  void _setBank(List<Object?> rows) {
    _bank = [
      for (final row in rows)
        if (row is Map) Experience.fromJson(Map<String, dynamic>.from(row)),
    ];
    _changed();
  }

  void _changed() {
    if (_disposed) return;
    _result = null;
    _solutions = null;
    _summaries = null;
    if (!_bankAsked && analysis.teamId != null) unawaited(_loadBank());
    if (experiences.waiting > 0) unawaited(_flushExperiences());
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    sync.removeListener(_changed);
    super.dispose();
  }
}

bool _mentionsMark(Condition condition) => switch (condition) {
  FlagCondition() || SetPieceCondition() => true,
  AllCondition(:final items) ||
  AnyCondition(:final items) => items.any(_mentionsMark),
  NotCondition() => false,
  _ => false,
};
