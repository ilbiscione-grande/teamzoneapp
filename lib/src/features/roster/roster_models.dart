class RosterPersonSummary {
  const RosterPersonSummary({
    required this.id,
    required this.displayName,
    required this.safeguardingRequired,
    this.ageClass,
    this.teamId,
    this.teamName,
    this.assignmentState,
    this.accountLinked = false,
  });

  final String id;
  final String displayName;
  final String? ageClass;
  final bool safeguardingRequired;
  final String? teamId;
  final String? teamName;
  final String? assignmentState;
  // Already has an active core.person_account_links row — re-inviting them
  // to claim this identity would be meaningless, so pickers that offer a
  // roster person to invite as a new claim should exclude these.
  final bool accountLinked;

  /// The server sends the birth year as [ageClass] when the person has one
  /// (`coalesce(birth_year::text, age_class)`), otherwise the age class.
  int? get birthYear {
    final year = int.tryParse(ageClass?.trim() ?? '');
    return year != null && year >= 1900 && year <= 2100 ? year : null;
  }

  factory RosterPersonSummary.fromJson(Map<String, dynamic> json) {
    return RosterPersonSummary(
      id: json['club_person_id'] as String,
      displayName: json['display_name'] as String,
      ageClass: json['age_class'] as String?,
      safeguardingRequired: json['safeguarding_required'] as bool? ?? false,
      teamId: json['team_id'] as String?,
      teamName: json['team_name'] as String?,
      assignmentState: json['assignment_state'] as String?,
      accountLinked: json['account_linked'] as bool? ?? false,
    );
  }
}

class TeamLeaderSummary {
  const TeamLeaderSummary({required this.personId, required this.displayName});
  final String personId, displayName;
  factory TeamLeaderSummary.fromJson(Map<String, dynamic> json) =>
      TeamLeaderSummary(
        personId: json['person_id'] as String,
        displayName: json['display_name'] as String,
      );
}

class TeamOverview {
  const TeamOverview({
    required this.teamId,
    required this.clubId,
    required this.teamName,
    required this.clubName,
    required this.leaders,
    required this.memberCount,
    required this.canManage,
    required this.activeInvitationCount,
    required this.pendingApplicationCount,
    this.teamType,
    this.ageClass,
    this.summary,
    this.imageUrl,
    this.imageAssetId,
  });

  final String teamId, clubId, teamName, clubName;
  final String? teamType, ageClass, summary, imageUrl, imageAssetId;
  final List<TeamLeaderSummary> leaders;
  final int memberCount, activeInvitationCount, pendingApplicationCount;
  final bool canManage;
  int get actionCount => activeInvitationCount + pendingApplicationCount;

  factory TeamOverview.fromJson(Map<String, dynamic> json) => TeamOverview(
    teamId: json['team_id'] as String,
    clubId: json['club_id'] as String,
    teamName: json['team_name'] as String,
    clubName: json['club_name'] as String,
    teamType: json['team_type'] as String?,
    ageClass: json['age_class'] as String?,
    summary: json['summary'] as String?,
    imageUrl: json['image_url'] as String?,
    imageAssetId: json['image_asset_id'] as String?,
    leaders: (json['leaders'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TeamLeaderSummary.fromJson)
        .toList(growable: false),
    memberCount: (json['member_count'] as num? ?? 0).toInt(),
    canManage: json['can_manage'] as bool? ?? false,
    activeInvitationCount: (json['active_invitation_count'] as num? ?? 0)
        .toInt(),
    pendingApplicationCount: (json['pending_application_count'] as num? ?? 0)
        .toInt(),
  );
}

class TeamProfileEditData {
  const TeamProfileEditData({
    required this.teamId,
    required this.revision,
    this.teamType,
    this.ageClass,
    this.summary,
    this.imageUrl,
    this.imageAssetId,
  });

  final String teamId;
  final int revision;
  final String? teamType, ageClass, summary, imageUrl, imageAssetId;

