part of '../../app/teamzone_app.dart';

// Klubb: the club administrator's work in one place (UX review, lucka 5).
// Before, it was spread over Home, the team switcher, the quick actions,
// Settings → Klubb and the side menu. Everything here opens the same sheets
// and pages as before; nothing new is decided on the server. Permissions are
// listed as they are and not widened (see permissions-review.md).

/// The member register: club admin and Kansli/registeransvarig
/// (club.register.manage, decision package 14, ROL-06).
bool _canHandleRegister(TeamZoneContext context) =>
    context.can('club.admin') || context.can('club.register.manage');

/// Fees are handled by club admin, Kansli and treasurer
/// (club-members-and-fees.md); the treasurer's economy.manage counts only in
/// the club's own context.
bool _canHandleClubFees(TeamZoneContext context) =>
    _canHandleRegister(context) ||
    (context.teamId == null && context.can('economy.manage'));

/// Every club right in decision package 14 (D3). Any of them, held in the
/// club's own context, gives the department Klubben (UI-05).
const _clubCapabilities = {
  'club.admin',
  'club.register.manage',
  'club.teams.read',
  'club.billing.manage',
  'club.referees.manage',
  'club.referees.pay',
  'club.messaging.manage',
  'publication.manage',
  'board.read',
  'board.manage',
  'board.approve',
  'economy.read',
  'economy.manage',
  'economy.post',
  'economy.approve',
  'economy.reverse',
};

/// Klubben opens for everyone with a club role in the active club, whatever
/// team is active (UI-05): the club's own context decides, since a team
/// right such as a team leader's publication.manage is not a club role.
/// A context that itself carries the club's administration (a club context,
/// or a team context with merged club rights) opens it too.
bool _canOpenClub(
  TeamZoneContext context, [
  List<TeamZoneContext> contexts = const [],
]) {
  final club = _clubContextFor(context, contexts);
  if (club != null && club.capabilities.any(_clubCapabilities.contains)) {
    return true;
  }
  return _canHandleClubFees(context) ||
      context.can('board.manage') ||
      context.can('club.teams.read') ||
      _hasBoardCapability(context) ||
      _hasEconomyCapability(context) ||
      context.can('club.billing.manage') ||
      context.can('club.referees.manage') ||
      context.can('club.referees.pay');
}

/// The club's own context (no team) for [active]'s club, if you have one.
TeamZoneContext? _clubContextFor(
  TeamZoneContext active,
  List<TeamZoneContext> contexts,
) {
  if (active.teamId == null) return active;
  final club = contexts.where((item) => item.teamId == null);
  return club.where((item) => item.id == active.clubContextId).firstOrNull ??
      club.where((item) => item.clubId == active.clubId).firstOrNull;
}

class _ClubAdminSurface extends StatefulWidget {
  const _ClubAdminSurface({
    required this.contextValue,
    required this.contexts,
    required this.overview,
    required this.roster,
    required this.membership,
    required this.profileServices,
    required this.onNavigate,
    required this.onContextsChanged,
    required this.onTeamCreated,
    required this.onTeamRequestsChanged,
    this.modules,
    this.calendar,
    this.initialAction,
  });
  final TeamZoneContext contextValue;
  final List<TeamZoneContext> contexts;
  final OverviewServices overview;
  final RosterServices roster;
  final MembershipServices membership;
  final ProfileServices profileServices;
  final ValueChanged<String> onNavigate;
  final Future<void> Function() onContextsChanged;
  final Future<void> Function(String teamId) onTeamCreated;
  final VoidCallback onTeamRequestsChanged;

  /// For Sportansvarig: each team's Säsongsplanering, read-only.
  final ModuleServices? modules;
  final CalendarServices? calendar;

  /// 'support-actions' (from the notification) opens Supportens åtgärder.
  final String? initialAction;

  @override
  State<_ClubAdminSurface> createState() => _ClubAdminSurfaceState();
}

class _ClubAdminSurfaceState extends State<_ClubAdminSurface> {
  late Future<ClubHome?> _home = _load();

