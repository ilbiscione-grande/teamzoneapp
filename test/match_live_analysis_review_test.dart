import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';
import 'package:teamzone_app/src/features/calendar/calendar_services.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match/match_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_response_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_review.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_review_pdf.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_summary.dart';
import 'package:teamzone_app/src/features/match_workspace/match_plan_services.dart';
import 'package:teamzone_app/src/features/team_development/team_development_services.dart';
import 'package:teamzone_app/src/features/workspaces/module_services.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

const _man = 'opp_press.man_oriented';
const _long = 'opp_attack.long_build_up';
var _ids = 0;

AnalysisItem _seen(String key, {required int minute, int? period = 1}) =>
    AnalysisItem(
      id: 'o${++_ids}',
      kind: AnalysisKind.observation,
      phase: key.split('.').first,
      definitionKey: key,
      definitionSnapshot: {'sv': 'sv $key', 'en': 'en $key'},
      period: period,
      elapsedSeconds: (minute - 1) * 60,
      displayMinute: '$minute',
      clockSource: AnalysisClockSource.matchClock,
      recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute)),
    );

AnalysisItem _structure(
  String id,
  String formation, {
  required int minute,
  int period = 1,
  String status = 'current',
}) => AnalysisItem(
  id: id,
  kind: AnalysisKind.structure,
  phase: 'opp_build_up',
  definitionKey: 'formation:$formation',
  definitionSnapshot: {'sv': formation, 'en': formation},
  period: period,
  elapsedSeconds: (minute - 1) * 60,
  displayMinute: '$minute',
  recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute)),
  detail: {'formation': formation},
  status: status,
);

AnalysisItem _adjustment(String id, String text, {required int minute}) =>
    AnalysisItem(
      id: id,
      kind: AnalysisKind.adjustment,
      definitionKey: 'manual',
      definitionSnapshot: {'sv': text, 'en': text},
      period: minute > 30 ? 2 : 1,
      elapsedSeconds: (minute - 1) * 60,
      displayMinute: '$minute',
      recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute)),
      detail: {'instruction': text},
      status: AdjustmentStatus.active,
    );

AnalysisItem _evaluation(String adjustment, String result, int minute) =>
    AnalysisItem(
      id: 'ev-$adjustment',
      kind: AnalysisKind.evaluation,
      period: 2,
      elapsedSeconds: (minute - 1) * 60,
      displayMinute: '$minute',
      recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute)),
      relatedIds: [adjustment],
      status: result,
    );

AnalysisItem _halfTime(Map<String, String> messages) => AnalysisItem(
  id: 'ht',
  kind: AnalysisKind.summary,
  definitionKey: const SummaryScope.period(1).key,
  definitionSnapshot: const {'sv': 'Halvtid', 'en': 'Half-time'},
  period: 1,
  recordedAt: DateTime.utc(2026, 12, 5, 18, 31),
  detail: summaryDetail(const SummaryScope.period(1), messages),
);

MatchAnalysis _analysis(List<AnalysisItem> items) => MatchAnalysis(
  eventId: 'e',
  canEdit: true,
  canDecide: true,
  items: {for (final item in items) item.id: item},
);