  factory TeamProfileEditData.fromJson(Map<String, dynamic> json) =>
      TeamProfileEditData(
        teamId: json['team_id'] as String,
        revision: (json['revision'] as num? ?? 0).toInt(),
        teamType: json['team_type'] as String?,
        ageClass: json['age_class'] as String?,
        summary: json['summary'] as String?,
        imageUrl: json['image_url'] as String?,
        imageAssetId: json['image_asset_id'] as String?,
      );
}

class StagedTeamImage {
  const StagedTeamImage({
    required this.imageId,
    required this.bucketId,
    required this.objectKey,
  });

  final String imageId, bucketId, objectKey;

  factory StagedTeamImage.fromJson(Map<String, dynamic> json) =>
      StagedTeamImage(
        imageId: json['image_id'] as String,
        bucketId: json['bucket_id'] as String,
        objectKey: json['object_key'] as String,
      );
}

class RosterPersonDetails {
  const RosterPersonDetails({
    required this.id,
    required this.displayName,
    required this.teamId,
    required this.teamName,
    required this.assignmentState,
    this.ageClass,
    this.birthDate,
    this.birthYear,
    this.safeguardingRequired,
    this.representationAvailable,
    this.accountLinked,
    this.isSelf = false,
    this.ownChild = false,
    this.homeMember = true,
    this.provenance,
    this.assignmentStartsAt,
    this.assignmentEndsAt,
    this.assignmentRevision,
    this.personRevision,
  });
  final String id, displayName, teamId, teamName, assignmentState;
  final String? ageClass, provenance;
  final DateTime? birthDate;
  final int? birthYear;
  final bool? safeguardingRequired;
  final bool? representationAvailable;
  final bool? accountLinked;
  final bool isSelf;

  /// The player is the viewer's own child: their talks, survey answers
  /// and attributes are not shown to the viewer (player.sensitive).
  final bool ownChild;

  /// Whether the person belongs to the team as a player (home team). Leaders
  /// and functionaries are found through their role and are not.
  final bool homeMember;
  final DateTime? assignmentStartsAt, assignmentEndsAt;
  final int? assignmentRevision;
  final int? personRevision;

  bool get hasManagementDetails => provenance != null;

  factory RosterPersonDetails.fromJson(Map<String, dynamic> json) {
    final management = json['management'];
    final manager = management is Map
        ? Map<String, dynamic>.from(management)
        : null;
    return RosterPersonDetails(
      id: json['club_person_id'] as String,
      displayName: json['display_name'] as String,
      teamId: json['team_id'] as String,
      teamName: json['team_name'] as String,
      assignmentState: json['assignment_state'] as String,
      ageClass: json['age_class'] as String?,
      birthDate: DateTime.tryParse(manager?['birth_date'] as String? ?? ''),
      birthYear: (manager?['birth_year'] as num?)?.toInt(),
      safeguardingRequired: json['safeguarding_required'] as bool?,
      representationAvailable: json['representation_available'] as bool?,
      accountLinked: json['account_linked'] as bool?,
      isSelf: json['is_self'] as bool? ?? false,
      ownChild: json['own_child'] == true,
      homeMember: json['home_member'] as bool? ?? true,
      provenance: manager?['provenance'] as String?,
      assignmentStartsAt: DateTime.tryParse(
        manager?['assignment_starts_at'] as String? ?? '',
      ),
      assignmentEndsAt: DateTime.tryParse(
        manager?['assignment_ends_at'] as String? ?? '',
      ),
      assignmentRevision: (manager?['assignment_revision'] as num?)?.toInt(),
      personRevision: (json['person_revision'] as num?)?.toInt(),
    );
  }
}

class PersonAttendanceSummary {
  const PersonAttendanceSummary({
    required this.trainingsTotal,
    required this.trainingsAttended,
    required this.matchesTotal,
    required this.matchesPlayed,
  });
  final int trainingsTotal, trainingsAttended, matchesTotal, matchesPlayed;

