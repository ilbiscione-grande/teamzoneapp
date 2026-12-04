part of '../../app/teamzone_app.dart';

/// Spelarutveckling (decision package 14, PRD-02; IDP until 2026-12-04) as
/// its own app: the team's players with their talks and attributes. Each
/// player opens Samtal, Egenskaper and Enkäter, the same views as on the
/// player's profile. Only for leaders with Känsliga spelaruppgifter
/// (player.sensitive); a leader never sees their own child here. Individual
/// goals and self-rating come later.
abstract final class _PlayerDevelopmentModule {
  static const _key = 'module.player_development';

  static Future<void> open(
    BuildContext context, {
    required TeamZoneContext team,
  }) => _ModuleShell.open(
    context,
    _ModuleShell(
      title: 'Spelarutveckling',
      subtitle: team.teamName,
      icon: Icons.trending_up,
      seed: _ModuleShell.seeds[_key]!,
      sections: [
        _ModuleSection(
          label: 'Spelare',
          icon: Icons.groups_outlined,
          selectedIcon: Icons.groups,
          builder: (_) => _PlayerDevelopmentPlayers(team: team),
        ),
      ],
    ),
  );
}

String _pdText(BuildContext context, String swedish, String english) =>
    AppStrings.of(context).isSwedish ? swedish : english;

/// Spelare: each player with how many talks, the last one, and the ticked
/// strengths and areas to develop.
class _PlayerDevelopmentPlayers extends StatefulWidget {
  const _PlayerDevelopmentPlayers({required this.team});
  final TeamZoneContext team;

  @override
  State<_PlayerDevelopmentPlayers> createState() =>
      _PlayerDevelopmentPlayersState();
}

class _PlayerDevelopmentPlayersState extends State<_PlayerDevelopmentPlayers> {
  late Future<PlayerDevelopmentOverview> _load = _read();

  Future<PlayerDevelopmentOverview> _read() =>
      PlayerDevelopmentFeature.services.overview(widget.team.teamId!);

  Future<void> _refresh() async {
    final next = _read();
    setState(() => _load = next);
    await next.then((_) {}, onError: (_) {});
  }

  Future<void> _openPlayer(PlayerDevelopmentEntry player) async {
    await _ModuleScope.push<void>(
      context,
      (_) => _PlayerDevelopmentPage(team: widget.team, player: player),
      seed: _ModuleShell.seeds[_PlayerDevelopmentModule._key],
    );
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return FutureBuilder<PlayerDevelopmentOverview>(
      future: _load,
      builder: (context, snapshot) {
        final Widget body;
        if (snapshot.hasError) {
          final hidden =
              snapshot.error is PostgrestException &&
              (snapshot.error! as PostgrestException).message.contains(
                'not_found',
              );
          if (!hidden) {
            AppErrors.caught('player_development.overview', snapshot.error!);
          }
          body = Text(
            hidden
                ? _pdText(
                    context,
                    'Spelarutveckling visas för lagets ledare med rätten Känsliga spelaruppgifter. Huvudtränaren eller klubbens administratör kan ge den under Ledare → Behörigheter.',
                    'Player development shows for the team\'s leaders with the right Sensitive player details. The head coach or the club admin can give it under Leaders → Permissions.',
                  )
                : _pdText(
                    context,
                    'Spelarna kunde inte läsas. Dra nedåt för att försöka igen.',
                    'The players could not be read. Pull down to try again.',
                  ),
            style: muted,
          );
        } else if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        } else if (snapshot.data!.players.isEmpty) {
          body = Text(
            _pdText(
              context,
              'Laget har inga spelare att visa här.',
              'The team has no players to show here.',
            ),
            style: muted,
          );
        } else {
          final overview = snapshot.data!;
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _pdText(
                  context,
                  'Spelarsamtal och egenskaper per spelare. Spelarna och vårdnadshavarna ser inte det här, och ingen ledare ser sitt eget barn.',
                  'Talks and attributes per player. Players and guardians do not see this, and no leader sees their own child.',
                ),
                style: muted,
              ),
              if (!overview.canEdit)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _pdText(
                      context,
                      'Klubbens paket har upphört: allt går att läsa men inte ändra.',
                      'The club\'s package has ended: everything can be read but not changed.',
                    ),
                    style: muted,
                  ),
                ),
              const SizedBox(height: 8),
              for (final player in overview.players)
                ListTile(
                  key: Key('player-development-${player.personId}'),
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Text(
                      player.name.isEmpty ? '?' : player.name.characters.first,
                    ),
                  ),
                  title: Text(player.name),
                  subtitle: Text(_summary(context, player)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openPlayer(player),
                ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [body],
          ),
        );
      },
    );
  }

  static String _summary(BuildContext context, PlayerDevelopmentEntry player) {
    final swedish = AppStrings.of(context).isSwedish;
    final talks = switch (player.talks) {
      0 => swedish ? 'Inga samtal' : 'No talks',
      1 => swedish ? '1 samtal' : '1 talk',
      final n => swedish ? '$n samtal' : '$n talks',
    };
    return [
      if (player.lastTalk case final last?)
        '$talks, ${swedish ? 'senast' : 'last'} ${_surveyDate(last)}'
      else
        talks,
      if (player.strengths + player.development > 0)
        swedish
            ? '${player.strengths} styrkor, ${player.development} att utveckla'
            : '${player.strengths} strengths, ${player.development} to develop',
    ].join(' · ');
  }
}

/// One player in Spelarutveckling: Samtal, Egenskaper and Enkäter.
class _PlayerDevelopmentPage extends StatelessWidget {
  const _PlayerDevelopmentPage({required this.team, required this.player});
  final TeamZoneContext team;
  final PlayerDevelopmentEntry player;

  @override
  Widget build(BuildContext context) {
    final teamId = team.teamId!;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(player.name),
          bottom: TabBar(
            tabs: [
              Tab(text: _pdText(context, 'Samtal', 'Talks')),
              Tab(text: _pdText(context, 'Egenskaper', 'Attributes')),
              Tab(text: _pdText(context, 'Enkäter', 'Surveys')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            PlayerTalksView(
              teamId: teamId,
              personId: player.personId,
              answerView: _surveyTalkAnswers,
            ),
            _PlayerAttributesView(
              clubId: team.clubId,
              teamId: teamId,
              personId: player.personId,
            ),
            _PlayerSurveyAnswersView(teamId: teamId, personId: player.personId),
          ],
        ),
      ),
    );
  }
}
