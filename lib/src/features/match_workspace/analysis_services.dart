/// The backend calls for tactical live analysis (api.*_match_analysis_*,
/// migration 20270521090000).
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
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

/// Services that offer tactical live analysis. Optional, so the many
/// stand-ins for the calendar's services need not know about it.
abstract interface class MatchAnalysisProvider {
  MatchAnalysisServices get matchAnalysis;
}

/// The analysis services behind [services], or null where there are none.
MatchAnalysisServices? matchAnalysisOf(Object services) =>
    services is MatchAnalysisProvider ? services.matchAnalysis : null;

abstract interface class MatchAnalysisServices {
  /// Everything, or only what changed since [since] (a previous cursor).
  Future<MatchAnalysis> get(String eventId, {DateTime? since});

  /// A signal each time the match's analysis changed on the server (the
  /// private topic `match:analysis:<event>`, readable only with the analysis
  /// right), and once when (re)connected, since a reconnect may have
  /// missed some. Read what changed with [get] and a cursor.
  Stream<void> watch(String eventId);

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

  /// Saves one of the club's responses (club admins): a new one with
  /// revision 0. Returns it as saved, with its new revision.
  Future<Map<String, dynamic>> saveClubResponse(
    String clubId,
    String id,
    Map<String, dynamic> response,
    int expectedRevision,
  );

  /// Takes a response out of the club's bank (it is kept, archived).
  Future<void> archiveClubResponse(String id);
}

/// The team's principles in Säsongsplanering (step 3d): id, phase area and
/// title of today's season. Optional, as the stand-ins need not offer it;
/// empty where the team has none or the reader may not see them.
abstract interface class TeamPrincipleSource {
  Future<List<({String id, String area, String title})>> teamPrinciples(
    String teamId,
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

class SupabaseMatchAnalysisServices
    implements MatchAnalysisServices, TeamPrincipleSource {
  SupabaseMatchAnalysisServices(this._client);
  final SupabaseClient _client;

  @override
  Future<List<({String id, String area, String title})>> teamPrinciples(
    String teamId,
  ) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'get_team_development',
          params: {'target_team_id': teamId, 'target_plan_id': null},
        );
    final plan = value is Map ? value['plan'] : null;
    return [
      if (plan is Map)
        for (final row in (plan['principles'] as List? ?? const []))
          if (row is Map && row['id'] is String)
            (
              id: row['id'] as String,
              area: '${row['area'] ?? ''}',
              title: '${row['title'] ?? ''}',
            ),
    ];
  }

  Future<Object?> _rpc(String name, Map<String, Object?> params) async {
    try {
      return await _client.schema('api').rpc<Object?>(name, params: params);
    } on PostgrestException catch (error) {
      // The match is analysed with another content version on another
      // device (20270611090000): its own reason, not a stale revision.
      if (error.message.contains('content_version_conflict')) {
        throw const AnalysisRejected('content_version_conflict');
      }
      if (error.code == 'PT409' || error.message.contains('stale_revision')) {
        throw const AnalysisConflict();
      }
      if (isServerAnswer(error)) throw AnalysisRejected(error.message);
      rethrow;
    }
  }

  /// One stream per match, however many views listen (Analys in Live,
  /// Taktisk analys in Efteranalys): two joins to one topic from one client
  /// make the server close the first (as found with event:live 2026-12-05).
  final _watches = <String, Stream<void>>{};

  @override
  Stream<void> watch(String eventId) =>
      _watches.putIfAbsent(eventId, () => _watch(eventId));

  Stream<void> _watch(String eventId) {
    RealtimeChannel? channel;
    late final StreamController<void> controller;
    controller = StreamController<void>.broadcast(
      onListen: () async {
        try {
          await _client.realtime.setAuth(
            _client.auth.currentSession?.accessToken,
          );
          if (controller.isClosed) return;
          channel = _client.channel(
            'match:analysis:$eventId',
            opts: const RealtimeChannelConfig(private: true),
          );
          channel!
              .onBroadcast(
                event: 'invalidate',
                callback: (_) {
                  if (!controller.isClosed) controller.add(null);
                },
              )
              .subscribe((status, _) {
                if (status == RealtimeSubscribeStatus.subscribed &&
                    !controller.isClosed) {
                  controller.add(null);
                }
              });
        } catch (error) {
          // Realtime only saves reads; refreshing still works without it.
          AppErrors.caught('analysis_services.watch', error);
        }
      },
      onCancel: () async {
        final current = channel;
        channel = null;
        if (current != null) await _client.removeChannel(current);
      },
    );
    return controller.stream;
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

  @override
  Future<Map<String, dynamic>> saveClubResponse(
    String clubId,
    String id,
    Map<String, dynamic> response,
    int expectedRevision,
  ) async => Map<String, dynamic>.from(
    (await _rpc('save_club_analysis_response', {
          'p_club_id': clubId,
          'p_id': id,
          'p_response': response,
          'p_expected_revision': expectedRevision,
        }))!
        as Map,
  );

  @override
  Future<void> archiveClubResponse(String id) async {
    await _rpc('archive_club_analysis_response', {'p_id': id});
  }
}