  factory PersonAttendanceSummary.fromJson(Map<String, dynamic> json) =>
      PersonAttendanceSummary(
        trainingsTotal: (json['trainings_total'] as num? ?? 0).toInt(),
        trainingsAttended: (json['trainings_attended'] as num? ?? 0).toInt(),
        matchesTotal: (json['matches_total'] as num? ?? 0).toInt(),
        matchesPlayed: (json['matches_played'] as num? ?? 0).toInt(),
      );
}

class InvitationAdminItem {
  const InvitationAdminItem({
    required this.id,
    required this.kind,
    required this.subjectName,
    required this.state,
    this.expiresAt,
    required this.revision,
    this.emailedAt,
  });
  final String id, kind, subjectName, state;
  final DateTime? expiresAt;
  final int revision;

  /// When TeamZone last mailed the invitation; null when it never did.
  final DateTime? emailedAt;
  bool get isExpired =>
      state == 'issued' &&
      expiresAt != null &&
      !expiresAt!.isAfter(DateTime.now());
  String get displayState => isExpired ? 'expired' : state;
  bool get canRevoke =>
      kind != 'guardian_relation' &&
      state == 'issued' &&
      expiresAt != null &&
      expiresAt!.isAfter(DateTime.now());
  bool get canEndRelation => kind == 'guardian_relation' && state == 'active';
  bool get isActive => canRevoke || canEndRelation;

  factory InvitationAdminItem.fromJson(Map<String, dynamic> json) =>
      InvitationAdminItem(
        id: json['invite_id'] as String,
        kind: json['invite_kind'] as String,
        subjectName: json['subject_name'] as String,
        state: json['state'] as String,
        expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
        revision: (json['revision'] as num).toInt(),
        emailedAt: DateTime.tryParse(json['emailed_at'] as String? ?? ''),
      );
}

/// How mailing an invitation went. [tooSoon]: a reminder within 24 hours.
enum InvitationEmailOutcome { sent, tooMany, failed, tooSoon }

/// A person in the squad as their leaders see it: an account of their own,
/// or their latest invitation still waiting (list_team_member_access).
class RosterMemberAccess {
  const RosterMemberAccess({
    required this.personId,
    required this.accountLinked,
    this.inviteId,
    this.invitedAt,
    this.emailedAt,
    this.expiresAt,
    this.canRemind = false,
    this.remindAfter,
  });
  final String personId;
  final bool accountLinked;
  final String? inviteId;
  final DateTime? invitedAt, emailedAt, expiresAt, remindAfter;

  /// The server allows a reminder: 24 hours since the invitation or the
  /// last mail, and the invitation has an address.
  final bool canRemind;

  bool get invited => !accountLinked && inviteId != null;
  bool get expired =>
      invited && expiresAt != null && !expiresAt!.isAfter(DateTime.now());

  /// When the invitation was last sent: the latest mail, else when it was made.
  DateTime? get sentAt => emailedAt ?? invitedAt;

  factory RosterMemberAccess.fromJson(Map<String, dynamic> json) =>
      RosterMemberAccess(
        personId: json['club_person_id'] as String,
        accountLinked: json['account_linked'] == true,
        inviteId: json['invite_id'] as String?,
        invitedAt: DateTime.tryParse(json['invited_at'] as String? ?? ''),
        emailedAt: DateTime.tryParse(json['emailed_at'] as String? ?? ''),
        expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
        canRemind: json['can_remind'] == true,
        remindAfter: DateTime.tryParse(json['remind_after'] as String? ?? ''),
      );
}

class PlayEligibilitySummary {
  const PlayEligibilitySummary({
    required this.id,
    required this.personId,
    required this.personName,
    required this.targetTeamId,
    required this.targetTeamName,
    required this.kind,
    required this.validityKind,
    required this.state,
    required this.startsAt,
    required this.revision,
    this.homeTeamId,
    this.homeTeamName,
    this.canDecide = false,
    this.deciderTeamId,
    this.endsAt,
    this.seasonEndsOn,
    this.reviewDueAt,
  });
  final String id, personId, personName, targetTeamId, targetTeamName;
  final String kind, validityKind, state;
  final DateTime startsAt;
  final DateTime? endsAt, seasonEndsOn, reviewDueAt;
  final int revision;
  // Null for eligibilities created before the home-team approval workflow
  // existed -- those rows are already 'active' and were never 'pending'.
  final String? homeTeamId;
  final String? homeTeamName;
  // Whether the viewed team decides this row and it is still 'pending'.
  final bool canDecide;

