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
import 'package:teamzone_app/src/features/match_workspace/analysis_profile.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/match_plan_services.dart';
import 'package:teamzone_app/src/features/team_development/team_development_services.dart';
import 'package:teamzone_app/src/features/workspaces/module_services.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('Geist')
      ..addFont(rootBundle.load('assets/fonts/Geist/Geist-Regular.ttf'));
    await font.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Opens the played match in Live, as a leader would.
  Future<void> openLive(
    WidgetTester tester,
    FakeAnalysisServer server, {
    Size size = const Size(700, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TeamZoneApp(
        environment: const AppEnvironment(name: 'verification'),
        locale: const Locale('sv'),
        services: AppServices(
          identity: _Identity(),
          modules: _Modules(),
          calendar: _Calendar(server),
          match: _Match(),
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

  Future<void> openAnalysis(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.text('Analys'),
      ),
    );
    await tester.pumpAndSettle();
  }

  const press = 'opp_press.man_oriented';

  testWidgets('one tap registers at the match time; it can be undone', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    // Rapportering is still there, Analys beside it.
    expect(find.byKey(const Key('match-live-part')), findsOneWidget);
    await openAnalysis(tester);
    expect(find.textContaining('2–1'), findsOneWidget);
    expect(find.textContaining("30+3'"), findsOneWidget);
    expect(find.text('Synkat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('analysis-observe-count-$press')),
      findsOneWidget,
    );
    final saved = server.items.values.single;
    expect(saved['definition_key'], press);
    expect(saved['period'], 1);
    expect(saved['elapsed_seconds'], 32 * 60 + 10);
    expect(saved['display_minute'], '30+3');
    expect(saved['clock_source'], 'match_clock');
    expect(
      saved['definition_snapshot'],
      containsPair('sv', 'Manorienterad press'),
    );
    expect(find.byKey(const Key('analysis-last')), findsOneWidget);

    await tester.tap(find.byKey(const Key('analysis-last-undo')));
    await tester.pumpAndSettle();
    expect(saved['state'], 'voided');
    expect(
      find.byKey(const Key('analysis-observe-count-$press')),
      findsNothing,
    );
  });

  testWidgets('a long press asks for details first', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    await tester.longPress(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-detail-number')),
      '9',
    );
    await tester.tap(find.byKey(const Key('analysis-detail-side-left')));
    await tester.enterText(
      find.byKey(const Key('analysis-detail-minute')),
      '12',
    );
    await tester.ensureVisible(find.byKey(const Key('analysis-detail-save')));
    await tester.tap(find.byKey(const Key('analysis-detail-save')));
    await tester.pumpAndSettle();
    final saved = server.items.values.single;
    expect(saved['detail'], {'shirt_number': 9, 'side': 'left'});
    expect(saved['display_minute'], '12');
    expect(saved['clock_source'], 'manual');
  });

  testWidgets('a structure change keeps the old one in the log', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    await openAnalysis(tester);
    for (final formation in ['4-4-2', '3-5-2']) {
      await tester.tap(
        find.byKey(const Key('analysis-structure-opp_high_press')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('analysis-formation-$formation')));
      await tester.pumpAndSettle();
    }
    expect(
      find.descendant(
        of: find.byKey(const Key('analysis-structure-opp_high_press')),
        matching: find.text('3-5-2'),
      ),
      findsOneWidget,
    );
    expect(
      server.items.values.where((item) => item['status'] == 'replaced'),
      hasLength(1),
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('analysis-view')),
        matching: find.text('Logg'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Deras höga press: 4-4-2'), findsOneWidget);
    expect(find.textContaining('Ersatt'), findsOneWidget);
    expect(find.textContaining('Deras höga press: 3-5-2'), findsOneWidget);
  });

  testWidgets('a deciding leader adds the team\'s own observation', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openLive(tester, server);
    await openAnalysis(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('analysis-own-add')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const Key('analysis-own-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('analysis-text')),
      'Nr 10 faller ner',
    );
    await tester.tap(find.byKey(const Key('analysis-text-save')));
    await tester.pumpAndSettle();
    expect(server.profileRevision, 1);
    final own = AnalysisProfile(server.profile).ownObservations.single;
    expect(own.phase, 'opp_press');
    expect(find.text('Nr 10 faller ner'), findsOneWidget);
  });

  testWidgets('wide: Observera and Logg side by side', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server, size: const Size(1280, 900));
    await openAnalysis(tester);
    expect(find.byKey(const Key('analysis-panels')), findsOneWidget);
    expect(find.byKey(const Key('analysis-view')), findsNothing);
    expect(find.byKey(const Key('analysis-log-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    final id = server.items.keys.single;
    expect(find.byKey(Key('analysis-log-$id')), findsOneWidget);
  });

  testWidgets('a phone in Planläge still reaches Analys', (tester) async {
    final server = FakeAnalysisServer();
    await openLive(tester, server);
    // The phone's size: Live goes to Planläge with its own header bar.
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    // Planläge draws its own header: the page's app bar is gone.
    expect(find.byKey(const Key('module-match-phase')), findsNothing);
    expect(find.byKey(const Key('match-live-part')), findsOneWidget);
    await openAnalysis(tester);
    await tester.tap(find.byKey(const Key('analysis-observe-$press')));
    await tester.pumpAndSettle();
    expect(server.items, hasLength(1));
    // Back to Rapportering, which keeps its Planläge.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('match-live-part')),
        matching: find.text('Rapportering'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis-header')), findsNothing);
  });

  testWidgets('without the analysis right there is no Analys', (tester) async {
    final server = FakeAnalysisServer()..denied = true;
    await openLive(tester, server);
    expect(find.byKey(const Key('match-live-part')), findsNothing);
    expect(server.calls, ['get']);
    expect(find.byKey(const Key('analysis-header')), findsNothing);
  });

  test('the profile keeps favourites and own observations apart', () {
    var profile = const AnalysisProfile({'rest': 1});
    profile = AnalysisProfile(profile.withFavorite(press, true));
    profile = AnalysisProfile(
      profile.withOwnObservation(
        'opp_attack',
        ' Byter sida ofta ',
        '0123456789abcdef0123456789abcdef',
      ),
    );
    final own = profile.ownObservations.single;
    expect(own.key, 'opp_attack.team_0123456789ab');
    expect(own.label.sv, 'Byter sida ofta');
    expect(own.snapshot()['source'], 'team');
    expect(profile.observationsIn('opp_attack').last.key, own.key);
    profile = AnalysisProfile(profile.withFavorite(own.key, true));
    profile = AnalysisProfile(profile.withoutOwnObservation(own.key));
    expect(profile.ownObservations, isEmpty);
    expect(profile.favorites, [press]);
    expect(profile.json['rest'], 1);
  });
}

class _Match extends UnconfiguredMatchServices {
  @override
  Future<MatchSnapshot> getSnapshot(String eventId) async => MatchSnapshot(
    eventId: eventId,
    state: 'live',
    revision: 1,
    rosterRevision: 1,
    scoreUs: 2,
    scoreOpponent: 1,
    cursor: '',
    // Paused 32:10 into the first of two 30-minute halves: "30+3".
    clock: const {
      'started_at': '2026-12-04T18:00:00Z',
      'paused_at': '2026-12-04T18:32:10Z',
      'paused_seconds': 0,
      'current_period': 1,
      'period_minutes': [30, 30],
    },
    canManage: true,
    roster: const [],
    people: const {},
    facts: const [],
  );
}

class _Plans extends UnconfiguredMatchPlanServices {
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

class _Calendar extends UnconfiguredCalendarServices
    implements MatchAnalysisProvider {
  _Calendar(this.matchAnalysis);
  @override
  final MatchAnalysisServices matchAnalysis;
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
