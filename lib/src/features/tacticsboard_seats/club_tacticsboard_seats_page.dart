import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/tacticsboard_seat_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/tacticsboard_seats/tacticsboard_seats.dart';

/// Klubb → Tacticsboard för lagen: the club admin chooses which teams have a
/// seat (decision package 14, PRD-06).
class ClubTacticsboardSeatsPage extends StatefulWidget {
  const ClubTacticsboardSeatsPage({
    super.key,
    required this.clubId,
    required this.services,
  });
  final String clubId;
  final ClubTacticsboardSeatServices services;

  @override
  State<ClubTacticsboardSeatsPage> createState() =>
      _ClubTacticsboardSeatsPageState();
}

class _ClubTacticsboardSeatsPageState extends State<ClubTacticsboardSeatsPage> {
  late Future<TacticsboardSeats> _seats = widget.services
      .getClubTacticsboardSeats(widget.clubId);
  String? _saving;

  Future<void> _set(TacticsboardSeatTeam team, bool hasSeat) async {
    final strings = TacticsboardSeatStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = team.teamId);
    try {
      final next = await widget.services.setTeamTacticsboardSeat(
        teamId: team.teamId,
        hasSeat: hasSeat,
      );
      if (mounted) setState(() => _seats = Future.value(next));
    } catch (error) {
      final code = tacticsboardSeatRefusal(error);
      if (code == null) AppErrors.caught('club_tacticsboard_seats.set', error);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            code == 'no_free_seat' ? strings.noFreeSeat : strings.saveFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = TacticsboardSeatStrings.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.title)),
      body: FutureBuilder<TacticsboardSeats>(
        future: _seats,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            AppErrors.caught('club_tacticsboard_seats.load', snapshot.error!);
            return Center(child: Text(strings.loadFailed));
          }
          final seats = snapshot.requireData;
          return ListView(
            key: const ValueKey('club-tacticsboard-seats'),
            padding: const EdgeInsets.all(16),
            children: [
              Text(strings.explained),
              const SizedBox(height: 12),
              Text(
                seats.seats == 0
                    ? strings.noSeats
                    : strings.used(seats.used, seats.seats),
                key: const ValueKey('club-tacticsboard-seats-used'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (seats.teams.isEmpty) Text(strings.noTeams),
              for (final team in seats.teams)
                Card(
                  child: SwitchListTile(
                    key: ValueKey('club-tacticsboard-seat-${team.teamId}'),
                    title: Text(team.name),
                    subtitle: Text(
                      [
                        strings.leaders(team.leaders),
                        if (team.waiting) strings.waiting,
                        if (team.assigned && team.overLimit)
                          strings.overLimit(seats.leaderLimit),
                      ].join('\n'),
                      style: team.assigned && team.overLimit
                          ? TextStyle(color: theme.colorScheme.error)
                          : null,
                    ),
                    value: team.assigned,
                    onChanged:
                        _saving != null ||
                            (!team.assigned && !seats.hasFreeSeat)
                        ? null
                        : (value) => _set(team, value),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