  /// The team that approves or rejects: the home team for a request from
  /// another team, the receiving team for an offer from the home team.
  final String? deciderTeamId;

  /// The home team offered the player (rather than being asked).
  bool get offeredByHome =>
      deciderTeamId != null && deciderTeamId == targetTeamId;
  bool get canEnd => state == 'active';
  bool get isPendingApproval => state == 'pending';

  factory PlayEligibilitySummary.fromJson(Map<String, dynamic> json) =>
      PlayEligibilitySummary(
        id: json['eligibility_id'] as String,
        personId: json['club_person_id'] as String,
        personName: json['person_name'] as String,
        targetTeamId:
            (json['eligibility_team_id'] ?? json['target_team_id']) as String,
        targetTeamName: json['target_team_name'] as String,
        kind: json['eligibility_kind'] as String,
        validityKind: json['validity_kind'] as String,
        state: json['state'] as String,
        startsAt: DateTime.parse(json['starts_at'] as String),
        endsAt: DateTime.tryParse(json['ends_at'] as String? ?? ''),
        seasonEndsOn: DateTime.tryParse(
          json['season_ends_on'] as String? ?? '',
        ),
        reviewDueAt: DateTime.tryParse(json['review_due_at'] as String? ?? ''),
        revision: (json['revision'] as num).toInt(),
        homeTeamId: json['home_team_id'] as String?,
        homeTeamName: json['home_team_name'] as String?,
        canDecide: json['can_decide'] as bool? ?? false,
        deciderTeamId: json['decider_team_id'] as String?,
      );
}

class IntraClubMovePerson {
  const IntraClubMovePerson({
    required this.personId,
    required this.personName,
    required this.sourceTeamId,
    required this.sourceTeamName,
    required this.assignmentId,
    required this.assignmentStartsAt,
    required this.assignmentRevision,
  });
  final String personId, personName, sourceTeamId, sourceTeamName, assignmentId;
  final DateTime assignmentStartsAt;
  final int assignmentRevision;

  factory IntraClubMovePerson.fromJson(Map<String, dynamic> json) =>
      IntraClubMovePerson(
        personId: json['club_person_id'] as String,
        personName: json['display_name'] as String,
        sourceTeamId: json['source_team_id'] as String,
        sourceTeamName: json['source_team_name'] as String,
        assignmentId: json['assignment_id'] as String,
        assignmentStartsAt: DateTime.parse(
          json['assignment_starts_at'] as String,
        ),
        assignmentRevision: (json['assignment_revision'] as num).toInt(),
      );
}

class IntraClubMoveTeam {
  const IntraClubMoveTeam({required this.id, required this.name});
  final String id, name;
  factory IntraClubMoveTeam.fromJson(Map<String, dynamic> json) =>
      IntraClubMoveTeam(
        id: json['team_id'] as String,
        name: json['team_name'] as String,
      );
}

class IntraClubMoveOptions {
  const IntraClubMoveOptions({required this.people, required this.teams});
  final List<IntraClubMovePerson> people;
  final List<IntraClubMoveTeam> teams;
  bool get canMove => people.isNotEmpty && teams.isNotEmpty;