void main() {
  group('the review', () {
    test('the periods side by side, most frequent first', () {
      final analysis = _analysis([
        for (final m in [3, 8, 14, 22]) _seen(_man, minute: m),
        _seen(_man, minute: 40, period: 2),
        for (final m in [35, 44, 52]) _seen(_long, minute: m, period: 2),
        _seen(_long, minute: 10, period: null),
        _adjustment('a1', 'Spela över pressen', minute: 25),
      ]);
      final comparison = comparePeriods(analysis, periods: 2);
      expect(comparison.periods, 2);
      expect(comparison.observations, [4, 4]);
      expect(comparison.adjustments, [1, 0]);
      expect(comparison.withoutPeriod, 1);
      expect(comparison.rows.map((r) => r.key), [_man, _long]);
      expect(comparison.rows.first.counts, [4, 1]);
      expect(comparison.rows.first.change, -3);
      expect(comparison.phases.map((r) => r.key), ['opp_press', 'opp_attack']);
    });

    test('extra time gets a column; voided observations are not counted', () {
      final voided = _seen(_man, minute: 5).voided();
      final comparison = comparePeriods(
        _analysis([voided, _seen(_man, minute: 95, period: 3)]),
        periods: 2,
      );
      expect(comparison.periods, 3);
      expect(comparison.observations, [0, 0, 1]);
    });

    test('the structure timeline keeps the replaced ones, in order', () {
      final timeline = structureTimeline(
        _analysis([
          _structure('s2', '3-5-2', minute: 50, period: 2),
          _structure('s1', '4-4-2', minute: 4, status: 'replaced'),
        ]),
      );
      final steps = timeline['opp_build_up']!;
      expect(steps.map((s) => s.formation), ['4-4-2', '3-5-2']);
      expect(steps.map((s) => s.current), [false, true]);
    });

    test('conclusions are suggested from the match and its messages', () {
      final items = [
        _adjustment('a1', 'Spela över pressen', minute: 25),
        _evaluation('a1', EvaluationResult.working, 40),
        _adjustment('a2', 'Ytterbacken tätare', minute: 35),
        _evaluation('a2', EvaluationResult.notWorking, 50),
        for (final m in [3, 8, 14]) _seen(_man, minute: m),
        _halfTime({'keep': 'Tålamod i uppspelet', 'fix': 'Kortare avstånd'}),
      ];
      final analysis = _analysis(items);
      final suggestions = suggestConclusions(
        buildDigest(analysis, generalResponses, const SummaryScope.soFar()),
        periodSummaries(analysis),
        swedish: true,
      );
      expect(suggestions[ReviewConclusion.worked], [
        'Spela över pressen',
        'Tålamod i uppspelet',
      ]);
      expect(
        suggestions[ReviewConclusion.develop],
        containsAll(['Ytterbacken tätare', 'Kortare avstånd']),
      );
      expect(suggestions[ReviewConclusion.train]!.first, 'sv $_man (3 ggr)');
    });

    test('the review is one summary per match, apart from the half-time', () {
      final first = reviewItem(
        id: 'r1',
        conclusions: {'worked': ' Pressen ', 'develop': '', 'train': 'x' * 600},
        time: const AnalysisTime(
          period: 2,
          elapsedSeconds: 3600,
          displayMinute: '60',
          clockSource: AnalysisClockSource.matchClock,
        ),
        now: DateTime.utc(2026, 12, 5, 20),
        observationCount: 9,
      );
      expect(first.kind, AnalysisKind.summary);
      expect(first.definitionKey, 'summary:match');
      expect(first.detail['worked'], 'Pressen');
      expect(first.detail.containsKey('develop'), isFalse);
      expect((first.detail['train'] as String).length, 500);
      expect(first.detail['observations'], 9);

      final analysis = _analysis([
        _halfTime({'keep': 'Tålamod'}),
        AnalysisItem.fromJson(first.toJson()..remove('pending')),
      ]);
      expect(savedReview(analysis)?.id, 'r1');
      expect(periodSummaries(analysis).map((i) => i.id), ['ht']);
    });

    test('the sections, and an A4 PDF of them', () async {
      final analysis = _analysis([
        for (final m in [3, 8]) _seen(_man, minute: m),
        _seen(_long, minute: 44, period: 2),
        _structure('s1', '4-4-2', minute: 4),
        _adjustment('a1', 'Spela över pressen', minute: 25),
        _halfTime({'keep': 'Tålamod'}),
        AnalysisItem(
          id: 'r',
          kind: AnalysisKind.summary,
          definitionKey: ReviewConclusion.key,
          recordedAt: DateTime.utc(2026, 12, 5, 20),
          detail: const {'worked': 'Pressen'},
        ),
      ]);
      final sections = reviewSections(analysis, periods: 2, swedish: true);
      expect(sections.map((s) => s.title), [
        'Perioderna jämförda',
        'Motståndarens struktur över matchen',
        'Budskap under matchen',
        'Justeringar och utvärdering',
        'Slutsatser',
      ]);
      expect(sections.first.headers, [
        'Registrerat',
        '1:a halvlek',
        '2:a halvlek',
      ]);
      expect(sections[1].lines.single, "Deras uppspel: 4-4-2 från 4'");
      expect(sections.last.lines.single, 'Det här fungerade: Pressen');

      final bytes = await tacticalReviewPdf(
        title: 'P2012 – Testmatch 2–1',
        subtitle: 'Taktisk efteranalys',
        sections: sections,
        emptyText: 'Inget',
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('in Efteranalys', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(() async {
      final font = FontLoader('Geist')
        ..addFont(rootBundle.load('assets/fonts/Geist/Geist-Regular.ttf'));
      await font.load();
    });
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<void> openPlayed(
      WidgetTester tester,
      FakeAnalysisServer server,
    ) async {
      tester.view.physicalSize = const Size(700, 1400);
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
            match: _Played(),
            isConfigured: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('drawer-workspace-match_workspace')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spelade'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yesterday United'));
      await tester.pumpAndSettle();
    }

    Future<void> seed(FakeAnalysisServer server) async {
      for (final item in [
        for (final m in [3, 8, 14]) _seen(_man, minute: m),
        _seen(_long, minute: 44, period: 2),
        _structure('s1', '4-4-2', minute: 4),
        _halfTime({'keep': 'Tålamod i uppspelet'}),
      ]) {
        await server.record('played', item);
      }
    }

    testWidgets('the head coach writes and saves the conclusions', (
      tester,
    ) async {
      final server = FakeAnalysisServer()..canDecide = true;
      await seed(server);
      await openPlayed(tester, server);
      final review = find.byKey(const Key('analysis-review'));
      await tester.scrollUntilVisible(review, 300, scrollable: _list);
      await tester.pumpAndSettle();
      expect(find.text('Taktisk analys'), findsOneWidget);
      expect(
        find.byKey(const Key('analysis-review-comparison')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('analysis-review-structure-s1')),
        findsOneWidget,
      );
      expect(find.textContaining('Tålamod i uppspelet'), findsWidgets);

      final pick = find.byKey(const Key('analysis-review-pick-worked-0'));
      await tester.scrollUntilVisible(pick, 200, scrollable: _list);
      await tester.tap(pick);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('analysis-review-train')),
        'Uppspel mot högt press',
      );
      final save = find.byKey(const Key('analysis-review-save'));
      await tester.scrollUntilVisible(save, 200, scrollable: _list);
      await tester.tap(save);
      await tester.pumpAndSettle();

      final saved = server.items.values.singleWhere(
        (item) => item['definition_key'] == 'summary:match',
      );
      expect(saved['kind'], 'summary');
      expect((saved['detail'] as Map)['worked'], 'Tålamod i uppspelet');
      expect((saved['detail'] as Map)['train'], 'Uppspel mot högt press');
      expect(find.byKey(const Key('analysis-review-saved')), findsOneWidget);

      // Changed later: the same review, a new revision.
      await tester.enterText(
        find.byKey(const Key('analysis-review-develop')),
        'Avstånden',
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        server.items.values.where(
          (item) => item['definition_key'] == 'summary:match',
        ),
        hasLength(1),
      );
      final again = server.items.values.singleWhere(
        (item) => item['definition_key'] == 'summary:match',
      );
      expect((again['detail'] as Map)['develop'], 'Avstånden');
      expect((again['detail'] as Map)['worked'], 'Tålamod i uppspelet');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the PDF is saved as an A4 file', (tester) async {
      final server = FakeAnalysisServer()..canDecide = true;
      await seed(server);
      final files = <String, Uint8List>{};
      final before = saveExportFile;
      saveExportFile = (name, bytes) async {
        files[name] = bytes;
        return true;
      };
      addTearDown(() => saveExportFile = before);
      await openPlayed(tester, server);
      final pdf = find.byKey(const Key('analysis-review-pdf'));
      await tester.scrollUntilVisible(pdf, 300, scrollable: _list);
      await tester.tap(pdf);
      await tester.pumpAndSettle();
      expect(files.keys.single, startsWith('taktisk-efteranalys-'));
      expect(String.fromCharCodes(files.values.single.take(4)), '%PDF');
    });

    testWidgets('an analyst reads; without the right there is no section', (
      tester,
    ) async {
      final server = FakeAnalysisServer();
      await seed(server);
      await openPlayed(tester, server);
      final review = find.byKey(const Key('analysis-review'));
      await tester.scrollUntilVisible(review, 300, scrollable: _list);
      expect(find.byKey(const Key('analysis-review-save')), findsNothing);
      expect(find.text('Huvudtränaren skriver slutsatserna.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      SharedPreferences.setMockInitialValues({});
      final denied = FakeAnalysisServer()..denied = true;
      await openPlayed(tester, denied);
      expect(find.byKey(const Key('analysis-review')), findsNothing);
    });
  });
}

class _Played extends UnconfiguredMatchServices {
  @override
  Future<MatchSnapshot> getSnapshot(String eventId) async => MatchSnapshot(
    eventId: eventId,
    state: 'completed',
    revision: 1,
    rosterRevision: 1,
    scoreUs: 2,
    scoreOpponent: 1,
    cursor: '',
    clock: const {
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

/// Efteranalys's own list (the text fields scroll too).
final _list = find
    .descendant(
      of: find.byKey(const Key('match-analysis-list')),
      matching: find.byType(Scrollable),
    )
    .first;
