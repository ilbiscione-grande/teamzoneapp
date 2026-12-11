import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/features/membership/club_fees.dart';
import 'package:teamzone_app/src/features/membership/club_register.dart';
import 'package:teamzone_app/src/features/membership/club_register_add.dart';
import 'package:teamzone_app/src/features/membership/membership_models.dart';
import 'package:teamzone_app/src/features/roster/invitation_email.dart';
import 'package:teamzone_app/src/features/roster/roster_models.dart'
    show InvitationEmailOutcome;
import 'package:teamzone_app/src/features/support/support_admin_services.dart';
import 'package:teamzone_app/src/features/support/support_approvals.dart';
import 'package:teamzone_app/src/features/support/support_club_actions.dart';
import 'package:teamzone_app/src/features/support/support_club_services.dart';
import 'package:teamzone_app/src/features/support/support_log_services.dart';
import 'package:teamzone_app/src/features/support/support_tacticsboard_services.dart';
import 'package:teamzone_app/src/features/tacticsboard_seats/tacticsboard_seats.dart';
import 'package:teamzone_app/src/features/support/support_usage_services.dart';

abstract interface class MembershipServices {
  Future<List<ClubTeamSearchResult>> search({required String query});
  Future<List<MembershipApplication>> listMine();
  Future<String> apply({
    required String teamId,
    required MembershipRole role,
    required String idempotencyKey,
  });
  Future<void> withdraw({
    required String applicationId,
    required String idempotencyKey,
  });
  Future<List<MembershipReviewItem>> listPendingReviews({
    required String clubId,
    String? teamId,
  });
  Future<void> decide({
    required String applicationId,
    required bool approve,
    MembershipRole? approvedRole,
    required String idempotencyKey,
  });
  Future<ClubCreationResult> createClubWithFirstTeam({
    required String clubName,
    required String teamName,
    String? teamRole,
    required String idempotencyKey,
  });
  Future<String> createTeam({
    required String clubId,
    required String teamName,
    String? teamRole,
    required String idempotencyKey,
  });
  Future<String> requestTeamCreation({
    required String clubId,
    required String sourceAssignmentId,
    required String teamName,
    required String idempotencyKey,
  });
  Future<List<TeamCreationRequest>> listTeamCreationRequests({
    required String clubId,
  });
  Future<void> decideTeamCreationRequest({
    required String requestId,
    required bool approve,
    required int expectedRevision,
    required String idempotencyKey,
  });
  Future<ClubNameCheck> checkClubName({required String name});
  Future<String> submitProtectedNameSupportCase({
    required String clubName,
    required String teamName,
    required String message,
    required String idempotencyKey,
  });
  Future<bool> isSupportAdmin();
  Future<List<ProtectedNameSupportCase>> listProtectedNameSupportCases({
    String? status,
  });
  Future<List<ProtectedNameSupportCase>> listMyProtectedNameSupportCases();
  Future<List<ProtectedNameSupportMessage>> listProtectedNameSupportMessages({
    required String caseId,
  });
  Future<void> markProtectedNameSupportCaseRead({required String caseId});
  Future<StagedProtectedNameSupportFile> stageProtectedNameSupportFile({
    required String caseId,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  });
  Future<String> protectedNameSupportFileUrl({required String fileId});
  Future<String> sendProtectedNameSupportMessage({
    required String caseId,
    required String body,
    required bool asSupport,
    required String idempotencyKey,
    List<String> stagedFileIds = const [],
  });
  Future<int> updateProtectedNameSupportCase({
    required String caseId,
    required String status,
    required String resolutionNote,
    required int expectedRevision,
    required String idempotencyKey,
  });
  Future<List<GlobalPersonErasureCase>> listGlobalPersonErasureCases();
  Future<String> decideGlobalPersonErasure({
    required String requestId,
    required bool approve,
    required String reason,
  });
  Future<String> requestClubVerification({
    required String clubId,
    required String evidenceSummary,
    required String idempotencyKey,
  });
  Future<ClubVerificationStatus> getClubVerificationStatus({
    required String clubId,
  });
  Future<List<ClubVerificationRequest>> listClubVerificationRequests({
    String? status,
  });
  Future<int> decideClubVerificationRequest({
    required String requestId,
    required bool approve,
    required String decisionReason,
    required int expectedRevision,
    required String idempotencyKey,
  });
}