  factory IntraClubMoveOptions.fromJson(Map<String, dynamic> json) =>
      IntraClubMoveOptions(
        people: (json['people'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(IntraClubMovePerson.fromJson)
            .toList(growable: false),
        teams: (json['teams'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(IntraClubMoveTeam.fromJson)
            .toList(growable: false),
      );
}

class RosterLifecyclePerson {
  const RosterLifecyclePerson({
    required this.personId,
    required this.personName,
    required this.assignmentId,
    required this.assignmentState,
    required this.assignmentRevision,
    this.canReactivate = false,
  });
  final String personId, personName, assignmentId, assignmentState;
  final int assignmentRevision;
  final bool canReactivate;
  bool get canArchive => assignmentState == 'active';
  factory RosterLifecyclePerson.fromJson(Map<String, dynamic> json) =>
      RosterLifecyclePerson(
        personId: json['club_person_id'] as String,
        personName: json['person_name'] as String,
        assignmentId: json['assignment_id'] as String,
        assignmentState: json['assignment_state'] as String,
        assignmentRevision: (json['assignment_revision'] as num).toInt(),
        canReactivate: json['can_reactivate'] as bool? ?? false,
      );
}

class ClubErasureRequest {
  const ClubErasureRequest({
    required this.id,
    required this.personId,
    required this.personName,
    required this.state,
    required this.initiatedBy,
    required this.revision,
  });
  final String id, personId, personName, state, initiatedBy;
  final int revision;
  bool get canApprove => state == 'requested';
  factory ClubErasureRequest.fromJson(Map<String, dynamic> json) =>
      ClubErasureRequest(
        id: json['request_id'] as String,
        personId: json['club_person_id'] as String,
        personName: json['person_name'] as String,
        state: json['state'] as String,
        initiatedBy: json['initiated_by'] as String,
        revision: (json['revision'] as num).toInt(),
      );
}

class RosterLifecycleOptions {
  const RosterLifecycleOptions({required this.people, required this.requests});
  final List<RosterLifecyclePerson> people;
  final List<ClubErasureRequest> requests;
  factory RosterLifecycleOptions.fromJson(Map<String, dynamic> json) =>
      RosterLifecycleOptions(
        people: (json['people'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RosterLifecyclePerson.fromJson)
            .toList(growable: false),
        requests: (json['requests'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ClubErasureRequest.fromJson)
            .toList(growable: false),
      );
}

enum InvitationPreviewStatus { valid, invalid }

class InvitationPreview {
  const InvitationPreview({
    required this.status,
    this.clubName,
    this.teamName,
    this.personName,
    this.rolePackage,
    this.expiresAt,
    this.kind = 'targeted',
    this.childName,
    this.recipientEmail,
    this.accountExists,
    this.verifiesEmail = false,
  });

  final InvitationPreviewStatus status;
  final String? clubName, teamName, personName, rolePackage;
  final DateTime? expiresAt;

  /// targeted (a person in the team) or guardian (a child's guardian).
  final String kind;

  /// The child, for a guardian invitation.
  final String? childName;

  /// The address the invitation was sent to, and whether an account already
  /// uses it: sign-in opens with it filled in, as sign in or create account.
  /// Null when the server does not know the address.
  final String? recipientEmail;
  final bool? accountExists;

  /// Only TeamZone knew the code and mailed it to [recipientEmail]: an
  /// account for that address is created without a verification e-mail.
  final bool verifiesEmail;

  bool get isGuardian => kind == 'guardian';

  bool get isValid => status == InvitationPreviewStatus.valid;

  factory InvitationPreview.fromJson(Map<String, dynamic> json) {
    if (json['status'] != 'valid') {
      return const InvitationPreview(status: InvitationPreviewStatus.invalid);
    }
    return InvitationPreview(
      status: InvitationPreviewStatus.valid,
      clubName: json['club_name'] as String?,
      teamName: json['team_name'] as String?,
      personName: json['person_name'] as String?,
      rolePackage: json['role_package'] as String?,
      expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
      kind: json['kind'] == 'guardian' ? 'guardian' : 'targeted',
      childName: json['child_name'] as String?,
      recipientEmail: json['recipient_email'] as String?,
      accountExists: json['account_exists'] as bool?,
      verifiesEmail: json['verifies_email'] == true,
    );
  }
}

enum InvitationClaimStatus { claimed, reviewRequired }

class InvitationClaimResult {
  const InvitationClaimResult({
    required this.status,
    this.clubPersonId,
    this.reviewId,
    this.reviewReason,
  });

  final InvitationClaimStatus status;
  final String? clubPersonId, reviewId;

  /// Why a claim needs review: recipient_mismatch (the invitation was sent
  /// to another address than the signed-in account) or
  /// person_already_linked. Null from older servers.
  final String? reviewReason;

  factory InvitationClaimResult.fromJson(Map<String, dynamic> json) {
    return switch (json['status']) {
      'claimed' => InvitationClaimResult(
        status: InvitationClaimStatus.claimed,
        clubPersonId: json['club_person_id'] as String?,
      ),
      'review_required' => InvitationClaimResult(
        status: InvitationClaimStatus.reviewRequired,
        reviewId: json['review_id'] as String?,
        reviewReason: json['reason'] as String?,
      ),
      _ => throw const FormatException('Invitation claim response is invalid.'),
    };
  }
}

/// One active role a person holds in a team (TEAM-09).
class TeamRole {
  const TeamRole({
    required this.personId,
    required this.name,
    required this.role,
    this.isSelf = false,
    this.titles = const [],
    this.positions = const [],
    this.customTitles = const [],
    this.customPositions = const [],
    this.mainPosition,
    this.mainTitle,
    this.jerseyNumber,
    this.captainRole,
    this.playerCouncil = false,
    this.detailsRevision = 0,
    this.permissions,
    this.permissionTemplate,
  });
  final String personId, name, role;
  final bool isSelf;

  /// Descriptive only (never permissions). [titles] are catalog keys such as
  /// head_coach and belong to leader roles; [positions] are keys from the
  /// team sport's catalog and belong to player roles. The custom lists hold
  /// the team's own labels.
  final List<String> titles, positions, customTitles, customPositions;

  /// The main playing position: one of [positions] or [customPositions];
  /// the others are alternatives.
  final String? mainPosition;

  /// The main title: one of [titles] or [customTitles], shown instead of the
  /// leader role.
  final String? mainTitle;

  /// The player's shirt number in the team, one per player.
  final int? jerseyNumber;

  /// captain or vice_captain (one of each per team), null otherwise.
  final String? captainRole;

  /// In the team's player council, which has a chat with the leaders.
  final bool playerCouncil;
  final int detailsRevision;

  /// A leader's panel capabilities in this team; only sent to viewers who
  /// manage leaders (null otherwise, and for non-leader rows).
  final List<String>? permissions;
  final String? permissionTemplate;

  factory TeamRole.fromJson(Map<String, dynamic> json) => TeamRole(
    personId: json['person_id'] as String,
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? 'player',
    isSelf: json['is_self'] == true,
    titles: _strings(json['functions']),
    positions: _strings(json['positions']),
    customTitles: _strings(json['custom_titles']),
    customPositions: _strings(json['custom_positions']),
    mainPosition: json['main_position'] as String?,
    mainTitle: json['main_title'] as String?,
    jerseyNumber: (json['jersey_number'] as num?)?.toInt(),
    captainRole: json['captain_role'] as String?,
    playerCouncil: json['player_council'] == true,
    detailsRevision: (json['details_revision'] as num?)?.toInt() ?? 0,
    permissions: json['permissions'] is List
        ? _strings(json['permissions'])
        : null,
    permissionTemplate: json['permission_template'] as String?,
  );
}

List<String> _strings(Object? value) =>
    (value as List? ?? const []).whereType<String>().toList();

/// One position in a sport's catalog: general (e.g. defender) or
/// detailed with its general [parent] (e.g. centre_back → defender).
class SportPosition {
  const SportPosition({required this.key, required this.level, this.parent});
  final String key, level;
  final String? parent;
  bool get isGeneral => level == 'general';

  factory SportPosition.fromJson(Map<String, dynamic> json) => SportPosition(
    key: json['key'] as String,
    level: json['level'] as String? ?? 'general',
    parent: json['parent'] as String?,
  );
}

class TeamRoles {
  const TeamRoles({
    required this.canManage,
    required this.roles,
    this.sport = 'football',
    this.positionCatalog = const [],
    bool? canEditDetails,
    this.grantable = const [],
    this.canSetSport = false,
  }) : canEditDetails = canEditDetails ?? canManage;

  /// Club administrator: may change which sport the team plays.
  final bool canSetSport;

  /// Manages leaders: adds/changes leader roles and edits permissions.
  final bool canManage;

  /// May edit titles and positions (roster or leader management).
  final bool canEditDetails;

  /// Panel capabilities the viewer holds and can therefore give or remove.
  final List<String> grantable;
  final List<TeamRole> roles;
  final String sport;
  final List<SportPosition> positionCatalog;

  List<String> rolesOf(String personId) => [
    for (final role in roles)
      if (role.personId == personId) role.role,
  ];

  factory TeamRoles.fromJson(Map<String, dynamic> json) => TeamRoles(
    canManage: json['can_manage'] == true,
    canEditDetails: json['can_edit_details'] as bool?,
    canSetSport: json['can_set_sport'] == true,
    grantable: _strings(json['grantable']),
    roles: (json['roles'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TeamRole.fromJson)
        .toList(growable: false),
    sport: json['sport'] as String? ?? 'football',
    positionCatalog: (json['position_catalog'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SportPosition.fromJson)
        .toList(growable: false),
  );
}

/// The team's match format, set under Laget → Redigera lagprofil; unset is
/// 11v11. It also gives a new match its default length in the calendar.
enum MatchFormat {
  v3('3v3', 60, [10, 10, 10]),
  v5('5v5', 60, [15, 15, 15]),
  v7('7v7', 90, [20, 20, 20]),
  v9('9v9', 105, [35, 35]),
  v11('11v11', 120, [45, 45]);

  const MatchFormat(this.key, this.defaultMatchMinutes, this.periodMinutes);
  final String key;

  /// Length of a new match event, warm-up and breaks included.
  final int defaultMatchMinutes;

  /// Default periods in match mode (same as the server's
  /// internal.match_format_period_minutes).
  final List<int> periodMinutes;

  static const fallback = MatchFormat.v11;

  static MatchFormat fromKey(String? key) =>
      values.firstWhere((format) => format.key == key, orElse: () => fallback);
}

class TeamMatchFormat {
  const TeamMatchFormat({
    this.format = MatchFormat.fallback,
    this.isSet = false,
    this.canEdit = false,
  });
  final MatchFormat format;

  /// False while the team still uses the 11v11 default.
  final bool isSet;
  final bool canEdit;

  factory TeamMatchFormat.fromJson(Map<String, dynamic> json) =>
      TeamMatchFormat(
        format: MatchFormat.fromKey(json['effective'] as String?),
        isSet: json['match_format'] != null,
        canEdit: json['can_edit'] == true,
      );
}

/// A leader or functionary elsewhere in the club who could also lead this team.
class LeaderCandidate {
  const LeaderCandidate({
    required this.personId,
    required this.name,
    required this.context,
    this.isSelf = false,
  });
  final String personId, name, context;
  final bool isSelf;

  factory LeaderCandidate.fromJson(Map<String, dynamic> json) =>
      LeaderCandidate(
        personId: json['person_id'] as String,
        name: json['name'] as String? ?? '',
        context: json['context'] as String? ?? '',
        isSelf: json['is_self'] == true,
      );
}

/// Sexteckenskod (2026-12-11): the short code people type, A–Z and 2–9
/// without I, O, 0 and 1. Spaces and dashes are ignored.
String normalizedInvitationCode(String code) =>
    code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

bool isShortInvitationCode(String code) =>
    RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(normalizedInvitationCode(code));

/// The server's check of a short code before it is redeemed.
enum InvitationCodeCheck { valid, invalid, tooMany }

/// A role command the server refused for a known reason
/// (`own_leader_role`, `home_in_other_team`, `stale_role`).
class TeamRoleException implements Exception {
  const TeamRoleException(this.code);
  final String code;
}

/// TEAM-15: sign-up forms shared as links and the details sent through them.
class IntakeOverview {
  const IntakeOverview({
    required this.canManageClub,
    required this.teams,
    required this.forms,
    required this.submissions,
  });
  final bool canManageClub;

  /// Teams the viewer may add people to.
  final List<IntakeTeam> teams;
  final List<IntakeFormLink> forms;
  final List<IntakeSubmission> submissions;

  factory IntakeOverview.fromJson(Map<String, dynamic> json) => IntakeOverview(
    canManageClub: json['can_manage_club'] == true,
    teams: (json['teams'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => IntakeTeam(
            id: item['id'] as String,
            name: item['name'] as String? ?? '',
          ),
        )
        .toList(growable: false),
    forms: (json['forms'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => IntakeFormLink(
            id: item['id'] as String,
            token: item['token'] as String,
            expiresAt: DateTime.parse(item['expires_at'] as String),
            teamId: item['team_id'] as String?,
            teamName: item['team_name'] as String?,
          ),
        )
        .toList(growable: false),
    submissions: (json['submissions'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(IntakeSubmission.fromJson)
        .toList(growable: false),
  );
}

class IntakeTeam {
  const IntakeTeam({required this.id, required this.name});
  final String id, name;
}

class IntakeFormLink {
  const IntakeFormLink({
    required this.id,
    required this.token,
    required this.expiresAt,
    this.teamId,
    this.teamName,
  });
  final String id, token;

  /// The page closes by itself at this time (14 days after creation).
  final DateTime expiresAt;

  /// Null for the club-wide form.
  final String? teamId, teamName;
}

class IntakeSubmission {
  const IntakeSubmission({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.birthDate,
    required this.streetAddress,
    required this.postalCode,
    required this.city,
    required this.createdAt,
    this.teamId,
    this.teamName,
  });
  final String id, fullName, phone, email, streetAddress, postalCode, city;
  final DateTime birthDate, createdAt;

  /// The team whose link was used; null for the club-wide link.
  final String? teamId, teamName;

  factory IntakeSubmission.fromJson(Map<String, dynamic> json) =>
      IntakeSubmission(
        id: json['id'] as String,
        fullName: json['full_name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        birthDate: DateTime.parse(json['birth_date'] as String),
        streetAddress: json['street_address'] as String? ?? '',
        postalCode: json['postal_code'] as String? ?? '',
        city: json['city'] as String? ?? '',
        createdAt: DateTime.parse(json['created_at'] as String),
        teamId: json['team_id'] as String?,
        teamName: json['team_name'] as String?,
      );
}

/// Klubbens roller (decision package 14, ROL-09): every club right given to
/// the club's functionaries, and their board posts, whose rights follow the
/// post. [grantable] is what the viewer may give or take back: a club admin
/// gives the club rights, the economy rights only their holders.
class ClubPermissions {
  const ClubPermissions({required this.grantable, required this.people});
  factory ClubPermissions.fromJson(Map<String, dynamic> json) =>
      ClubPermissions(
        grantable: _strings(json['grantable']).toSet(),
        people: [
          for (final row
              in (json['people'] as List? ?? const []).whereType<Map>())
            ClubPermissionPerson.fromJson(Map<String, dynamic>.from(row)),
        ],
      );
  final Set<String> grantable;
  final List<ClubPermissionPerson> people;

  /// The same list as internal.club_permission_catalog on the server.
  static const areas = [
    'club.admin',
    'club.register.manage',
    'club.teams.read',
    'publication.manage',
    'club.messaging.manage',
    'club.referees.manage',
    'club.referees.pay',
    'club.safeguarding.manage',
    'message.moderate',
    'club.billing.manage',
    'economy.read',
    'economy.post',
    'economy.approve',
  ];
}

/// A running board post: its rights follow the post (styrelseregistret).
class ClubBoardPost {
  const ClubBoardPost({required this.office, required this.capabilities});
  factory ClubBoardPost.fromJson(Map<String, dynamic> json) => ClubBoardPost(
    office: json['office'] as String? ?? '',
    capabilities: _strings(json['capabilities']).toSet(),
  );
  final String office;
  final Set<String> capabilities;
}

class ClubPermissionPerson {
  const ClubPermissionPerson({
    required this.personId,
    required this.name,
    required this.capabilities,
    this.isSelf = false,
    this.board = const [],
  });
  factory ClubPermissionPerson.fromJson(Map<String, dynamic> json) =>
      ClubPermissionPerson(
        personId: json['person_id'] as String,
        name: json['name'] as String? ?? '',
        capabilities: _strings(json['capabilities']).toSet(),
        isSelf: json['is_self'] == true,
        board: [
          for (final row
              in (json['board'] as List? ?? const []).whereType<Map>())
            ClubBoardPost.fromJson(Map<String, dynamic>.from(row)),
        ],
      );
  final String personId, name;
  final Set<String> capabilities;
  final List<ClubBoardPost> board;
  final bool isSelf;
}