  /// The package Styrelse & ekonomi: Reseersättningar and Kontrakt.
  late PackageAccess? _boardEconomy = ClubPackages.known(
    widget.contextValue.clubId,
  );

  Future<void> _loadPackage() async {
    try {
      final access = await ClubPackages.boardEconomy(
        widget.contextValue.clubId,
      );
      if (mounted) setState(() => _boardEconomy = access);
    } catch (error) {
      AppErrors.caught('club_admin_surface._loadPackage', error);
    }
  }

  /// The club's queues are the club context's; a team context would show
  /// only its own team's applications.
  TeamZoneContext get _clubContext =>
      _clubContextFor(widget.contextValue, widget.contexts) ??
      widget.contextValue;

  Future<ClubHome?> _load() async {
    final overview = widget.overview;
    final club = _clubContextFor(widget.contextValue, widget.contexts);
    if (club == null || overview is! ClubHomeServices) return null;
    try {
      return await (overview as ClubHomeServices).loadClubHome(club.id);
    } catch (error) {
      AppErrors.caught('club_admin_surface._load', error);
      return null;
    }
  }

  void _reload() => setState(() {
    _home = _load();
  });

  @override
  void initState() {
    super.initState();
    unawaited(_loadPackage());
    if (widget.initialAction == 'support-actions') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openSupportActions();
      });
    }
  }

  /// Supportens åtgärder (decision package 14, ROL-10), for club admins.
  void _openSupportActions() {
    final services = widget.overview;
    final club = _clubContextFor(widget.contextValue, widget.contexts);
    if (services is! ClubSupportActionServices ||
        club == null ||
        !club.can('club.admin')) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClubSupportActionsPage(
          clubId: club.clubId,
          services: services as ClubSupportActionServices,
        ),
      ),
    );
  }

  /// Tacticsboard för lagen (decision package 14, PRD-06), for club admins.
  void _openTacticsboardSeats() {
    final services = widget.overview;
    final club = _clubContextFor(widget.contextValue, widget.contexts);
    if (services is! ClubTacticsboardSeatServices ||
        club == null ||
        !club.can('club.admin')) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClubTacticsboardSeatsPage(
          clubId: club.clubId,
          services: services as ClubTacticsboardSeatServices,
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _ClubAdminSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contextValue.id != widget.contextValue.id) {
      _reload();
      unawaited(_loadPackage());
    }
  }

  Future<void> _openApplications() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MembershipReviewSheet(
        contextValue: _clubContext,
        membership: widget.membership,
        onApproved: () async => _reload(),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openTeamRequests() async {
    await _showTeamCreationRequests(
      context: context,
      activeContext: _clubContext,
      membership: widget.membership,
      onContextsChanged: widget.onContextsChanged,
      onRequestsChanged: () {
        widget.onTeamRequestsChanged();
        if (mounted) _reload();
      },
    );
  }

  void _openTeams(List<ClubHomeTeam> teams) {
    final strings = AppStrings.of(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(strings.feature('Klubbens lag'))),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [_ClubTeamsList(teams: teams, roster: widget.roster)],
          ),
        ),
      ),
    );
  }

  /// Sportansvarig (club.teams.read): each team's Säsongsplanering,
  /// read-only, from the club's context.
  void _openTeamPlans(List<ClubHomeTeam> teams) {
    final strings = AppStrings.of(context);
    final club = widget.contextValue;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pageContext) => Scaffold(
          appBar: AppBar(
            title: Text(strings.feature('Lagens säsongsplanering')),
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final team in teams)
                ListTile(
                  key: ValueKey('club-team-plan-${team.teamId}'),
                  leading: const Icon(Icons.event_note_outlined),
                  title: Text(team.name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _TeamDevelopmentModule.open(
                    pageContext,
                    team: TeamZoneContext(
                      id: club.id,
                      clubId: club.clubId,
                      clubName: club.clubName,
                      rolePackage: club.rolePackage,
                      capabilities: const {},
                      teamId: team.teamId,
                      teamName: team.name,
                    ),
                    services: widget.modules!.teamDevelopment,
                    calendar: widget.calendar!,
                    onNavigate: widget.onNavigate,
                    insight: true,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _pending(AppStrings strings, int? count) => count == null
      ? strings.feature('Öppna kön')
      : count > 0
      ? '$count ${strings.feature('väntar på beslut')}'
      : strings.feature('Inga väntande');

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final contextValue = widget.contextValue;
    final title = strings.feature('Klubben');
    // The club's rights: the active context's (with merged club rights)
    // or the club's own context's, so Klubben works whatever team is active.
    final clubRights = _clubContextFor(contextValue, widget.contexts);
    bool can(String capability) =>
        contextValue.can(capability) || (clubRights?.can(capability) ?? false);
    final admin = can('club.admin');
    final board = can('board.manage');
    final teamsRead = can('club.teams.read');
    final boardRights = const [
      'board.read',
      'board.manage',
      'board.approve',
      'club.admin',
    ].any(can);
    final economyRights = const [
      'economy.read',
      'economy.manage',
      'economy.post',
      'economy.approve',
      'economy.reverse',
    ].any(can);
    final boardEconomy = _boardEconomy?.visible == true;
    if (!_canOpenClub(contextValue, widget.contexts)) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: _StateCard(
            icon: Icons.domain_disabled_outlined,
            title: title,
            message: strings.feature(
              'Klubbsidan är för klubbens administratörer.',
            ),
          ),
        ),
      );
    }
    return FutureBuilder<ClubHome?>(
      future: _home,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        final home = snapshot.data;
        final members = home?.members;
        final clubId = contextValue.clubId;
        final clubName = contextValue.clubName;
        final pendingCount =
            (members?.pendingApplications ?? 0) +
            (members?.pendingTeamRequests ?? 0) +
            (can('publication.manage')
                ? home?.publication?.pendingTeamPages ?? 0
                : 0);
        // Klubben's sections follow the club roles (UI-03, 3.3 in
        // docs/implementation/ui-structure.md); a section shows only the
        // tiles its holder may open, and an empty one is left out.
        final tabs = <_ClubAdminTab>[
          if (admin)
            _ClubAdminTab(
              id: 'pending',
              label: strings.feature('Att hantera'),
              badge: pendingCount,
              groups: [
                (
                  title: null,
                  tiles: [
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-applications'),
                      icon: Icons.how_to_reg_outlined,
                      title: strings.feature('Medlemsansökningar'),
                      subtitle: _pending(strings, members?.pendingApplications),
                      badge: members?.pendingApplications ?? 0,
                      onTap: _openApplications,
                    ),
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-team-requests'),
                      icon: Icons.approval_outlined,
                      title: strings.feature('Förfrågningar om nya lag'),
                      subtitle: _pending(strings, members?.pendingTeamRequests),
                      badge: members?.pendingTeamRequests ?? 0,
                      onTap: _openTeamRequests,
                    ),
                    if (can('publication.manage'))
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-team-pages'),
                        icon: Icons.public_outlined,
                        title: strings.feature('Ansökningar om lagsida'),
                        subtitle: _pending(
                          strings,
                          home?.publication?.pendingTeamPages,
                        ),
                        badge: home?.publication?.pendingTeamPages ?? 0,
                        onTap: () =>
                            widget.onNavigate(ProductRouteContract.publication),
                      ),
                  ],
                ),
              ],
            ),
          _ClubAdminTab(
            id: 'members',
            label: strings.feature('Medlemmar'),
            groups: [
              (
                title: null,
                tiles: [
                  if (widget.membership case final ClubRegisterServices register
                      when _canHandleRegister(contextValue) ||
                          can('club.register.manage'))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-register'),
                      icon: Icons.contacts_outlined,
                      title: strings.feature('Medlemsregister'),
                      subtitle: strings.feature(
                        'Alla i klubben, vem som är medlem och i vilken kategori',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _ClubRegisterPage(
                            clubId: clubId,
                            clubName: clubName,
                            services: register,
                            canManageRoles: admin,
                          ),
                        ),
                      ),
                    ),
                  if (widget.membership case final ClubJoinServices join
                      when admin)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-codes'),
                      icon: Icons.key_outlined,
                      title: strings.feature('Klubbkod'),
                      subtitle: strings.feature(
                        'Ansökan till klubben som medlem eller styrelse, utan lag',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _ClubCodesPage(clubId: clubId, services: join),
                        ),
                      ),
                    ),
                  if (widget.membership case final ClubFeesProvider fees
                      when _canHandleClubFees(contextValue) ||
                          _canHandleClubFees(_clubContext))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-fees'),
                      icon: Icons.payments_outlined,
                      title: strings.feature('Avgifter'),
                      subtitle: strings.feature(
                        'Medlemsavgifter och lagavgifter, med familjerabatt',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _ClubFeeRoundsPage(
                            clubId: clubId,
                            teams: [
                              for (final team
                                  in home?.teams ?? const <ClubHomeTeam>[])
                                (id: team.teamId, name: team.name),
                            ],
                            services: fees.clubFees,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          _ClubAdminTab(
            id: 'teams',
            label: strings.feature('Lag och ledare'),
            groups: [
              (
                title: null,
                tiles: [
                  if (teamsRead &&
                      home != null &&
                      widget.modules != null &&
                      widget.calendar != null)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-team-plans'),
                      icon: Icons.event_note_outlined,
                      title: strings.feature('Lagens säsongsplanering'),
                      subtitle: strings.feature(
                        'Läs varje lags plan. Aktiviteterna och närvaron öppnar du i kalendern.',
                      ),
                      onTap: () => _openTeamPlans(home.teams),
                    ),
                  if (admin && home != null)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-teams'),
                      icon: Icons.groups_outlined,
                      title: strings.feature('Klubbens lag'),
                      subtitle:
                          '${home.teams.length} ${strings.feature('lag')}',
                      onTap: () => _openTeams(home.teams),
                    ),
                  if (admin)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-create-team'),
                      icon: Icons.add_circle_outline,
                      title: strings.feature('Skapa ytterligare lag'),
                      subtitle: strings.feature(
                        'Lägg till ett nytt lag i klubben.',
                      ),
                      onTap: () => _createTeamFromContextPicker(
                        context: context,
                        activeContext: _clubContext,
                        membership: widget.membership,
                        onTeamCreated: widget.onTeamCreated,
                      ),
                    ),
                  if (admin || board)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-leader-groups'),
                      icon: Icons.diversity_3_outlined,
                      title: strings.feature('Ledargrupper'),
                      subtitle: strings.feature(
                        'Sektioner och grupper med ledare från flera lag',
                      ),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.leaderGroups),
                    ),
                ],
              ),
            ],
          ),
          _ClubAdminTab(
            id: 'board',
            label: strings.feature('Styrelse och ekonomi'),
            groups: [
              (
                title: null,
                tiles: [
                  if (boardRights)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-board'),
                      icon: Icons.badge_outlined,
                      title: strings.feature('Styrelse'),
                      subtitle: strings.feature(
                        'Ordförande, kassör och övriga mandat',
                      ),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.board),
                    ),
                  if (economyRights)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-economy'),
                      icon: Icons.account_balance_wallet_outlined,
                      title: strings.feature('Ekonomi'),
                      subtitle: strings.feature('Kassor, bokföring och attest'),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.economy),
                    ),
                  // Reseersättningar and Kontrakt come with the package
                  // Styrelse & ekonomi.
                  if (boardEconomy &&
                      (can('economy.approve') ||
                          can('economy.manage') ||
                          admin))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-travel-claims'),
                      icon: Icons.commute_outlined,
                      title: strings.feature('Reseersättningar'),
                      subtitle: strings.feature(
                        'Ledarnas resor och ersättning från klubben',
                      ),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.travelClaims),
                    ),
                  if (boardEconomy &&
                      (admin ||
                          can('board.read') ||
                          can('board.manage') ||
                          can('economy.manage')))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-contracts'),
                      icon: Icons.description_outlined,
                      title: strings.feature('Kontrakt'),
                      subtitle: strings.feature(
                        'Klubbens avtal med spelare och ledare',
                      ),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.contracts),
                    ),
                ],
              ),
            ],
          ),
          _ClubAdminTab(
            id: 'communication',
            label: strings.feature('Kommunikation'),
            groups: [
              (
                title: null,
                tiles: [
                  if (home?.canAnnounce == true)
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-announce'),
                      icon: Icons.campaign_outlined,
                      title: strings.feature('Skicka anslag'),
                      subtitle: strings.feature(
                        'Till ledare, spelare eller hela klubben',
                      ),
                      onTap: () => widget.onNavigate(
                        ProductRouteContract.inboxAnnouncement(),
                      ),
                    ),
                  if (can('publication.manage'))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-editorial'),
                      icon: Icons.newspaper_outlined,
                      title: strings.feature('Nyhetsredaktion'),
                      subtitle: strings.feature(
                        'Skriv och publicera nyheter på klubbens publika sida.',
                      ),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.editorial),
                    ),
                  if (can('publication.manage'))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-publication'),
                      icon: Icons.public_outlined,
                      title: strings.feature('Publika sidor'),
                      subtitle: strings.feature(
                        'Synlighet, webbadress och vad som visas publikt.',
                      ),
                      onTap: () =>
                          widget.onNavigate(ProductRouteContract.publication),
                    ),
                ],
              ),
            ],
          ),
          _ClubAdminTab(
            id: 'referees',
            label: strings.feature('Domare'),
            groups: [
              (
                title: null,
                tiles: [
                  if (can('club.referees.manage') || can('club.referees.pay'))
                    _ClubAdminTile(
                      key: const ValueKey('club-admin-referees'),
                      icon: can('club.referees.manage')
                          ? Icons.sports_outlined
                          : Icons.payments_outlined,
                      title: strings.feature(
                        can('club.referees.manage')
                            ? 'Domartillsättning'
                            : 'Domarersättning',
                      ),
                      subtitle: strings.feature('Klubbens matcher och domare'),
                      onTap: () => widget.onNavigate(_refereeBoardRoute),
                    ),
                ],
              ),
            ],
          ),
          if (admin || can('club.billing.manage'))
            _ClubAdminTab(
              id: 'club',
              label: strings.feature('Inställningar'),
              groups: [
                if (admin)
                  (
                    title: strings.feature('Utseende och status'),
                    tiles: [
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-badge'),
                        icon: Icons.verified_user_outlined,
                        title: strings.feature('Klubbmärke'),
                        subtitle: strings.feature(
                          'Visas på klubbens medlemskort.',
                        ),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => _ClubBadgeDialog(
                            profile: widget.profileServices,
                            clubId: clubId,
                            clubName: clubName,
                          ),
                        ),
                      ),
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-colors'),
                        icon: Icons.palette_outlined,
                        title: strings.feature('Klubbens färger'),
                        subtitle: strings.feature(
                          'Färger på klubbens publika sidor.',
                        ),
                        onTap: () => showDialog<bool>(
                          context: context,
                          builder: (_) => _ClubColorsDialog(
                            profile: widget.profileServices,
                            clubId: clubId,
                            clubName: clubName,
                          ),
                        ),
                      ),
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-verification'),
                        icon: Icons.verified_outlined,
                        title: strings.feature('Klubbverifiering'),
                        subtitle: strings.feature(
                          'Se officiell status eller skicka underlag till TeamZone.',
                        ),
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => _ClubVerificationSheet(
                            clubId: clubId,
                            membership: widget.membership,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (admin)
                  (
                    title: strings.feature('Roller och support'),
                    tiles: [
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-permissions'),
                        icon: Icons.admin_panel_settings_outlined,
                        title: strings.feature('Klubbens roller'),
                        subtitle: strings.feature(
                          'Klubbadmin, kansli, publicering, domare, trygghet och ekonomi',
                        ),
                        onTap: () => widget.onNavigate(
                          ProductRouteContract.clubPermissions,
                        ),
                      ),
                      if (widget.overview is ClubSupportActionServices)
                        _ClubAdminTile(
                          key: const ValueKey('club-admin-support-actions'),
                          icon: Icons.support_agent,
                          title: strings.feature('Supportens åtgärder'),
                          subtitle: strings.feature(
                            'Vad TeamZones support har gjort i klubben, och varför.',
                          ),
                          onTap: _openSupportActions,
                        ),
                    ],
                  ),
                (
                  title: strings.feature('Paket och abonnemang'),
                  tiles: [
                    if (can('club.billing.manage'))
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-billing'),
                        icon: Icons.payments_outlined,
                        title: strings.feature('Abonnemang'),
                        subtitle: strings.feature(
                          'Klubbens abonnemang i TeamZone',
                        ),
                        onTap: () =>
                            widget.onNavigate(ProductRouteContract.billing),
                      ),
                    if (admin &&
                        widget.overview is ClubTacticsboardSeatServices)
                      _ClubAdminTile(
                        key: const ValueKey('club-admin-tacticsboard-seats'),
                        icon: Icons.draw_outlined,
                        title: TacticsboardSeatStrings.of(context).title,
                        subtitle: TacticsboardSeatStrings.of(
                          context,
                        ).tileSubtitle,
                        onTap: _openTacticsboardSeats,
                      ),
                  ],
                ),
              ],
            ),
        ].where((tab) => tab.groups.any((g) => g.tiles.isNotEmpty)).toList();
        Widget page(_ClubAdminTab tab) => RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _home;
          },
          child: ListView(
            key: ValueKey('club-admin-tab-${tab.id}'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (loading) const LinearProgressIndicator(),
              for (final group in tab.groups)
                if (group.tiles.isNotEmpty)
                  _ClubAdminSection(title: group.title, children: group.tiles),
            ],
          ),
        );
        // One tab: no tab bar (a treasurer who only handles the fees).
        if (tabs.length == 1) {
          return Scaffold(
            key: const ValueKey('club-admin'),
            appBar: AppBar(title: Text(title)),
            body: page(tabs.single),
          );
        }
        return DefaultTabController(
          length: tabs.length,
          child: Scaffold(
            key: const ValueKey('club-admin'),
            appBar: AppBar(
              title: Text(title),
              bottom: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  for (final tab in tabs)
                    Tab(
                      key: ValueKey('club-admin-tabbar-${tab.id}'),
                      child: Badge.count(
                        count: tab.badge,
                        isLabelVisible: tab.badge > 0,
                        offset: const Offset(14, -6),
                        child: Text(tab.label),
                      ),
                    ),
                ],
              ),
            ),
            body: TabBarView(children: [for (final tab in tabs) page(tab)]),
          ),
        );
      },
    );
  }
}

/// A tab of Klubb: groups of tiles, each with an optional heading.
class _ClubAdminTab {
  const _ClubAdminTab({
    required this.id,
    required this.label,
    required this.groups,
    this.badge = 0,
  });
  final String id;
  final String label;
  final int badge;
  final List<({String? title, List<Widget> tiles})> groups;
}

/// A group of tiles: one card with rows on a phone, a grid of cards in two
/// or three columns on a tablet or desktop.
class _ClubAdminSection extends StatelessWidget {
  const _ClubAdminSection({required this.title, required this.children});
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: title == null
            ? const SizedBox.shrink()
            : Text(title!, style: Theme.of(context).textTheme.titleMedium),
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 960 ? 3 : (width >= 600 ? 2 : 1);
          if (columns == 1) {
            return Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: children),
            );
          }
          const gap = 12.0;
          final tileWidth = (width - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final child in children)
                SizedBox(
                  width: tileWidth,
                  child: Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 88),
                      child: Center(child: child),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _ClubAdminTile extends StatelessWidget {
  const _ClubAdminTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Badge.count(
      count: badge,
      isLabelVisible: badge > 0,
      child: Icon(icon),
    ),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
