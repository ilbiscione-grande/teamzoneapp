/// The tactical experience bank from the device (Live Analysis 2.0, step
/// 3b): what a deep evaluation adds to the bank, saved through
/// `api.save_tactical_experience` once the evaluation is on the server.
///
/// The server takes the match, the moment, the solution, the answers and
/// the evaluation from the registrations themselves; the device adds only
/// what needs the content package: the tactical factors the answers point
/// to, which effects were negative, and the expected effect. Saving needs
/// the network: until it succeeds the experience waits in a small queue
/// on the device, and saving again for the same decision updates it.
library;

import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

abstract interface class TacticalExperienceSource {
  Future<Map<String, dynamic>> save(
    String decisionId,
    String evaluationId,
    Map<String, dynamic> extra,
  );

  /// The team's experiences, newest first (read for ranking in step 3c).
  Future<List<Map<String, dynamic>>> list(
    String teamId, {
    List<String>? responses,
  });
}

class SupabaseTacticalExperienceSource implements TacticalExperienceSource {
  const SupabaseTacticalExperienceSource(this._client);
  final SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, Object?> params) async {
    try {
      return await _client.schema('api').rpc<Object?>(name, params: params);
    } on PostgrestException catch (error) {
      if (isServerAnswer(error)) throw AnalysisRejected(error.message);
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> save(
    String decisionId,
    String evaluationId,
    Map<String, dynamic> extra,
  ) async {
    final value = await _rpc('save_tactical_experience', {
      'p_decision_item_id': decisionId,
      'p_evaluation_item_id': evaluationId,
      'p_extra': extra,
    });
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  @override
  Future<List<Map<String, dynamic>>> list(
    String teamId, {
    List<String>? responses,
  }) async {
    final value = await _rpc('list_tactical_experiences', {
      'p_team_id': teamId,
      'p_response_keys': responses,
    });
    return [
      for (final row in value is List ? value : const [])
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }
}

class _NoExperienceSource implements TacticalExperienceSource {
  const _NoExperienceSource();

  @override
  Future<Map<String, dynamic>> save(
    String decisionId,
    String evaluationId,
    Map<String, dynamic> extra,
  ) => Future.error(StateError('No backend'));

  @override
  Future<List<Map<String, dynamic>>> list(
    String teamId, {
    List<String>? responses,
  }) async => const [];
}

abstract final class TacticalExperienceFeature {
  static TacticalExperienceSource source = const _NoExperienceSource();

  static void configure(SupabaseClient client) =>
      source = SupabaseTacticalExperienceSource(client);
}

/// What the device adds to the experience of [decision] evaluated in
/// [evaluation]: the factors of the match's current answers and of the
/// solution, the negative effects seen, and the expected effect.
Map<String, dynamic> experienceExtra(
  AnalysisContent content,
  MatchAnalysis analysis,
  AnalysisItem decision,
  AnalysisItem evaluation,
) {
  final response = content.response('${decision.detail['response']}');
  final factors = <String>{...?response?.factors};
  for (final entry in currentAnswerItems(analysis).entries) {
    final question = content.question(entry.key);
    if (question == null) continue;
    final values = answerValues(entry.value);
    for (final answer in question.allAnswers) {
      if (values.contains(answer.id)) factors.addAll(answer.factors);
    }
  }
  final seen = {
    for (final effect in evaluation.detail['effects'] as List? ?? const [])
      if (effect is String) effect,
  };
  return {
    'factors': (factors.toList()..sort()).take(100).toList(),
    'side_effects': [
      for (final effect in response?.evaluate ?? const <ContentEffect>[])
        if (effect.sign == 'negative' && seen.contains(effect.id)) effect.id,
    ],
    'expected_effect': ?response?.effect?.of(swedish: true),
    'content_version': content.versionKey,
  };
}

/// Experiences waiting to be saved, per match, on this device.
class ExperienceQueue {
  ExperienceQueue({
    required this.eventId,
    required this.source,
    this.store = const SharedPreferencesAnalysisStore(),
  });

  final String eventId;
  final TacticalExperienceSource source;
  final AnalysisLocalStore store;

  String get _key => 'live2.experiences.$eventId';
  List<Map<String, dynamic>>? _entries;
  bool _busy = false;

  /// How many wait (after the first load).
  int get waiting => _entries?.length ?? 0;

  Future<List<Map<String, dynamic>>> _load() async {
    if (_entries != null) return _entries!;
    try {
      final text = await store.read(_key);
      _entries = [
        for (final entry in text == null ? const [] : jsonDecode(text) as List)
          if (entry is Map) Map<String, dynamic>.from(entry),
      ];
    } catch (error) {
      AppErrors.caught('live_experiences.load', error);
      _entries = [];
    }
    return _entries!;
  }

  Future<void> _save() async {
    final entries = _entries ?? const [];
    if (entries.isEmpty) {
      await store.remove(_key);
    } else {
      await store.write(_key, jsonEncode(entries));
    }
  }

  /// Waits for [evaluationId] to reach the server; a later one for the same
  /// decision takes its place.
  Future<void> add(
    String decisionId,
    String evaluationId,
    Map<String, dynamic> extra, {
    bool deep = true,
  }) async {
    final entries = await _load();
    // A quick evaluation waits behind a deep one, never instead of it
    // (2026-12-13: the server keeps the deep one too).
    if (!deep &&
        entries.any(
          (entry) => entry['decision'] == decisionId && entry['deep'] != false,
        )) {
      return;
    }
    entries
      ..removeWhere((entry) => entry['decision'] == decisionId)
      ..add({
        'decision': decisionId,
        'evaluation': evaluationId,
        'deep': deep,
        'extra': extra,
      });
    await _save();
  }

  /// No experience waits for [decisionId] any more (its evaluation was
  /// undone).
  Future<void> remove(String decisionId) async {
    final entries = await _load();
    entries.removeWhere((entry) => entry['decision'] == decisionId);
    await _save();
  }

  /// Saves what is [ready] (its evaluation on the server). Stops at the
  /// first failure without an answer (no network); one the server refuses
  /// is dropped and reported. Gives how many were saved.
  Future<int> flush(bool Function(String evaluationId) ready) async {
    if (_busy) return 0;
    _busy = true;
    var saved = 0;
    try {
      final entries = await _load();
      for (final entry in List.of(entries)) {
        final evaluation = '${entry['evaluation']}';
        if (!ready(evaluation)) continue;
        try {
          await source.save(
            '${entry['decision']}',
            evaluation,
            Map<String, dynamic>.from(entry['extra'] as Map? ?? const {}),
          );
          entries.remove(entry);
          saved++;
        } on AnalysisRejected catch (error) {
          AppErrors.caught('live_experiences.rejected', error);
          entries.remove(entry);
        } catch (_) {
          break;
        }
      }
      await _save();
      return saved;
    } finally {
      _busy = false;
    }
  }
}