class UnconfiguredMembershipServices implements MembershipServices {
  const UnconfiguredMembershipServices();

  @override
  Future<List<ClubTeamSearchResult>> search({required String query}) async =>
      const [];

  @override
  Future<List<MembershipApplication>> listMine() async => const [];

  @override
  Future<String> apply({
    required String teamId,
    required MembershipRole role,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<void> withdraw({
    required String applicationId,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<List<MembershipReviewItem>> listPendingReviews({
    required String clubId,
    String? teamId,
  }) async => const [];

  @override
  Future<void> decide({
    required String applicationId,
    required bool approve,
    MembershipRole? approvedRole,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<ClubCreationResult> createClubWithFirstTeam({
    required String clubName,
    required String teamName,
    String? teamRole,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<String> createTeam({
    required String clubId,
    required String teamName,
    String? teamRole,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));
  @override
  Future<String> requestTeamCreation({
    required String clubId,
    required String sourceAssignmentId,
    required String teamName,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));
  @override
  Future<List<TeamCreationRequest>> listTeamCreationRequests({
    required String clubId,
  }) async => const [];
  @override
  Future<void> decideTeamCreationRequest({
    required String requestId,
    required bool approve,
    required int expectedRevision,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<ClubNameCheck> checkClubName({required String name}) =>
      Future.error(StateError('Supabase is not configured.'));

  @override
  Future<String> submitProtectedNameSupportCase({
    required String clubName,
    required String teamName,
    required String message,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<bool> isSupportAdmin() async => false;

  @override
  Future<List<ProtectedNameSupportCase>> listProtectedNameSupportCases({
    String? status,
  }) async => const [];

  @override
  Future<List<ProtectedNameSupportCase>>
  listMyProtectedNameSupportCases() async => const [];

  @override
  Future<List<ProtectedNameSupportMessage>> listProtectedNameSupportMessages({
    required String caseId,
  }) async => const [];

  @override
  Future<void> markProtectedNameSupportCaseRead({
    required String caseId,
  }) async {}

  @override
  Future<StagedProtectedNameSupportFile> stageProtectedNameSupportFile({
    required String caseId,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<String> protectedNameSupportFileUrl({required String fileId}) =>
      Future.error(StateError('Supabase is not configured.'));

  @override
  Future<String> sendProtectedNameSupportMessage({
    required String caseId,
    required String body,
    required bool asSupport,
    required String idempotencyKey,
    List<String> stagedFileIds = const [],
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<int> updateProtectedNameSupportCase({
    required String caseId,
    required String status,
    required String resolutionNote,
    required int expectedRevision,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<List<GlobalPersonErasureCase>> listGlobalPersonErasureCases() async =>
      const [];

  @override
  Future<String> decideGlobalPersonErasure({
    required String requestId,
    required bool approve,
    required String reason,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<String> requestClubVerification({
    required String clubId,
    required String evidenceSummary,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<ClubVerificationStatus> getClubVerificationStatus({
    required String clubId,
  }) => Future.error(StateError('Supabase is not configured.'));

  @override
  Future<List<ClubVerificationRequest>> listClubVerificationRequests({
    String? status,
  }) async => const [];

  @override
  Future<int> decideClubVerificationRequest({
    required String requestId,
    required bool approve,
    required String decisionReason,
    required int expectedRevision,
    required String idempotencyKey,
  }) => Future.error(StateError('Supabase is not configured.'));
}

/// Applying to the club itself, and its codes (2026-11-11).
abstract interface class ClubJoinServices {
  /// [role]: member or clubFunctionary. Returns the application id.
  Future<String> applyToClub({
    required String clubId,
    required MembershipRole role,
    required String idempotencyKey,
  });

  Future<List<ClubJoinCode>> listClubCodes(String clubId);

  /// Creates a club code from [token]; returns its id.
  Future<String> issueClubCode({
    required String clubId,
    required MembershipRole role,
    required String token,
    required DateTime expiresAt,
    required String idempotencyKey,
  });

  Future<String> revealClubCode(String codeId);

  /// The club's active teams, to place an applicant in on approval.
  Future<List<({String id, String name})>> listClubTeams(String clubId);

  /// Approves into [teamId], or into the club without a team when
  /// [toClub]; only the club admin moves an application (2026-11-11).
  Future<void> approvePlaced({
    required String applicationId,
    required MembershipRole role,
    String? teamId,
    bool toClub = false,
    required String idempotencyKey,
  });
}

/// The signed-in person names themself before applying (2026-11-11): a
/// reviewer could not tell who "Ny användare" was.
abstract interface class DisplayNameServices {
  /// Returns the name as saved (trimmed, 2–80 characters).
  Future<String> setMyDisplayName(String name);
}

class SupabaseMembershipServices
    implements
        MembershipServices,
        ClubRegisterServices,
        ClubFeesProvider,
        DisplayNameServices,
        ClubJoinServices,
        SupportClubServices,
        SupportUsageServices,
        SupportAdminServices,
        SupportApprovalServices,
        SupportClubActionServices,
        SupportUsageDetailServices,
        SupportTacticsboardServices,
        SupportTacticsboardSeatServices,
        SupportLogServices {
  const SupabaseMembershipServices(this._client);

  final SupabaseClient _client;

  @override
  ClubFeeServices get clubFees => SupabaseClubFees(_client);

  @override
  Future<List<SupportClubSummary>> listClubsForSupport() =>
      fetchClubsForSupport(_client);

  @override
  Future<SupportClubDetail> getClubForSupport({required String clubId}) =>
      fetchClubForSupport(_client, clubId);

  @override
  Future<PlatformUsage> getPlatformUsage({int periodDays = 30}) =>
      fetchPlatformUsage(_client, periodDays);

  @override
  Future<UsageDetail> getUsageDetail({
    required String metric,
    required String item,
    int periodDays = 30,
  }) => fetchUsageDetail(_client, metric, item, periodDays);

  @override
  Future<TacticsboardUsage> getTacticsboardUsage({int periodDays = 30}) =>
      fetchTacticsboardUsage(_client, periodDays);

  @override
  Future<TacticsboardSeats> getClubTacticsboardSeats(String clubId) =>
      fetchClubTacticsboardSeats(_client, clubId);

  @override
  Future<TacticsboardSeats> setClubTacticsboardSeats({
    required String clubId,
    required int seats,
    required String reason,
  }) => sendSupportTacticsboardSeats(
    _client,
    clubId: clubId,
    seats: seats,
    reason: reason,
  );

  @override
  Future<List<TacticsboardSeatClub>> listTacticsboardSeatClubs() =>
      fetchTacticsboardSeatClubs(_client);

  @override
  Future<SupportLogPage> listSupportActions({
    String? area,
    bool includeViews = false,
    DateTime? before,
  }) => fetchSupportActions(
    _client,
    area: area,
    includeViews: includeViews,
    before: before,
  );

  @override
  Future<List<SupportAdmin>> listSupportAdmins() => fetchSupportAdmins(_client);

  @override
  Future<bool> grantSupportAdmin({
    required String email,
    required String reason,
  }) => sendGrantSupportAdmin(_client, email, reason);

  @override
  Future<List<SupportApproval>> listSupportApprovals() =>
      fetchSupportApprovals(_client);

  @override
  Future<void> decideSupportApproval({
    required String requestId,
    required String decision,
  }) => sendDecideSupportApproval(_client, requestId, decision);

  @override
  Future<void> revokeSupportAdmin({
    required String profileId,
    required String reason,
  }) => sendRevokeSupportAdmin(_client, profileId, reason);

  @override
  Future<void> grantClubAdmin({
    required String clubId,
    required String personId,
    required String reason,
  }) => sendSupportGrantClubAdmin(_client, clubId, personId, reason);

  @override
  Future<bool> removeClubAdmin({
    required String clubId,
    required String personId,
    required String reason,
  }) => sendSupportRemoveClubAdmin(_client, clubId, personId, reason);

  @override
  Future<bool> resolveBoardChange({
    required String changeId,
    required bool apply,
    required String reason,
  }) => sendSupportResolveBoardChange(_client, changeId, apply, reason);

  @override
  Future<String> applyToClub({
    required String clubId,
    required MembershipRole role,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'request_club_membership',
          params: {
            'target_club_id': clubId,
            'requested_role': role.wireName,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) throw const FormatException('Invalid application.');
    return value;
  }

  @override
  Future<List<ClubJoinCode>> listClubCodes(String clubId) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_club_join_codes',
          params: {'target_club_id': clubId},
        );
    if (value is! List) throw const FormatException('Invalid club codes.');
    return value
        .whereType<Map<String, dynamic>>()
        .map(ClubJoinCode.fromJson)
        .toList(growable: false);
  }

  @override
  Future<String> issueClubCode({
    required String clubId,
    required MembershipRole role,
    required String token,
    required DateTime expiresAt,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'issue_team_join_code',
          params: {
            'target_club_id': clubId,
            'target_team_id': null,
            'requested_role': role.wireName,
            'raw_token': token,
            'expires_at': expiresAt.toUtc().toIso8601String(),
            'max_uses': 500,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) throw const FormatException('Invalid club code.');
    return value;
  }

  @override
  Future<List<({String id, String name})>> listClubTeams(String clubId) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_club_teams_for_review',
          params: {'target_club_id': clubId},
        );
    if (value is! List) throw const FormatException('Invalid teams.');
    return [
      for (final team in value.whereType<Map<String, dynamic>>())
        (id: team['team_id'] as String, name: team['name'] as String),
    ];
  }

  @override
  Future<void> approvePlaced({
    required String applicationId,
    required MembershipRole role,
    String? teamId,
    bool toClub = false,
    required String idempotencyKey,
  }) async {
    await _client
        .schema('api')
        .rpc<Object?>(
          'decide_membership_application_v3',
          params: {
            'application_id': applicationId,
            'decision': 'approved',
            'approved_role': role.wireName,
            'target_team_id': teamId,
            'to_club': toClub,
            'idempotency_key': idempotencyKey,
          },
        );
  }

  @override
  Future<String> revealClubCode(String codeId) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>('reveal_team_join_code', params: {'code_id': codeId});
    if (value is! String || value.length < 32) {
      throw const FormatException('Club code response is invalid.');
    }
    return value;
  }

  @override
  Future<String> setMyDisplayName(String name) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'set_my_display_name',
          params: {'new_display_name': name},
        );
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid profile response.');
    }
    return value['display_name'] as String;
  }

  @override
  Future<String?> setClubPersonEmail({
    required String clubId,
    required String personId,
    required String email,
  }) => setClubPersonEmailWith(
    _client,
    clubId: clubId,
    personId: personId,
    email: email,
  );

  @override
  Future<String> createClubPerson({
    required String clubId,
    required String name,
    String? email,
    required List<String> clubRoles,
    required List<String> leaderTeamIds,
    String? leaderTitle,
    required String idempotencyKey,
  }) => createClubPersonWith(
    _client,
    clubId: clubId,
    name: name,
    email: email,
    clubRoles: clubRoles,
    leaderTeamIds: leaderTeamIds,
    leaderTitle: leaderTitle,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<String> issueClubPersonInvitation({
    required String personId,
    required String email,
  }) =>
      issueClubPersonInvitationWith(_client, personId: personId, email: email);

  @override
  Future<InvitationEmailOutcome> mailClubPersonInvitation({
    required String personId,
    required String email,
  }) => issueMailedInvitationWith(
    _client,
    kind: 'targeted',
    personId: personId,
    email: email,
  );

  @override
  Future<void> setClubRole({
    required String clubId,
    required String personId,
    required String role,
    required bool active,
    required String idempotencyKey,
  }) => setClubRoleWith(
    _client,
    clubId: clubId,
    personId: personId,
    role: role,
    active: active,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<void> setTeamRole({
    required String clubId,
    required String teamId,
    required String personId,
    String? fromRole,
    String? toRole,
    required String idempotencyKey,
  }) => setTeamRoleWith(
    _client,
    clubId: clubId,
    teamId: teamId,
    personId: personId,
    fromRole: fromRole,
    toRole: toRole,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<void> setTeamPlayerRoles({
    required String clubId,
    required String teamId,
    required String personId,
    String? captainRole,
    required bool playerCouncil,
    required String idempotencyKey,
  }) => setTeamPlayerRolesWith(
    _client,
    clubId: clubId,
    teamId: teamId,
    personId: personId,
    captainRole: captainRole,
    playerCouncil: playerCouncil,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<ClubRegister> loadClubRegister(String clubId) =>
      loadClubRegisterFrom(_client, clubId);

  @override
  Future<void> setClubMembership({
    required String clubId,
    required String personId,
    required bool isMember,
    required String? category,
    required int expectedRevision,
    required String idempotencyKey,
  }) => setClubMembershipWith(
    _client,
    clubId: clubId,
    personId: personId,
    isMember: isMember,
    category: category,
    expectedRevision: expectedRevision,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<List<ClubTeamSearchResult>> search({required String query}) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'search_joinable_club_teams',
          params: {'search_query': query},
        );
    if (value is! List) throw const FormatException('Invalid search response.');
    return value
        .whereType<Map<String, dynamic>>()
        .map(ClubTeamSearchResult.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<MembershipApplication>> listMine() async {
    final value = await _client
        .schema('api')
        .rpc<Object?>('list_my_membership_applications');
    if (value is! List) {
      throw const FormatException('Invalid application list.');
    }
    return value
        .whereType<Map<String, dynamic>>()
        .map(MembershipApplication.fromJson)
        .toList(growable: false);
  }

  @override
  Future<String> apply({
    required String teamId,
    required MembershipRole role,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'request_team_membership',
          params: {
            'target_team_id': teamId,
            'requested_role': role.wireName,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) {
      throw const FormatException('Invalid application response.');
    }
    return value;
  }

  @override
  Future<void> withdraw({
    required String applicationId,
    required String idempotencyKey,
  }) async {
    await _client
        .schema('api')
        .rpc<Object?>(
          'withdraw_membership_application',
          params: {
            'application_id': applicationId,
            'idempotency_key': idempotencyKey,
          },
        );
  }

  @override
  Future<List<MembershipReviewItem>> listPendingReviews({
    required String clubId,
    String? teamId,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_pending_membership_applications',
          params: {'target_club_id': clubId, 'target_team_id': teamId},
        );
    if (value is! List) {
      throw const FormatException('Invalid review queue.');
    }
    return value
        .whereType<Map<String, dynamic>>()
        .map(MembershipReviewItem.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> decide({
    required String applicationId,
    required bool approve,
    MembershipRole? approvedRole,
    required String idempotencyKey,
  }) async {
    await _client
        .schema('api')
        .rpc<Object?>(
          'decide_membership_application_v2',
          params: {
            'application_id': applicationId,
            'decision': approve ? 'approved' : 'rejected',
            'approved_role': approve ? approvedRole?.wireName : null,
            'idempotency_key': idempotencyKey,
          },
        );
  }

  @override
  Future<ClubCreationResult> createClubWithFirstTeam({
    required String clubName,
    required String teamName,
    String? teamRole,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'create_club_with_first_team_v2',
          params: {
            'club_name': clubName,
            'team_name': teamName,
            'team_role': teamRole,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid club creation response.');
    }
    return ClubCreationResult.fromJson(value);
  }

  @override
  Future<String> createTeam({
    required String clubId,
    required String teamName,
    String? teamRole,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'create_team_in_club_v2',
          params: {
            'target_club_id': clubId,
            'team_name': teamName,
            'team_role': teamRole,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) throw const FormatException('Invalid team response.');
    return value;
  }

  @override
  Future<String> requestTeamCreation({
    required String clubId,
    required String sourceAssignmentId,
    required String teamName,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'request_team_creation',
          params: {
            'target_club_id': clubId,
            'source_assignment_id': sourceAssignmentId,
            'team_name': teamName,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) {
      throw const FormatException('Invalid request response.');
    }
    return value;
  }

  @override
  Future<List<TeamCreationRequest>> listTeamCreationRequests({
    required String clubId,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_team_creation_requests',
          params: {'target_club_id': clubId},
        );
    if (value is! List) throw const FormatException('Invalid request list.');
    return value
        .whereType<Map<String, dynamic>>()
        .map(TeamCreationRequest.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> decideTeamCreationRequest({
    required String requestId,
    required bool approve,
    required int expectedRevision,
    required String idempotencyKey,
  }) async {
    await _client
        .schema('api')
        .rpc<Object?>(
          'decide_team_creation_request',
          params: {
            'request_id': requestId,
            'decision': approve ? 'approved' : 'rejected',
            'expected_revision': expectedRevision,
            'idempotency_key': idempotencyKey,
          },
        );
  }

  @override
  Future<ClubNameCheck> checkClubName({required String name}) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>('check_club_name', params: {'candidate_name': name});
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid club name check.');
    }
    return ClubNameCheck.fromJson(value);
  }

  @override
  Future<String> submitProtectedNameSupportCase({
    required String clubName,
    required String teamName,
    required String message,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'submit_protected_name_support_case',
          params: {
            'candidate_club_name': clubName,
            'candidate_team_name': teamName,
            'message': message,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) {
      throw const FormatException('Invalid support case response.');
    }
    return value;
  }

  @override
  Future<bool> isSupportAdmin() async {
    final value = await _client.schema('api').rpc<Object?>('is_support_admin');
    return value == true;
  }

  @override
  Future<List<ProtectedNameSupportCase>> listProtectedNameSupportCases({
    String? status,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_protected_name_support_cases',
          params: {'requested_status': status},
        );
    if (value is! List) throw const FormatException('Invalid support queue.');
    return value
        .whereType<Map<String, dynamic>>()
        .map(ProtectedNameSupportCase.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<ProtectedNameSupportCase>>
  listMyProtectedNameSupportCases() async {
    final value = await _client
        .schema('api')
        .rpc<Object?>('list_my_protected_name_support_case_details');
    if (value is! List) throw const FormatException('Invalid support cases.');
    return value
        .whereType<Map<String, dynamic>>()
        .map(ProtectedNameSupportCase.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<ProtectedNameSupportMessage>> listProtectedNameSupportMessages({
    required String caseId,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_protected_name_support_messages',
          params: {'target_case_id': caseId},
        );
    if (value is! List) throw const FormatException('Invalid support thread.');
    return value
        .whereType<Map<String, dynamic>>()
        .map(ProtectedNameSupportMessage.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> markProtectedNameSupportCaseRead({
    required String caseId,
  }) async {
    await _client
        .schema('api')
        .rpc<Object?>(
          'mark_protected_name_support_case_read',
          params: {'target_case_id': caseId},
        );
  }

  @override
  Future<StagedProtectedNameSupportFile> stageProtectedNameSupportFile({
    required String caseId,
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'stage_protected_name_support_file',
          params: {
            'target_case_id': caseId,
            'file_name': name,
            'mime_type': mimeType,
            'size_bytes': bytes.length,
          },
        );
    if (value is! Map) {
      throw const FormatException('Invalid staged support file.');
    }
    final staged = StagedProtectedNameSupportFile.fromJson(
      Map<String, dynamic>.from(value),
    );
    await _client.storage
        .from(staged.bucket)
        .uploadBinary(
          staged.objectKey,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );
    return staged;
  }

  @override
  Future<String> protectedNameSupportFileUrl({required String fileId}) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'authorize_protected_name_support_file',
          params: {'target_file_id': fileId},
        );
    if (value is! Map) {
      throw const FormatException('Invalid support file authorization.');
    }
    final row = Map<String, dynamic>.from(value);
    final bucket = row['bucket_id'] as String?;
    final objectKey = row['object_key'] as String?;
    final expiresIn = (row['expires_in_seconds'] as num?)?.toInt() ?? 120;
    if (bucket != 'support-case-files' || objectKey == null) {
      throw const FormatException('Invalid support file authorization.');
    }
    return _client.storage
        .from('support-case-files')
        .createSignedUrl(objectKey, expiresIn.clamp(30, 300).toInt());
  }

  @override
  Future<String> sendProtectedNameSupportMessage({
    required String caseId,
    required String body,
    required bool asSupport,
    required String idempotencyKey,
    List<String> stagedFileIds = const [],
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'send_protected_name_support_message_v2',
          params: {
            'target_case_id': caseId,
            'message_body': body,
            'send_as_support': asSupport,
            'idempotency_key': idempotencyKey,
            'staged_file_ids': stagedFileIds,
          },
        );
    if (value is! String) {
      throw const FormatException('Invalid support message response.');
    }
    return value;
  }

  @override
  Future<int> updateProtectedNameSupportCase({
    required String caseId,
    required String status,
    required String resolutionNote,
    required int expectedRevision,
    required String idempotencyKey,
  }) async {
    if (status == 'approved') {
      final value = await _client
          .schema('api')
          .rpc<Object?>(
            'approve_protected_name_support_case',
            params: {
              'target_case_id': caseId,
              'case_resolution_note': resolutionNote,
              'expected_revision': expectedRevision,
              'idempotency_key': idempotencyKey,
            },
          );
      if (value is! num) {
        throw const FormatException('Invalid protected-name approval.');
      }
      return value.toInt();
    }
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'update_protected_name_support_case',
          params: {
            'target_case_id': caseId,
            'new_status': status,
            'case_resolution_note': resolutionNote,
            'expected_revision': expectedRevision,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! num) throw const FormatException('Invalid support update.');
    return value.toInt();
  }

  @override
  Future<List<GlobalPersonErasureCase>> listGlobalPersonErasureCases() async {
    final value = await _client
        .schema('api')
        .rpc<Object?>('list_global_person_erasure_cases');
    if (value is! List) {
      throw const FormatException('Invalid person erasure queue.');
    }
    return value
        .whereType<Map<String, dynamic>>()
        .map(GlobalPersonErasureCase.fromJson)
        .toList(growable: false);
  }

  @override
  Future<String> decideGlobalPersonErasure({
    required String requestId,
    required bool approve,
    required String reason,
  }) async {
    final response = await _client.functions.invoke(
      'person-erasure-worker',
      body: {
        'requestId': requestId,
        'decision': approve ? 'approved' : 'rejected',
        'reason': reason,
      },
    );
    final value = response.data;
    if (response.status != 200 || value is! Map || value['state'] is! String) {
      throw StateError('Person erasure decision failed.');
    }
    return value['state']! as String;
  }

  @override
  Future<String> requestClubVerification({
    required String clubId,
    required String evidenceSummary,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'request_club_verification',
          params: {
            'target_club_id': clubId,
            'evidence_summary': evidenceSummary,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! String) {
      throw const FormatException('Invalid verification request.');
    }
    return value;
  }

  @override
  Future<ClubVerificationStatus> getClubVerificationStatus({
    required String clubId,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'get_club_verification_status',
          params: {'target_club_id': clubId},
        );
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid verification status.');
    }
    return ClubVerificationStatus.fromJson(value);
  }

  @override
  Future<List<ClubVerificationRequest>> listClubVerificationRequests({
    String? status,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'list_club_verification_requests',
          params: {'requested_status': status},
        );
    if (value is! List) {
      throw const FormatException('Invalid club verification queue.');
    }
    return value
        .whereType<Map<String, dynamic>>()
        .map(ClubVerificationRequest.fromJson)
        .toList(growable: false);
  }

  @override
  Future<int> decideClubVerificationRequest({
    required String requestId,
    required bool approve,
    required String decisionReason,
    required int expectedRevision,
    required String idempotencyKey,
  }) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>(
          'decide_club_verification_request',
          params: {
            'target_request_id': requestId,
            'approve': approve,
            'case_decision_reason': decisionReason,
            'expected_revision': expectedRevision,
            'idempotency_key': idempotencyKey,
          },
        );
    if (value is! num) {
      throw const FormatException('Invalid club verification decision.');
    }
    return value.toInt();
  }
}
