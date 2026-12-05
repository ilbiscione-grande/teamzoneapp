import 'package:supabase_flutter/supabase_flutter.dart';

/// Tacticsboard's team seats (decision package 14, PRD-06): the club has a
/// number of seats, and every active leader in a team with a seat has
/// Tacticsboard. The server decides; this only shows and changes the seats.

/// Klubb: the club admin gives teams a seat or takes it away.
abstract interface class ClubTacticsboardSeatServices {
  Future<TacticsboardSeats> getClubTacticsboardSeats(String clubId);
  Future<TacticsboardSeats> setTeamTacticsboardSeat({
    required String teamId,
    required bool hasSeat,
  });
}

/// TeamZone support: how many seats a club has, and every club with seats.
abstract interface class SupportTacticsboardSeatServices {
  Future<TacticsboardSeats> getClubTacticsboardSeats(String clubId);
  Future<TacticsboardSeats> setClubTacticsboardSeats({
    required String clubId,
    required int seats,
    required String reason,
  });
  Future<List<TacticsboardSeatClub>> listTacticsboardSeatClubs();
}

int _int(Object? value) => value is num ? value.toInt() : 0;

class TacticsboardSeatTeam {
  const TacticsboardSeatTeam({
    required this.teamId,
    required this.name,
    required this.assigned,
    required this.active,
    required this.leaders,
    required this.overLimit,
  });

  factory TacticsboardSeatTeam.fromJson(Map<String, dynamic> json) =>
      TacticsboardSeatTeam(
        teamId: json['team_id'] as String,
        name: json['name'] as String? ?? '',
        assigned: json['assigned'] == true,
        active: json['active'] == true,
        leaders: _int(json['leaders']),
        overLimit: json['over_limit'] == true,
      );

  final String teamId;
  final String name;

  /// The club gave the team a seat.
  final bool assigned;

  /// The seat counts: the club has enough seats for it.
  final bool active;
  final int leaders;
  final bool overLimit;

  /// Given a seat, but the club has fewer seats than seated teams.
  bool get waiting => assigned && !active;
}

class TacticsboardSeats {
  const TacticsboardSeats({
    required this.clubId,
    required this.seats,
    required this.supportSeats,
    required this.leaderLimit,
    required this.teams,
  });

  factory TacticsboardSeats.fromJson(Map<String, dynamic> json) =>
      TacticsboardSeats(
        clubId: json['club_id'] as String? ?? '',
        seats: _int(json['seats']),
        supportSeats: _int(json['support_seats']),
        leaderLimit: _int(json['leader_limit']),
        teams: [
          for (final row
              in (json['teams'] as List? ?? const [])
                  .whereType<Map<String, dynamic>>())
            TacticsboardSeatTeam.fromJson(row),
        ],
      );

  final String clubId;
  final int seats;
  final int supportSeats;
  final int leaderLimit;
  final List<TacticsboardSeatTeam> teams;

  int get used => teams.where((team) => team.assigned && team.active).length;
  int get assigned => teams.where((team) => team.assigned).length;
  bool get hasFreeSeat => assigned < seats;
}

/// A club in support's list: its seats and the teams above the leader limit.
class TacticsboardSeatClub {
  const TacticsboardSeatClub({
    required this.clubId,
    required this.clubName,
    required this.seats,
    required this.used,
    required this.waiting,
    required this.overLimit,
  });

  factory TacticsboardSeatClub.fromJson(Map<String, dynamic> json) =>
      TacticsboardSeatClub(
        clubId: json['club_id'] as String,
        clubName: json['club_name'] as String? ?? '',
        seats: _int(json['seats']),
        used: _int(json['used']),
        waiting: _int(json['waiting']),
        overLimit: [
          for (final row
              in (json['over_limit'] as List? ?? const [])
                  .whereType<Map<String, dynamic>>())
            (name: row['name'] as String? ?? '', leaders: _int(row['leaders'])),
        ],
      );

  final String clubId;
  final String clubName;
  final int seats;
  final int used;
  final int waiting;
  final List<({String name, int leaders})> overLimit;
}

/// The server's refusal code, or null for any other error.
String? tacticsboardSeatRefusal(Object error) {
  final text = error.toString();
  for (final code in const [
    'no_free_seat',
    'reason_required',
    'invalid_seat_count',
  ]) {
    if (text.contains(code)) return code;
  }
  return null;
}

TacticsboardSeats _seats(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Invalid Tacticsboard seats.');
  }
  return TacticsboardSeats.fromJson(value);
}

const _timeout = Duration(seconds: 15);

Future<TacticsboardSeats> fetchClubTacticsboardSeats(
  SupabaseClient client,
  String clubId,
) async => _seats(
  await client
      .schema('api')
      .rpc<Object?>(
        'get_club_tacticsboard_seats',
        params: {'target_club_id': clubId},
      )
      .timeout(_timeout),
);

Future<TacticsboardSeats> sendTeamTacticsboardSeat(
  SupabaseClient client, {
  required String teamId,
  required bool hasSeat,
}) async => _seats(
  await client
      .schema('api')
      .rpc<Object?>(
        'set_team_tacticsboard_seat',
        params: {'target_team_id': teamId, 'has_seat': hasSeat},
      )
      .timeout(_timeout),
);

Future<TacticsboardSeats> sendSupportTacticsboardSeats(
  SupabaseClient client, {
  required String clubId,
  required int seats,
  required String reason,
}) async => _seats(
  await client
      .schema('api')
      .rpc<Object?>(
        'support_set_tacticsboard_seats',
        params: {
          'target_club_id': clubId,
          'seat_count': seats,
          'reason': reason,
        },
      )
      .timeout(_timeout),
);

Future<List<TacticsboardSeatClub>> fetchTacticsboardSeatClubs(
  SupabaseClient client,
) async {
  final value = await client
      .schema('api')
      .rpc<Object?>('support_list_tacticsboard_seats')
      .timeout(_timeout);
  if (value is! List) {
    throw const FormatException('Invalid Tacticsboard seat clubs.');
  }
  return value
      .whereType<Map<String, dynamic>>()
      .map(TacticsboardSeatClub.fromJson)
      .toList(growable: false);
}
