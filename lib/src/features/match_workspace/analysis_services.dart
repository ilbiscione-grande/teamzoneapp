/// The backend calls for tactical live analysis (api.*_match_analysis_*,
/// migration 20270521090000).
library;

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';

/// The server answered no: the call will never succeed as it is (no right,
/// a bad value, the event read-only). [reason] is the backend's message,
/// e.g. `not_allowed`, `invalid_item`, `read_only`.
class AnalysisRejected implements Exception {
  const AnalysisRejected(this.reason);
  final String reason;

  @override
  String toString() => 'AnalysisRejected($reason)';
}

/// Someone changed the item (or profile) since it was read.
class AnalysisConflict extends AnalysisRejected {
  const AnalysisConflict() : super('stale_revision');
}

abstract interface class MatchAnalysisServices {
  /// Everything, or only what changed since [since] (a previous cursor).
  Future<MatchAnalysis> get(String eventId, {DateTime? since});

  /// Records [item] under the id it was made with; the same id again
  /// returns the saved item.
  Future<AnalysisItem> record(String eventId, AnalysisItem item);
  Future<AnalysisItem> update(
    String itemId,
    int expectedRevision,
    Map<String, dynamic> changes,
  );
  Future<AnalysisItem> voidItem(String itemId);

  /// Returns the profile's new revision.
  Future<int> saveProfile(
    String teamId,
    Map<String, dynamic> profile,
    int expectedRevision,
  );
}

/// Whether [error] is the server's answer (as opposed to no answer at
/// all): a Postgres error code, other than the ones that mean the database
/// or connection was busy or gone.
bool isServerAnswer(PostgrestException error) {
  final code = error.code ?? '';
  if (!RegExp(r'^[0-9A-Z]{5}$').hasMatch(code)) return false;
  const transient = ['08', '40', '53', '57', '58'];
  return !transient.any(code.startsWith);
}

class SupabaseMatchAnalysisServices implements MatchAnalysisServices {
  SupabaseMatchAnalysisServices(this._client);
  final SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, Object?> params) async {
    try {
      return await _client.schema('api').rpc<Object?>(name, params: params);
    } on PostgrestException catch (error) {
      if (error.code == 'PT409' || error.message.contains('stale_revision')) {
        throw const AnalysisConflict();
      }
      if (isServerAnswer(error)) throw AnalysisRejected(error.message);
      rethrow;
    }
  }

  AnalysisItem _item(Object? value) =>
      AnalysisItem.fromJson(Map<String, dynamic>.from(value! as Map));

  @override
  Future<MatchAnalysis> get(String eventId, {DateTime? since}) async {
    final value = await _rpc('get_match_analysis', {
      'p_event_id': eventId,
      'p_since': since?.toUtc().toIso8601String(),
    });
    return MatchAnalysis.fromJson(Map<String, dynamic>.from(value! as Map));
  }

  @override
  Future<AnalysisItem> record(String eventId, AnalysisItem item) async => _item(
    await _rpc('record_match_analysis_item', {
      'p_event_id': eventId,
      'p_item': item.toRecordJson(),
    }),
  );

  @override
  Future<AnalysisItem> update(
    String itemId,
    int expectedRevision,
    Map<String, dynamic> changes,
  ) async => _item(
    await _rpc('update_match_analysis_item', {
      'p_item_id': itemId,
      'p_expected_revision': expectedRevision,
      'p_changes': changes,
    }),
  );

  @override
  Future<AnalysisItem> voidItem(String itemId) async =>
      _item(await _rpc('void_match_analysis_item', {'p_item_id': itemId}));

  @override
  Future<int> saveProfile(
    String teamId,
    Map<String, dynamic> profile,
    int expectedRevision,
  ) async =>
      ((await _rpc('save_team_analysis_profile', {
                'p_team_id': teamId,
                'p_profile': profile,
                'p_expected_revision': expectedRevision,
              }))!
              as num)
          .toInt();
}
