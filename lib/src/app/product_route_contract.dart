class ProductRouteContract {
  const ProductRouteContract._();

  static const home = '/home';
  static const team = '/team';
  static const calendar = '/calendar';
  static const inbox = '/inbox';

  /// Former destination; now Laget → Statistik. Kept as a redirect so old
  /// links (assistant tasks, bookmarks) still land on the team statistics.
  static const statistics = '/statistics';
  static const teamStatistics = '/team?tab=statistics';
  static const teamSettings = '/team?tab=settings';

  /// Leaders' workspaces (Match, Träning, Säsongsplanering …).
  static const workspaces = '/workspaces';

  /// Säsongsplanering, the team's season plan.
  static const seasonPlanning = '/workspaces?module=team_development';

  /// The old Utveckling page (team plans), removed 2026-12-12; the address
  /// opens Säsongsplanering.
  static const development = '/development';
  static const assistant = '/assistant';
  static const billing = '/billing';
  static const economy = '/economy';
  static const board = '/board';
  static const editorial = '/editorial';
  static const publication = '/publication';

  /// The club's areas given to its functionaries.
  static const clubPermissions = '/club-permissions';

  /// Ledargrupper: the club's groups of leaders across teams.
  static const leaderGroups = '/leader-groups';

  /// Klubb: the club administrator's work in one place.
  static const club = '/club';

  /// Mina avgifter: the signed-in person's fees and their children's.
  static const fees = '/fees';

  /// Mina resor: the signed-in person's own trip journal in the active club.
  static const trips = '/trips';

  /// Reseersättningar: the club's travel claims for the treasurer.
  static const travelClaims = '/travel-claims';

  /// Kontrakt: the club's contracts with players and leaders.
  static const contracts = '/contracts';

  /// Mina kontrakt: the signed-in person's own contracts.
  static const myContracts = '/my-contracts';

  /// Min zon: everything about yourself (UI-03).
  static const myZone = '/me';
  static const settings = '/settings';
  static const support = '/support';

  static const primaryPaths = {
    home,
    team,
    calendar,
    inbox,
    workspaces,
    development,
  };

  static const auxiliaryPaths = {
    statistics,
    billing,
    economy,
    board,
    assistant,
    editorial,
    publication,
    clubPermissions,
    leaderGroups,
    club,
    fees,
    trips,
    travelClaims,
    contracts,
    myContracts,
    myZone,
    settings,
    support,
  };
  static const canonicalPaths = {...primaryPaths, ...auxiliaryPaths};

  /// Stable deep link for EventDetails — its own page (a real path segment,
  /// not a ?event= query param on /calendar) since EventDetails stopped
  /// being a dialog/bottom sheet opened from within the calendar page.
  /// The id is percent-encoded so it round-trips even if it ever contained
  /// characters a raw path segment can't hold (a literal '/', say) — real
  /// event ids are server-generated UUIDs, but the identity contract
  /// shouldn't quietly depend on that.
  /// A training pass someone shared by link (TrainingPassState.linkUri).
  static const trainingPass = '/pass';
  static String trainingPassLink(String token) =>
      '$trainingPass/${Uri.encodeComponent(token)}';

  /// A player's survey link from a notification; it opens Webtools.
  static const survey = '/enkat';

  static String calendarEvent(String eventId) =>
      '$calendar/event/${Uri.encodeComponent(eventId)}';

  /// Stable deep link for a roster member's own details page.
  static String teamMember(String personId) =>
      '$team/member/${Uri.encodeComponent(personId)}';

  /// Stands in for your own person in the active team; the member page
  /// resolves it through your role there.
  static const selfPersonId = 'me';
  static String get ownTeamProfile => teamMember(selfPersonId);

  /// Deep links that land on a destination and immediately trigger one
  /// specific action there (rather than just opening the page), used by the
  /// swipe-up quick actions sheet. Each destination reads its own
  /// `action` query parameter once and opens the matching flow — see
  /// `initialAction` on the calendar/team/inbox surfaces.
  /// [type] preselects the event type ('training', 'match', ...).
  static String calendarCreateEvent({String? type}) => Uri(
    path: calendar,
    queryParameters: {'action': 'create', 'type': ?type},
  ).toString();
  static String teamInvite() =>
      Uri(path: team, queryParameters: {'action': 'invite'}).toString();
  static String teamRoles() =>
      Uri(path: team, queryParameters: {'action': 'roles'}).toString();
  static String teamIntake() =>
      Uri(path: team, queryParameters: {'action': 'intake'}).toString();
  static String teamApplications() =>
      Uri(path: team, queryParameters: {'action': 'applications'}).toString();

  /// [to]: accounts to start with as recipients (when allowed).
  static String inboxCompose({List<String> to = const []}) => Uri(
    path: inbox,
    queryParameters: {
      'action': 'compose',
      if (to.isNotEmpty) 'to': to.join(','),
    },
  ).toString();

  /// The inbox on its Klubbsajt tab: messages from the public pages.
  static String inboxSite() =>
      Uri(path: inbox, queryParameters: {'action': 'site'}).toString();

  static String inboxAnnouncement() =>
      Uri(path: inbox, queryParameters: {'action': 'announce'}).toString();

  /// Older server projections used /calendar?event=... before EventDetails
  /// became a page. Keep those links actionable without changing unrelated
  /// calendar query parameters or accepting an external URL as navigation.
  static String canonicalizeLocation(String location) {
    final uri = Uri.tryParse(location);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        uri.path != calendar) {
      return location;
    }
    final eventId = uri.queryParameters['event'];
    if (eventId == null || eventId.isEmpty) return location;
    return calendarEvent(eventId);
  }

  static String canonicalInitialLocation(String platformRoute) {
    final location = canonicalizeLocation(platformRoute);
    final uri = Uri.tryParse(location);
    final path = uri?.path ?? location;
    if (path.startsWith('$calendar/event/')) return uri?.toString() ?? path;
    if (path.startsWith('$team/member/')) return path;
    if (path.startsWith('$trainingPass/')) return path;
    if (path.startsWith('$survey/')) return path;
    if (!canonicalPaths.contains(path)) return home;
    if (path == team ||
        path == calendar ||
        path == inbox ||
        path == contracts) {
      return uri?.toString() ?? path;
    }
    return path;
  }

  static bool isCanonical(String path) =>
      canonicalPaths.contains(path) ||
      path.startsWith('$calendar/event/') ||
      path.startsWith('$team/member/') ||
      path.startsWith('$trainingPass/') ||
      path.startsWith('$survey/');
}
