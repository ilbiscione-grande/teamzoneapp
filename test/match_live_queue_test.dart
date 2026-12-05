import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/features/calendar/calendar_services.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match/match_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/match_plan_services.dart';
import 'package:teamzone_app/src/features/match_workspace/reporting_queue.dart';
import 'package:teamzone_app/src/features/team_development/team_development_services.dart';
import 'package:teamzone_app/src/features/workspaces/module_services.dart';

const _queueKey = 'teamzone.analysis.reporting.played';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('Geist')
      ..addFont(rootBundle.load('assets/fonts/Geist/Geist-Regular.ttf'));
    await font.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openLive(WidgetTester tester, _Match match) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TeamZoneApp(
        environment: const AppEnvironment(name: 'verification'),
        locale: const Locale('sv'),
        services: AppServices(
          identity: _Identity(),
          modules: _Modules(),
          calendar: _Calendar(),
          match: match,
          isConfigured: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer-workspace-match_workspace')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spelade'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Yesterday United'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('module-match-phase')),
        matching: find.text('Live'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester) async {
    await tester.tap(find.text('Avslut').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('live-sheet-result-on_target')));
    await tester.tap(find.byKey(const Key('live-sheet-save')));
    await tester.pumpAndSettle();
  }

  final pendingRow = find.byWidgetPredicate(
    (widget) =>
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith(
          'live-fact-pending:',
        ),
  );

  testWidgets('offline, an event waits on the device and goes out later', (
    tester,
  ) async {
    final match = _Match()..online = false;
    await openLive(tester, match);
    await shot(tester);
    expect(match.recorded, isEmpty);
    expect(find.byKey(const Key('live-queue-waiting')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('live-side-panel')),
        matching: find.text('Händelser'),
      ),
    );
    await tester.pumpAndSettle();
    expect(pendingRow, findsWidgets);
    // Kept on the device, so it survives the app being closed.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_queueKey), contains('"shot"'));

    // A tap on it: it can only be taken back while it waits.
    await tester.tap(pendingRow.first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-pending-remove')), findsOneWidget);
    await tester.tap(find.text('Behåll'));
    await tester.pumpAndSettle();

    match.online = true;
    await tester.tap(find.byKey(const Key('live-queue-send')));
    await tester.pumpAndSettle();
    expect(match.recorded.single.$1, 'shot');
    expect(find.byKey(const Key('live-queue-waiting')), findsNothing);
    expect(pendingRow, findsNothing);
    expect(prefs.getString(_queueKey), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ångra takes back a waiting event; it is never sent', (
    tester,
  ) async {
    final match = _Match()..online = false;
    await openLive(tester, match);
    await shot(tester);
    await tester.tap(find.text('Ångra'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-queue-waiting')), findsNothing);
    match.online = true;
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(match.recorded, isEmpty);
    expect(match.voided, isEmpty);
  });

  testWidgets('waiting events from before the app was closed are sent', (
    tester,
  ) async {
    final waiting = reportingEvent(
      id: 'c0ffee00-0000-4000-8000-000000000001',
      type: 'corner',
      minute: 12,
      side: 'us',
      now: DateTime.utc(2026, 12, 5),
    );
    SharedPreferences.setMockInitialValues({_queueKey: '[${_json(waiting)}]'});
    final match = _Match();
    await openLive(tester, match);
    expect(match.recorded.single.$1, 'corner');
    expect(match.ids.single, waiting.id);
    expect(find.byKey(const Key('live-queue-waiting')), findsNothing);
  });

  testWidgets('the server says no: the banner says why', (tester) async {
    final match = _Match()..refuse = 'result_locked';
    await openLive(tester, match);
    await shot(tester);
    expect(find.byKey(const Key('live-queue-rejected')), findsOneWidget);
    expect(
      find.textContaining('resultatet är redan fastställt'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('live-queue-waiting')), findsNothing);
  });

  test('a waiting command reads as a fact and is sent as one', () async {
    final note = reportingNote(
      id: 'n1',
      minute: 30,
      text: 'Byt sida',
      now: DateTime.utc(2026, 12, 5),
    );
    expect(pendingFact(note), containsPair('fact_type', 'note'));
    expect(pendingFact(note)['detail'], {'text': 'Byt sida'});
    expect(isPendingFact(pendingFact(note)), isTrue);

    final match = _Match()..online = false;
    final event = reportingEvent(
      id: 'e1',
      type: 'shot',
      minute: 5,
      side: 'opponent',
      detail: const {'result': 'missed'},
      now: DateTime.utc(2026, 12, 5),
    );
    expect(await sendReporting(match, 'played', event), OutboxOutcome.retry);
    match.online = true;
    expect(
      await sendReporting(match, 'played', event),
      OutboxOutcome.delivered,
    );
    expect(match.recorded.single, ('shot', 5, 'opponent', null, null));
    Object? why;
    match.refuse = 'match_not_live';
    expect(
      await sendReporting(
        match,
        'played',
        event,
        onRejected: (_, error) => why = error,
      ),
      OutboxOutcome.rejected,
    );
    expect('$why', contains('match_not_live'));
    expect(isNoConnection(const SocketException('x')), isTrue);
    expect(isNoConnection(StateError('42501')), isFalse);
  });
}

String _json(OutboxCommand command) => jsonEncode(command.toJson());

class _Match extends UnconfiguredMatchServices {
  bool online = true;
  String? refuse;
  final recorded = <(String, int, String?, String?, String?)>[];
  final ids = <String>[];
  final voided = <String>[];
  final _facts = <Map<String, dynamic>>[];

  @override
  Future<MatchSnapshot> getSnapshot(String eventId) async => MatchSnapshot(
    eventId: eventId,
    state: 'completed',
    revision: 1,
    rosterRevision: 1,
    scoreUs: 1,
    scoreOpponent: 0,
    cursor: '',
    clock: const {
      'period_minutes': [30, 30],
    },
    canManage: true,
    roster: const [
      MatchRosterMember(
        personId: 'hugo',
        name: 'Hugo Olofsson',
        sourceState: 'accepted',
      ),
    ],
    people: const {'hugo': 'Hugo Olofsson'},
    facts: [..._facts],
  );

  @override
  Future<void> recordEvent(
    String id,
    String eventId, {
    required String type,
    required int minute,
    String? side,
    String? playerId,
    String? secondaryId,
    Map<String, Object?> detail = const {},
  }) async {
    if (!online) throw const SocketException('Failed host lookup');
    if (refuse case final code?) throw StateError(code);
    recorded.add((type, minute, side, playerId, secondaryId));
    ids.add(id);
    _facts.add({
      'id': 'fact-$id',
      'fact_type': type,
      'minute': minute,
      'side': side,
      'club_person_id': playerId,
      'secondary_club_person_id': secondaryId,
      'detail': detail,
      'source_command_id': id,
    });
  }

  @override
  Future<void> voidEvent(String id, String factId) async => voided.add(factId);
}

class _Plans extends UnconfiguredMatchPlanServices {
  @override
  Future<MatchPlan?> getPlan(String eventId) async => MatchPlan(
    eventId: eventId,
    canEdit: true,
    published: false,
    revision: 1,
    tactics: const MatchPlanSection(),
    setPieces: const MatchPlanSection(),
    opponent: const MatchPlanSection(),
  );

  @override
  Future<List<ModuleMatch>> listMatches({
    required String teamId,
    required DateTime from,
    required DateTime to,
  }) async {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
    return [
      if (!yesterday.isBefore(from) && yesterday.isBefore(to))
        ModuleMatch(
          eventId: 'played',
          title: 'Yesterday United',
          opponentName: 'Yesterday United',
          startsAt: yesterday,
          state: 'completed',
          plan: 'none',
          lineup: 'none',
        ),
    ];
  }
}

class _Calendar extends UnconfiguredCalendarServices {
  @override
  final MatchPlanServices matchPlans = _Plans();
}

class _Modules implements ModuleServices {
  @override
  TeamDevelopmentServices get teamDevelopment =>
      const UnconfiguredTeamDevelopmentServices();
  @override
  Future<TeamModules> getTeamModules({required String teamId}) async =>
      TeamModules.fromJson(const {
        'modules': [
          {
            'key': 'module.match_workspace',
            'title': 'Match',
            'description': 'Matchplan',
            'beta': true,
            'access': 'write',
          },
        ],
      });
}

class _Identity implements IdentityServices {
  @override
  SessionStatus get sessionStatus => SessionStatus.authenticated;
  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();
  @override
  Future<List<TeamZoneContext>> getContexts() async => const [
    TeamZoneContext(
      id: 'leader',
      clubId: 'club',
      clubName: 'Testklubben',
      teamId: 'team',
      teamName: 'P2012',
      rolePackage: 'leader',
      capabilities: {'event.manage'},
    ),
  ];
  @override
  Future<TeamZoneProfile> getProfile() async => const TeamZoneProfile(
    id: 'profile',
    displayName: 'Testare',
    locale: 'sv',
  );
  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> signOut() async {}
}
