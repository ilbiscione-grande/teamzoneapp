/// What the workspace does (Live Analysis 2.0, step 1d): answers, changes,
/// skips, Problem/Möjlighet, set pieces and Ångra, on top of the match's
/// [AnalysisSync] (outbox first, so nothing waits for the network). The
/// engine runs again after every change.
///
/// Kept on this device only: questions skipped (Hoppa). Ångra undoes this
/// device's own last step in this session.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_branches.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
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

  /// The question on screen: it is not swapped while open (§6), only when
  /// answered, skipped, or the coach asks for something else.
  String? _shown;
  var _pinned = false;

  /// Each match-mode track's group (2026-12-14, svepbara frågor): the
  /// questions in their places, and the one in front of the coach. Kept
  /// so nothing moves under the thumb.
  final _groupIds = <String, List<String>>{};
  final _trackShown = <String, String?>{};
  EngineResult? _result;
  List<SolutionSuggestion>? _all;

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
  /// Fördjupat's tab (2026-12-14): `suggested` or a tactical area.
  String get deepTab => _deepTab;
  var _deepTab = 'suggested';
  set deepTab(String tab) {
    if (tab == _deepTab) return;
    _deepTab = tab;
    notifyListeners();
  }

  bool get answersOpen => _answersOpen;
  var _answersOpen = false;
  set answersOpen(bool open) {
    if (open == _answersOpen) return;
    _answersOpen = open;
    notifyListeners();
  }

  set match(WorkspaceMatch value) {
    _match = value;
    _changed();
  }

  EngineState get state => engineStateFrom(
    analysis,
    skipped: _skipped,
    reopened: reopenedQuestions,
    context: EngineContext(
      period: _match.period,
      minute: _match.minute,
      score: scoreState(_match.us, _match.them),
    ),
  );

  /// The questions worth asking now: what each can add to a tactical
  /// branch moves it up (2026-12-14). A solution that is not sure yet
  /// asks for what it needs (2026-12-13).
  EngineResult get result =>
      _result ??= evaluateEngine(content, state, needs: needs);

  /// What each question can add now (2026-12-14, §3).
  Map<String, QuestionNeed> get needs =>
      _needs ??= questionNeeds(content, state, allSolutions);
  Map<String, QuestionNeed>? _needs;

  /// Every solution over the threshold, the strongest first.
  List<SolutionSuggestion> get allSolutions => _all ??= allSolutionsFor(
    content,
    state,
    experience: {
      for (final entry in summaries.entries) entry.key: entry.value.bonus,
    },
  );

  /// The solutions to suggest now (step 2a), the strongest first.
  List<SolutionSuggestion> get solutions =>
      allSolutions.take(content.maxSolutions).toList();

  /// Matchläge (the default, 2026-12-13) or Fördjupat, on this device.
  bool get matchMode => _matchMode;
  bool _matchMode = true;
  static const _modeKey = 'live2.mode';

  Future<void> setMatchMode(bool on) async {
    if (_matchMode == on) return;
    _matchMode = on;
    _changed();
    try {
      await _store.write(_modeKey, on ? 'match' : 'deep');
    } catch (error) {
      AppErrors.caught('live_workspace.mode', error);
    }
  }

  /// Matchläge's one recommendation: the strongest Rekommenderad, else
  /// the strongest Situationsberoende; never one still to look into. The
  /// one shown stays while it still fits, until the coach answers or taps
  /// (2026-12-13: nothing moves under the thumb).
  SolutionSuggestion? get recommendation {
    bool usable(SolutionSuggestion s) =>
        s.category != SolutionCategory.investigate;
    final kept = allSolutions
        .where((s) => s.response.id == _recommended && usable(s))
        .firstOrNull;
    final pick =
        kept ??
        allSolutions
            .where((s) => s.category == SolutionCategory.recommended)
            .firstOrNull ??
        allSolutions
            .where((s) => s.category == SolutionCategory.situational)
            .firstOrNull;
    _recommended = pick?.response.id;
    return pick;
  }

  String? _recommended;

  /// Each track's group of questions (2026-12-14): one shown, the rest
  /// a swipe away, answered ones kept to look at and correct.
  Map<String, TrackGroup> get trackGroups {
    final answered = state.answers.keys.toSet();
    final groups = <String, TrackGroup>{};
    for (final track in tracks) {
      final group = groupTrack(
        content,
        result.suggestions,
        track,
        before: _groupIds[track] ?? const [],
        current: _trackShown[track],
        answered: answered,
      );
      _groupIds[track] = group.ids;
      _trackShown[track] = group.current;
      groups[track] = group;
    }
    return groups;
  }

  /// The match mode's questions to ask: at most one per track, the one
  /// in front of the coach.
  Map<String, QuestionSuggestion> get trackQuestions => {
    for (final entry in trackGroups.entries)
      if (entry.value.shown != null) entry.key: entry.value.shown!,
  };

  /// A swipe (or an arrow) in [track]: another question in front,
  /// nothing answered.
  void moveInTrack(String track, int delta) {
    final group = trackGroups[track];
    if (group == null) return;
    final to = moveInGroup(group, delta);
    if (to == group.current) return;
    _trackShown[track] = to;
    _changed();
  }

  /// Earlier similar situations per solution (step 3c).
  Map<String, ExperienceSummary> get summaries => _summaries ??=
      summarizeExperiences(content, currentFactors(content, analysis), _bank);

  /// The team's experiences as last read (or kept on the device).
  List<Experience> get bank => _bank;

  Map<String, AnalysisItem> get answers => currentAnswerItems(analysis);
  List<AnalysisItem> get flags => openFlags(analysis);

  /// The question to ask now (Fördjupat), or null when nothing is worth
  /// asking now. No quota per block since 2026-12-13.
  ContentQuestion? get current {
    final shown = _shown == null ? null : content.question(_shown!);
    // Put there by the coach (an area tab, the list ahead): it stays,
    // answered or not, so an answer can be looked at and corrected.
    if (shown != null && _pinned) return shown;
    if (shown != null &&
        (!answers.containsKey(shown.id) ||
            reopenedQuestions.contains(shown.id)) &&
        !_skipped.contains(shown.id)) {
      return shown;
    }
    _pinned = false;
    final next = result.next?.question;
    _shown = next?.id;
    return next;
  }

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
    _pinned = true;
    if (_skipped.remove(question.id)) unawaited(_saveSkipped());
    _changed();
  }

  /// [values] as the answer to [question]; a change replaces the answer
  /// before (kept in the history). The same answer again changes nothing,
  /// unless the question was asked again (to verify, "Ser du det igen?",
  /// after half-time, Fråga igen): then it confirms it (2026-12-14: only
  /// then – a second tap is not a second sighting).
  ///
  /// A different answer is a correction (the earlier one was wrong),
  /// unless the question was asked again because the opponent changed –
  /// De har ändrat sig or half-time: then it is a change. No dialog: the
  /// way the coach got there says which (2026-12-14).
  Future<void> answer(ContentQuestion question, Set<String> values) async {
    if (!canEdit || !validAnswer(question, values)) return;
    final previous = answers[question.id];
    final ask = result.suggestions
        .where((s) => s.question.id == question.id)
        .firstOrNull
        ?.ask;
    final askedAgain = ask != null && ask != QuestionAsk.first;
    final same = previous != null && setEquals(answerValues(previous), values);
    if (same && !askedAgain) return;
    // Answered in front of the coach: the track moves on to its best
    // open question.
    for (final entry in _trackShown.entries.toList()) {
      if (entry.value == question.id) _trackShown[entry.key] = null;
    }
    _recommended = null;
    final item = records.answer(
      question,
      values,
      time: _clock(),
      previous: previous,
      again: askedAgain,
      revision: previous == null || same
          ? null
          : ask == QuestionAsk.reopened || ask == QuestionAsk.halftime
          ? 'change'
          : 'correction',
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

  /// The coach's chosen situation in force (2026-12-14), with its flag:
  /// one at a time.
  ({ContentSituation situation, AnalysisItem flag})? get focus {
    for (final flag in flags.reversed) {
      final id = flag.detail['situation'];
      final situation = id is String ? content.situation(id) : null;
      if (situation != null) return (situation: situation, flag: flag);
    }
    return null;
  }

  /// Problem or Möjlighet as a concrete situation (2026-12-14): its
  /// questions and solutions go first – a priority, not a lock. Choosing
  /// another ends the one before (kept in the history).
  Future<void> chooseSituation(ContentSituation situation) async {
    if (!canEdit) return;
    final area =
        content.areas.where((a) => a.id == situation.area).firstOrNull ??
        content.areas.firstOrNull;
    if (area == null) return;
    final before = [
      for (final flag in flags)
        if (flag.detail['situation'] != null) flag,
    ];
    _shown = null;
    _trackShown.clear();
    await _record(
      records.flag(situation.type, area, time: _clock(), situation: situation),
    );
    for (final flag in before) {
      await sync.update(flag, {'status': 'resolved'});
    }
  }

  /// Avsluta: the chosen situation is dealt with; the ordinary guided
  /// analysis takes over.
  Future<void> endFocus() async {
    final current = focus;
    if (current == null) return;
    await resolve(current.flag);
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

  /// The tactical core's view (T3) records through here: the same
  /// outbox, sync and Ångra as everything else.
  Future<void> recordItem(AnalysisItem item) => _record(item);

  /// The match time now, as every registration takes it.
  AnalysisTime now() => _clock();

  /// Tells listeners that the device's own view changed (T3).
  void refresh() => _changed();

  Future<void> _loadSkipped() async {
    try {
      _matchMode = await _store.read(_modeKey) != 'deep';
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

  /// Area → when it was reopened: by any leader (a shared `change`
  /// flag, 2026-12-13), or on this device before that.
  Map<String, DateTime> get _reopenedAreas {
    final shared = changedAreas(analysis);
    if (_reopened.isEmpty) return shared;
    return {
      ..._reopened,
      for (final entry in shared.entries)
        if (_reopened[entry.key] case final DateTime local
            when local.isAfter(entry.value))
          entry.key: local
        else
          entry.key: entry.value,
    };
  }

  /// Answered questions to ask again: in a reopened area, answered before
  /// it was reopened.
  Set<String> get reopenedQuestions {
    final areas = _reopenedAreas;
    if (areas.isEmpty) return const {};
    return {
      for (final entry in answers.entries)
        if (areas[content.question(entry.key)?.area] case final DateTime at
            when entry.value.recordedAt.isBefore(at))
          entry.key,
    };
  }

  /// When [area] was reopened, if it was.
  DateTime? reopenedAt(String area) => _reopenedAreas[area];

  /// The opponent changed in [area] (second half, a substitution, a new
  /// shape): its questions are asked again, one at a time, on every
  /// leader's device. The answers stand until answered again, so nothing
  /// starts over; the history keeps both.
  Future<void> reopen(ContentArea area) async {
    if (!canEdit) return;
    final item = records.flag(changeFlag, area, time: _clock());
    _reopened[area.id] = item.recordedAt;
    unawaited(_record(item));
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
    _all = null;
    _needs = null;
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
