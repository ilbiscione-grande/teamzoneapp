/// Spelarutveckling (module.player_development, decision package 14,
/// PRD-02): the team's players with their talks and attributes, for the
/// leaders with Känsliga spelaruppgifter (player.sensitive). The server
/// leaves out the leader themself and their own child.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

/// One player in the overview.
class PlayerDevelopmentEntry {
  const PlayerDevelopmentEntry({
    required this.personId,
    required this.name,
    this.talks = 0,
    this.lastTalk,
    this.strengths = 0,
    this.development = 0,
  });
  factory PlayerDevelopmentEntry.fromJson(Map<String, dynamic> json) =>
      PlayerDevelopmentEntry(
        personId: json['person_id'] as String,
        name: json['name'] as String? ?? '',
        talks: (json['talks'] as num?)?.toInt() ?? 0,
        lastTalk: DateTime.tryParse(json['last_talk'] as String? ?? ''),
        strengths: (json['strengths'] as num?)?.toInt() ?? 0,
        development: (json['development'] as num?)?.toInt() ?? 0,
      );
  final String personId, name;
  final int talks, strengths, development;
  final DateTime? lastTalk;
}

class PlayerDevelopmentOverview {
  const PlayerDevelopmentOverview({
    this.players = const [],
    this.canEdit = false,
  });
  factory PlayerDevelopmentOverview.fromJson(Map<String, dynamic> json) =>
      PlayerDevelopmentOverview(
        canEdit: json['can_edit'] == true,
        players: [
          for (final item in json['players'] as List? ?? const [])
            PlayerDevelopmentEntry.fromJson(item as Map<String, dynamic>),
        ],
      );
  final List<PlayerDevelopmentEntry> players;

  /// False when the club's package has ended: read, not change.
  final bool canEdit;
}

abstract interface class PlayerDevelopmentServices {
  /// Throws a [PostgrestException] whose message holds `not_found` when the
  /// viewer may not see the players' sensitive details.
  Future<PlayerDevelopmentOverview> overview(String teamId);
}

class UnconfiguredPlayerDevelopmentServices
    implements PlayerDevelopmentServices {
  const UnconfiguredPlayerDevelopmentServices();
  @override
  Future<PlayerDevelopmentOverview> overview(String teamId) =>
      Future.error(StateError('Supabase is not configured.'));
}

class SupabasePlayerDevelopmentServices implements PlayerDevelopmentServices {
  SupabasePlayerDevelopmentServices(this._client);
  final SupabaseClient _client;

  @override
  Future<PlayerDevelopmentOverview> overview(String teamId) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'get_player_development_overview',
          params: {'target_team_id': teamId},
        )
        .timeout(const Duration(seconds: 15));
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid player development overview.');
    }
    return PlayerDevelopmentOverview.fromJson(value);
  }
}

/// The services the module uses, set when Supabase starts.
abstract final class PlayerDevelopmentFeature {
  static PlayerDevelopmentServices services =
      const UnconfiguredPlayerDevelopmentServices();

  static void configure(SupabaseClient client) =>
      services = SupabasePlayerDevelopmentServices(client);
}
