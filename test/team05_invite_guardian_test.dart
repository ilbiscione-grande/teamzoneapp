import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/features/roster/roster_models.dart';
import 'package:teamzone_app/src/features/roster/roster_services.dart';

void main() {
  testWidgets('leader sees invitation status and can revoke an issued code', (
    tester,
  ) async {
    final roster = _Roster();
    await tester.pumpWidget(_app(roster));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laget'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Trupp')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('team-tab-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-tab-settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('team-settings-invitations')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-settings-invitations')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktiva inbjudningar och koder'));
    await tester.pumpAndSettle();
    expect(find.text('F2012 · player'), findsOneWidget);
    expect(find.text('Aktiva inbjudningar'), findsOneWidget);
    expect(find.text('Tidigare inbjudningar'), findsOneWidget);
    expect(find.text('Återkallad'), findsOneWidget);
    expect(find.byTooltip('Återkalla'), findsOneWidget);
    await tester.tap(find.byTooltip('Återkalla'));
    await tester.pumpAndSettle();
    expect(roster.revokeCalls, 1);
  });

  testWidgets('team code creates a reviewed membership application', (
    tester,
  ) async {
    final roster = _Roster();
    await tester.pumpWidget(_app(roster));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer-my-zone')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('my-zone-use-code')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _textFieldWithLabel('Säker inbjudningskod'),
      'a' * 40,
    );
    await tester.tap(find.text('Acceptera'));
    await tester.pumpAndSettle();
    expect(roster.claimCodeCalls, 1);
    expect(find.text('Medlemsansökan har skapats.'), findsOneWidget);
  });

  testWidgets('leader can reveal and copy a recoverable team code', (
    tester,
  ) async {
    final roster = _Roster();
    await tester.pumpWidget(_app(roster));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laget'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Trupp')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('team-tab-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-tab-settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('team-settings-invitations')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-settings-invitations')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktiva inbjudningar och koder'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Visa kod'));
    await tester.pumpAndSettle();
    expect(roster.revealCodeCalls, 1);
    expect(find.text('r' * 64), findsOneWidget);
    expect(find.text('Kopiera'), findsOneWidget);
  });

  testWidgets('guardian invite explains when no child is eligible', (
    tester,
  ) async {
    final roster = _Roster();
    await tester.pumpWidget(_app(roster));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laget'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Trupp')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('team-tab-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-tab-settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('team-settings-invitations')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-settings-invitations')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Koppla vårdnadshavare'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Inga barn i truppen är markerade som i behov av '
        'vårdnadshavarkoppling än. Öppna barnets personuppgifter och slå '
        'på "Behöver vårdnadshavarkoppling" innan du fortsätter här.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'targeted invite prefills the registered email, validates it and mails it',
    (tester) async {
      final roster = _Roster();
      await tester.pumpWidget(_app(roster));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Laget'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text('Trupp')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('team-tab-settings')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('team-tab-settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('team-settings-invitations')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('team-settings-invitations')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bjud in spelare eller ledare'));
      await tester.pumpAndSettle();
      // The person's registered e-mail is filled in.
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('invitation-targeted-email')),
            )
            .controller!
            .text,
        'registrerad@example.com',
      );
      // A leader without an account is listed too and can be picked.
      await tester.tap(find.text('Testperson'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ass Tränare · Ledare').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        _textFieldWithLabel('Mottagarens e-post'),
        'ogiltig',
      );
      await tester.tap(find.text('Nästa'));
      await tester.pumpAndSettle();
      expect(find.text('Ange en giltig e-postadress.'), findsOneWidget);
      expect(find.text('Bjud in spelare eller ledare'), findsOneWidget);
      expect(roster.targetedInviteCalls, 0);
      await tester.enterText(
        _textFieldWithLabel('Mottagarens e-post'),
        'test@example.com',
      );
      await tester.tap(find.text('Nästa'));
      await tester.pumpAndSettle();
      expect(
        find.text('TeamZone mejlar inbjudan till test@example.com.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Skapa och skicka'));
      await tester.pumpAndSettle();
      // TeamZone makes and mails the code: the leader does not see it.
      expect(roster.issuedMailed, ['targeted leader test@example.com']);
      expect(roster.targetedInviteCalls, 0);
      expect(find.text('Inbjudan är skickad'), findsOneWidget);
      expect(find.text('Mejlad till test@example.com.'), findsOneWidget);
      expect(
        find.text('Mottagaren skapar sitt konto direkt från länken i mejlet.'),
        findsOneWidget,
      );
      expect(find.text('Kopiera'), findsNothing);
      // A separate code to share by hand, only when asked for.
      await tester.tap(find.byKey(const ValueKey('invitation-share-code')));
      await tester.pumpAndSettle();
      expect(roster.targetedInviteCalls, 1);
      expect(roster.invitedPersonIds, ['leader']);
      expect(find.text('Kopiera'), findsOneWidget);
      // The code to share is the six-character one.
      expect(find.text('K7MX4R'), findsOneWidget);
    },
  );

  test(
    'TEAM-05 SQL keeps shared codes reviewed and guardian acting-as explicit',
    () {
      final sql = File(
        'supabase/migrations/20260826203502_team05_invite_guardian_lifecycle.sql',
      ).readAsStringSync().toLowerCase();
      expect(sql, contains('create table core.team_join_codes'));
      expect(sql, contains('insert into core.membership_applications'));
      final claimCode = sql
          .split('create function internal.claim_team_join_code_for_actor')[1]
          .split('create function internal.list_invitation_admin_for_actor')[0];
      expect(
        claimCode,
        isNot(contains('insert into core.person_account_links')),
      );
      expect(sql, contains("'roster.invitation.revoke.v1'"));
      expect(sql, contains("'roster.guardian_relation.end.v1'"));
      expect(sql, contains("'acting_as_guardian_person_id'"));
      expect(sql, contains('club_person_id=relation.guardian_person_id'));
      expect(sql, contains('revoke all on function'));
    },
  );

  test('leaders hear when an invitation is accepted', () {
    final sql = File(
      'supabase/migrations/20270605090000_invitation_accepted_push.sql',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    expect(sql, contains('after update of state on core.roster_invites'));
    expect(sql, contains('after update of state on core.guardian_invites'));
    // Not the person who joined, and once per invitation and leader.
    expect(sql, contains('link.profile_id is distinct from new.consumed_by'));
    expect(sql, contains("md5('invitation.accepted:'||new.id)"));
    final push = sql
        .split("elsif outbox.event_type = ''roster.invitation.accepted.v1''")[1]
        .split("elsif outbox.event_type = ''club.application.received.v1''")[0];
    expect(push, contains('team.name'));
  });

  test('the invitation push names who joined, the team and the role', () {
    final sql = File(
      'supabase/migrations/20270606090000_invitation_accepted_push_names.sql',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    expect(sql, contains("'person_id', joined_person"));
    expect(sql, contains("'guardian_person_id', guardian_person"));
    expect(
      sql,
      contains('link.club_person_id is distinct from guardian_person'),
    );
    final body = sql
        .split('create function internal.invitation_accepted_push_body')[1]
        .split('do \$patch\$')[0];
    expect(body, contains("club.name||' - '||team.name"));
    expect(body, contains("' har gått med i '"));
    expect(body, contains("' som spelare och ledare'"));
    expect(body, contains("' som vårdnadshavare till '"));
    // An older outbox row without a name still gets the role-only text.
    expect(body, contains("'En ledare'"));
    expect(
      sql,
      contains(
        'internal.invitation_accepted_push_body(outbox.payload_ref, swedish)',
      ),
    );
  });

  test('tapping the invitation push opens the new person\'s profile', () {
    final sql = File(
      'supabase/migrations/20270607090000_invitation_accepted_push_profile.sql',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    expect(
      sql,
      contains("''/team/member/''||lower(outbox.payload_ref->>''person_id'')"),
    );
    expect(sql, contains("else ''/team'' end"));
  });

  test(
    'an account straight from an invitation only for codes TeamZone mailed',
    () {
      final sql = File(
        'supabase/migrations/20270603090000_invitation_signup.sql',
      ).readAsStringSync().toLowerCase();
      expect(
        sql,
        contains('add column verifies_email boolean not null default false'),
      );
      final target = sql
          .split('create function api.invitation_signup_target')[1]
          .split(
            'create or replace function internal.preview_roster_invitation',
          )[0];
      expect(target, contains('invite.verifies_email'));
      expect(target, contains("invite.state = 'issued'"));
      // Service role only: a leader cannot mark their own code as mailed.
      final grants = sql.split('revoke all on function')[1];
      expect(grants, contains('api.issue_mailed_invitation'));
      expect(grants, contains('from public, anon, authenticated'));
      expect(grants, contains('to service_role'));
      final edge = File(
        'supabase/functions/invitation-signup/index.ts',
      ).readAsStringSync();
      expect(edge, contains('email_confirm: true'));
      expect(edge, contains('invitation_signup_target'));
      expect(edge, isNot(contains('console.log')));
    },
  );

  test('invitation e-mails check the right, the address and the limits', () {
    final sql = File(
      'supabase/migrations/20270529090000_invitation_emails.sql',
    ).readAsStringSync().toLowerCase();
    final prepare = sql
        .split('create function api.prepare_invitation_email')[1]
        .split('create function api.finish_invitation_email')[0];
    expect(
      prepare,
      contains(
        "invite.intended_email_hash = extensions.digest(recipient, 'sha256')",
      ),
    );
    expect(prepare, contains('internal.actor_may_invite_person'));
    expect(prepare, contains('internal.actor_may_invite_guardian'));
    expect(prepare, contains('internal.person_registered_email'));
    expect(prepare, contains("errcode = 'pt429'"));
    // The code and the address are never stored.
    final table = sql
        .split('create table internal.invitation_emails')[1]
        .split(');')[0];
    expect(table, isNot(contains('token')));
    expect(table, isNot(contains('email text')));
    expect(
      sql,
      contains(
        'grant execute on function api.finish_invitation_email(uuid, boolean, text, text) to service_role',
      ),
    );
  });

  test('expired invitations cannot expose a revoke action', () {
    final item = InvitationAdminItem(
      id: 'invite',
      kind: 'targeted',
      subjectName: 'Ada',
      state: 'issued',
      expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
      revision: 1,
    );
    expect(item.canRevoke, isFalse);
  });

  testWidgets('invitation states are localized in Swedish', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(AppStrings.of(context).domainValue('issued'), 'Utfärdad');
    expect(AppStrings.of(context).domainValue('revoked'), 'Återkallad');
    expect(AppStrings.of(context).domainValue('expired'), 'Utgången');
    expect(AppStrings.of(context).domainValue('consumed'), 'Använd');
  });

  test('TEAM-05 orders the compound invitation projection outside UNION', () {
    final sql = File(
      'supabase/migrations/20260901150836_team05_fix_invitation_admin_ordering.sql',
    ).readAsStringSync().toLowerCase();
    expect(sql, contains('from ('));
    expect(sql, contains(') as item'));
    expect(sql, contains('order by item.expires_at desc nulls last'));
    expect(sql, contains('revoke all on function'));
  });

  test('TEAM-05 scopes targeted invites to an actively managed team', () {
    final sql = File(
      'supabase/migrations/20260901202344_team05_allow_team_scoped_targeted_invite.sql',
    ).readAsStringSync().toLowerCase();
    expect(sql, contains('from core.team_assignments target_assignment'));
    expect(sql, contains("target_assignment.state = 'active'"));
    expect(sql, contains("'team.roster.manage'"));
    expect(sql, contains("'club.memberships.manage'"));
    expect(sql, contains('target_assignment.team_id'));
    expect(sql, contains("message = 'not_found'"));
  });

  test(
    'TEAM-05 stores recoverable team codes in Vault behind an audited RPC',
    () {
      final sql = File(
        'supabase/migrations/20260901211827_team05_reveal_encrypted_team_code.sql',
      ).readAsStringSync().toLowerCase();
      expect(sql, contains('vault.create_secret'));
      expect(sql, contains('vault.decrypted_secrets'));
      expect(sql, contains('roster.team_code.reveal.v1'));
      expect(sql, contains("'club.memberships.manage'"));
      expect(sql, contains('revoke all on function'));
      expect(sql, contains('api.reveal_team_join_code'));
    },
  );

  test('TEAM-05 repairs the qualified parameter after claim function rename', () {
    final sql = File(
      'supabase/migrations/20260902215140_team05_fix_renamed_guardian_claim_parameter.sql',
    ).readAsStringSync();
    expect(
      sql,
      contains('accept_guardian_invite_and_link_for_actor.idempotency_key'),
    );
    expect(sql, contains('pg_get_functiondef'));
  });

  test('TEAM-05 guardian issue is scoped to the child active team', () {
    final sql = File(
      'supabase/migrations/20260901215526_team05_guardian_team_scope_and_child_flag.sql',
    ).readAsStringSync().toLowerCase();
    expect(sql, contains('set_guardian_requirement_for_actor'));
    expect(sql, contains('child_assignment.team_id'));
    expect(sql, contains("child.safeguarding_required"));
    expect(sql, contains("'club.memberships.manage'"));
    expect(sql, contains('roster.person.guardian_requirement.set.v1'));
  });
}

Finder _textFieldWithLabel(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Widget _app(_Roster roster) => TeamZoneApp(
  environment: const AppEnvironment(name: 'team05'),
  locale: const Locale('sv'),
  services: AppServices(
    identity: const _Identity(),
    roster: roster,
    isConfigured: true,
  ),
);

class _Roster extends UnconfiguredRosterServices {
  int revokeCalls = 0,
      claimCodeCalls = 0,
      targetedInviteCalls = 0,
      revealCodeCalls = 0;
  @override
  Future<List<RosterPersonSummary>> listPeople({
    required String clubId,
    String? teamId,
  }) async => const [
    RosterPersonSummary(
      id: 'person',
      displayName: 'Testperson',
      safeguardingRequired: false,
      teamId: 'team',
      teamName: 'F2012',
      assignmentState: 'active',
    ),
  ];
  @override
  Future<List<InvitationAdminItem>> listInvitationAdmin({
    required String clubId,
    required String teamId,
  }) async => [
    InvitationAdminItem(
      id: 'code',
      kind: 'team_code',
      subjectName: 'F2012 · player',
      state: revokeCalls == 0 ? 'issued' : 'revoked',
      expiresAt: DateTime.now().add(const Duration(days: 1)),
      revision: 1 + revokeCalls,
    ),
    InvitationAdminItem(
      id: 'old-code',
      kind: 'team_code',
      subjectName: 'Tidigare kod',
      state: 'revoked',
      expiresAt: DateTime.now().subtract(const Duration(days: 1)),
      revision: 2,
    ),
  ];
  @override
  Future<int> revokeInvitation({
    required String kind,
    required String invitationId,
    required int expectedRevision,
    required String idempotencyKey,
  }) async => ++revokeCalls;
  @override
  Future<String> claimTeamCode({
    required String token,
    required String idempotencyKey,
  }) async {
    claimCodeCalls++;
    return 'application';
  }

  @override
  Future<String> issueTargetedInvitation({
    required String personId,
    required String intendedEmail,
    required String token,
    required DateTime expiresAt,
    required String idempotencyKey,
  }) async {
    targetedInviteCalls++;
    invitedPersonIds.add(personId);
    return 'invite';
  }

  final invitedPersonIds = <String>[];

  @override
  Future<List<RosterPersonSummary>> listInvitableTeamLeaders({
    required String clubId,
    required String teamId,
  }) async => const [
    RosterPersonSummary(
      id: 'leader',
      displayName: 'Ass Tränare',
      safeguardingRequired: false,
      teamId: 'team',
      assignmentState: 'active',
    ),
  ];

  @override
  Future<String> revealTeamCode({required String codeId}) async {
    revealCodeCalls++;
    return 'r' * 64;
  }

  final mailed = <String>[];
  final issuedMailed = <String>[];

  @override
  Future<String> invitationShortCode({required String inviteId}) async =>
      'K7MX4R';

  @override
  Future<InvitationEmailOutcome> issueMailedInvitation({
    required String kind,
    required String personId,
    String? childPersonId,
    required String email,
  }) async {
    issuedMailed.add('$kind $personId $email');
    return InvitationEmailOutcome.sent;
  }

  @override
  Future<String?> invitationContactEmail({
    required String personId,
    String? childPersonId,
  }) async => 'registrerad@example.com';

  @override
  Future<InvitationEmailOutcome> sendInvitationEmail({
    required String token,
    required String email,
  }) async {
    mailed.add('$token $email');
    return InvitationEmailOutcome.sent;
  }
}

class _Identity implements IdentityServices {
  const _Identity();
  @override
  SessionStatus get sessionStatus => SessionStatus.authenticated;
  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();
  @override
  Future<TeamZoneProfile> getProfile() async =>
      const TeamZoneProfile(id: 'profile', displayName: 'Test', locale: 'sv');
  @override
  Future<List<TeamZoneContext>> getContexts() async => const [
    TeamZoneContext(
      id: 'context',
      clubId: 'club',
      clubName: 'Testklubben',
      teamId: 'team',
      teamName: 'F2012',
      rolePackage: 'leader',
      capabilities: {'team.read', 'team.roster.view', 'club.admin'},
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
