import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/features/roster/roster_models.dart';
import 'package:teamzone_app/src/features/roster/roster_services.dart';

// Inbjudan och konto i truppen (2026-12-12): icons after the names, the
// invitation's time, and a reminder 24 hours after the last mail.
void main() {
  testWidgets('the squad shows accounts and waiting invitations', (
    tester,
  ) async {
    final roster = _Roster(
      access: [
        const RosterMemberAccess(personId: 'ada', accountLinked: true),
        RosterMemberAccess(
          personId: 'bo',
          accountLinked: false,
          inviteId: 'invite-bo',
          invitedAt: DateTime.utc(2026, 12, 10, 9, 23),
          expiresAt: DateTime.now().add(const Duration(days: 5)),
          canRemind: true,
        ),
        RosterMemberAccess(
          personId: 'lars',
          accountLinked: false,
          inviteId: 'invite-lars',
          invitedAt: DateTime.now().subtract(const Duration(hours: 2)),
          expiresAt: DateTime.now().add(const Duration(days: 6)),
          remindAfter: DateTime.now().add(const Duration(hours: 22)),
        ),
      ],
    );
    await _openRoster(tester, roster);

    expect(find.byKey(const ValueKey('roster-account-ada')), findsOneWidget);
    expect(find.byKey(const ValueKey('roster-invited-ada')), findsNothing);
    expect(find.byKey(const ValueKey('roster-invited-bo')), findsOneWidget);
    // Leaders get the icons too.
    expect(find.byKey(const ValueKey('roster-invited-lars')), findsOneWidget);
    expect(find.byTooltip(RegExp(r'^Inbjudan skickad ')).evaluate().length, 2);

    // Too early for a reminder: the dialog says from when.
    await tester.tap(find.byKey(const ValueKey('roster-invited-lars')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Du kan skicka en påminnelse från'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text('Skicka påminnelse'),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Stäng'));
    await tester.pumpAndSettle();

    // After 24 hours a reminder goes out from the icon.
    await tester.tap(find.byKey(const ValueKey('roster-invited-bo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Inbjudan skickad'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('roster-invitation-remind')));
    await tester.pumpAndSettle();
    expect(roster.reminded, ['invite-bo']);
    expect(find.text('Påminnelsen är skickad.'), findsOneWidget);
    // The list is read again after the reminder.
    expect(roster.accessLoads, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refused reminder explains why and keeps the dialog', (
    tester,
  ) async {
    final roster = _Roster(
      remindOutcome: InvitationEmailOutcome.tooSoon,
      access: [
        RosterMemberAccess(
          personId: 'bo',
          accountLinked: false,
          inviteId: 'invite-bo',
          invitedAt: DateTime.now().subtract(const Duration(days: 2)),
          expiresAt: DateTime.now().add(const Duration(days: 5)),
          canRemind: true,
        ),
      ],
    );
    await _openRoster(tester, roster);
    await tester.tap(find.byKey(const ValueKey('roster-invited-bo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('roster-invitation-remind')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Du kan skicka en påminnelse tidigast 24 timmar efter den senaste.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  test('reminders wait 24 hours and only the server may issue them', () {
    final sql = File(
      'supabase/migrations/20270608090000_roster_member_access.sql',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    expect(sql, contains("interval '24 hours'"));
    expect(sql, contains("raise exception 'too_soon'"));
    // A new mailed invitation to the previous address, with its checks.
    expect(
      sql,
      contains("api.issue_mailed_invitation(actor_profile_id, 'targeted'"),
    );
    expect(
      sql,
      contains(
        'grant execute on function api.issue_reminder_invitation(uuid, uuid, text) to service_role',
      ),
    );
    expect(sql, contains("'team.roster.manage'"));
  });

  testWidgets('people who may not invite see no icons', (tester) async {
    final roster = _Roster(
      access: [const RosterMemberAccess(personId: 'ada', accountLinked: true)],
    );
    await _openRoster(tester, roster, identity: const _Identity(manage: false));
    expect(find.byKey(const ValueKey('roster-account-ada')), findsNothing);
    expect(roster.accessLoads, 0);
  });
}

Future<void> _openRoster(
  WidgetTester tester,
  _Roster roster, {
  IdentityServices identity = const _Identity(),
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    TeamZoneApp(
      environment: const AppEnvironment(name: 'team10'),
      locale: const Locale('sv'),
      services: AppServices(
        identity: identity,
        roster: roster,
        isConfigured: true,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Laget'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: find.byType(TabBar), matching: find.text('Trupp')),
  );
  await tester.pumpAndSettle();
}

const _people = [
  RosterPersonSummary(
    id: 'ada',
    displayName: 'Ada Spelare',
    teamId: 'team',
    teamName: 'F2012',
    assignmentState: 'active',
    safeguardingRequired: false,
    accountLinked: true,
  ),
  RosterPersonSummary(
    id: 'bo',
    displayName: 'Bo Spelare',
    teamId: 'team',
    teamName: 'F2012',
    assignmentState: 'active',
    safeguardingRequired: false,
  ),
];

const _roles = [
  TeamRole(personId: 'lars', name: 'Lars Ledare', role: 'leader'),
  TeamRole(personId: 'ada', name: 'Ada Spelare', role: 'player'),
  TeamRole(personId: 'bo', name: 'Bo Spelare', role: 'player'),
];

class _Roster extends UnconfiguredRosterServices {
  _Roster({
    required this.access,
    this.remindOutcome = InvitationEmailOutcome.sent,
  });

  final List<RosterMemberAccess> access;
  final InvitationEmailOutcome remindOutcome;
  final reminded = <String>[];
  var accessLoads = 0;

  @override
  Future<TeamOverview> getTeamOverview({required String teamId}) async =>
      TeamOverview(
        teamId: teamId,
        clubId: 'club',
        teamName: 'F2012',
        clubName: 'Testklubben',
        leaders: const [
          TeamLeaderSummary(personId: 'lars', displayName: 'Lars Ledare'),
        ],
        memberCount: _people.length,
        canManage: true,
        activeInvitationCount: 0,
        pendingApplicationCount: 0,
      );

  @override
  Future<List<RosterPersonSummary>> listPeople({
    required String clubId,
    String? teamId,
  }) async => _people;

  @override
  Future<TeamRoles> listTeamRoles({
    required String clubId,
    required String teamId,
  }) async => const TeamRoles(canManage: true, roles: _roles);

  @override
  Future<List<RosterMemberAccess>> listTeamMemberAccess({
    required String clubId,
    required String teamId,
  }) async {
    accessLoads++;
    return access;
  }

  @override
  Future<InvitationEmailOutcome> remindInvitation({
    required String inviteId,
  }) async {
    reminded.add(inviteId);
    return remindOutcome;
  }
}

class _Identity implements IdentityServices {
  const _Identity({this.manage = true});
  final bool manage;
  @override
  SessionStatus get sessionStatus => SessionStatus.authenticated;
  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();
  @override
  Future<TeamZoneProfile> getProfile() async =>
      const TeamZoneProfile(id: 'profile', displayName: 'Test', locale: 'sv');
  @override
  Future<List<TeamZoneContext>> getContexts() async => [
    TeamZoneContext(
      id: 'context',
      clubId: 'club',
      clubName: 'Testklubben',
      teamId: 'team',
      teamName: 'F2012',
      rolePackage: manage ? 'club_functionary' : 'player',
      capabilities: manage
          ? const {'team.read', 'team.roster.view', 'club.admin'}
          : const {'team.read', 'team.roster.view'},
    ),
  ];
  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> signOut() async {}
}
