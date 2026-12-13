import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experience_match.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

class _Bank implements TacticalExperienceSource {
  _Bank(this.rows);
  final List<Map<String, dynamic>> rows;
  Object? fail;

  @override
  Future<Map<String, dynamic>> save(
    String decisionId,
    String evaluationId,
    Map<String, dynamic> extra,
  ) async => const {};

  @override
  Future<List<Map<String, dynamic>>> list(
    String teamId, {
    List<String>? responses,
  }) async {
    final error = fail;
    if (error != null) throw error;
    return rows;
  }
}

/// Live Analysis 2.0, step 3c: earlier similar situations, their weight in
/// the order, the card, and Match → Erfarenheter.
void main() {
  final content = validateContent(
    jsonDecode(File(bundledContentAsset).readAsStringSync()),
  ).content!;
  final close = content.response('resp.close_inside')!;
  final trap = content.response('resp.trap_middle')!;

  var n = 0;
  Map<String, dynamic> row(
    String response,
    String result, {
    String classification = 'positive',
    String? execution = 'good',
    List<String> factors = const ['build_up.short', 'route.wide'],
    List<String> effects = const [],
    List<String> sideEffects = const [],
    int version = 1,
    int period = 1,
    String opponent = 'IK Rival',
    String? comment,
  }) => {
    'id': 'e${++n}',
    'response_key': response,
    'response_version': version,
    'classification': classification,
    'result': result,
    'execution': execution,
    'factors': factors,
    'effects': effects,
    'side_effects': sideEffects,
    'opponent': opponent,
    'match_date': '2026-11-2$n',
    'period': period,
    'minute': '20',
    'comment': ?comment,
  };
  List<Experience> bank(List<Map<String, dynamic>> rows) => [
    for (final r in rows) Experience.fromJson(r),
  ];

  test('alike by weighted factors, same solution only', () {
    final now = {'build_up.short', 'route.wide', 'fb.inside'};
    expect(factorSimilarity(content, now, now), 1);
    expect(factorSimilarity(content, now, {'press.low'}), 0);
    final found = similarExperiences(
      content,
      close,
      now,
      bank([
        row('resp.close_inside', 'working'),
        row('resp.close_inside', 'working', factors: ['press.low']),
        row('resp.trap_middle', 'working'),
        row('resp.close_inside', 'working', version: 2),
      ]),
    );
    expect(found, hasLength(2));
    // Another version counts, at a discount.
    expect(found.last.similarity, closeTo(found.first.similarity * 0.8, 1e-9));
  });

  test('only real tests count; small numbers say so', () {
    final summary = ExperienceSummary.of(
      close,
      similarExperiences(
        content,
        close,
        {'build_up.short', 'route.wide'},
        bank([
          row(
            'resp.close_inside',
            'working',
            effects: ['fewer_inside', 'more_wins'],
          ),
          row(
            'resp.close_inside',
            'partly',
            classification: 'adjust',
            effects: ['fewer_inside', 'beaten_wide'],
            sideEffects: ['beaten_wide'],
          ),
          row(
            'resp.close_inside',
            'not_working',
            classification: 'not_fair_test',
            execution: 'poor',
          ),
          row(
            'resp.close_inside',
            'not_working',
            classification: 'insufficiently_tested',
            execution: 'partly',
          ),
        ]),
      ),
    );
    expect(summary.working, 1);
    expect(summary.partly, 1);
    expect(summary.notWorking, 0);
    expect(summary.notFullyTested, 2);
    expect(summary.small, isTrue);
    expect(summary.executionProblems, 2);
    expect(summary.successes.first.sv, 'Färre centrala uppspel');
    expect(summary.problems.single.sv, 'Vi blev överspelade på kant');
    expect(summary.bonus, greaterThan(0));
  });

  // 2026-12-13: a quick evaluation counts, for less; too early counts
  // neither way; it is never a test of its own.
  test('preliminary experience weighs less; too early is neutral', () {
    ExperienceSummary of(List<Map<String, dynamic>> rows) =>
        ExperienceSummary.of(
          close,
          similarExperiences(content, close, {
            'build_up.short',
            'route.wide',
          }, bank(rows)),
        );
    final tested = of([
      for (var i = 0; i < 4; i++)
        row('resp.close_inside', 'working', execution: 'good'),
    ]);
    final quick = of([
      for (var i = 0; i < 4; i++)
        row('resp.close_inside', 'working', classification: 'preliminary'),
    ]);
    final early = of([
      row(
        'resp.close_inside',
        'too_early',
        classification: 'insufficient_data',
      ),
    ]);
    expect(quick.preliminary, 4);
    expect(quick.tests, 0);
    expect(quick.bonus, greaterThan(0));
    expect(quick.bonus, lessThan(tested.bonus));
    expect(early.bonus, 0);
    final quickEarly = of([
      row('resp.close_inside', 'too_early', classification: 'preliminary'),
    ]);
    expect(quickEarly.bonus, 0);
  });

  test('experience moves the order a little, never past the conditions', () {
    final state = EngineState(
      answers: {
        for (final (i, e) in {
          'q.build_up.type': 'short',
          'q.bu.route': 'wide',
          'q.wide.path': 'inside',
          'q.wide.cm_sensitive': 'yes',
        }.entries.indexed)
          e.key: EngineAnswer(e.key, {e.value}, order: i + 1),
      },
    );
    final plain = suggestSolutions(content, state);
    expect(plain.first.response.id, close.id);
    final failing = [
      for (var i = 0; i < 6; i++)
        row(close.id, 'not_working', classification: 'reconsider'),
    ];
    final summaries = summarizeExperiences(content, {
      'build_up.short',
      'route.wide',
    }, bank([...failing, for (var i = 0; i < 6; i++) row(trap.id, 'working')]));
    expect(summaries[close.id]!.bonus, -maxExperienceBonus);
    final moved = suggestSolutions(
      content,
      state,
      experience: {for (final e in summaries.entries) e.key: e.value.bonus},
    );
    int score(List<SolutionSuggestion> found, String id) =>
        found.firstWhere((s) => s.response.id == id).score;
    // At most a few points each way: enough between near equals, not past
    // a clearly stronger match (80 against 60 here).
    expect(score(moved, close.id), score(plain, close.id) - maxExperienceBonus);
    expect(score(moved, trap.id), score(plain, trap.id) + maxExperienceBonus);
    expect(moved.first.response.id, close.id);
    // A solution whose conditions fail is not brought in by experience.
    expect(
      suggestSolutions(
        content,
        const EngineState(),
        experience: {close.id: maxExperienceBonus},
      ).map((s) => s.response.id),
      isNot(contains(close.id)),
    );
  });

  group('in the workspace', () {
    // Fördjupat: these tests drive the in-depth view (Matchläge is the
    // default since 2026-12-13 and has its own tests).
    setUp(
      () => SharedPreferences.setMockInitialValues({
        'teamzone.analysis.live2.mode': 'deep',
      }),
    );
    final saved = TacticalExperienceFeature.source;
    tearDown(() => TacticalExperienceFeature.source = saved);

    testWidgets('the card and the sheet show earlier similar situations', (
      tester,
    ) async {
      TacticalExperienceFeature.source = _Bank([
        row(close.id, 'working', effects: ['fewer_inside']),
        row(close.id, 'working'),
        row(close.id, 'partly', classification: 'adjust'),
        row(close.id, 'not_working', classification: 'reconsider'),
      ]);
      final server = FakeAnalysisServer();
      var i = 0;
      for (final e in {
        'q.build_up.type': 'short',
        'q.bu.route': 'wide',
        'q.wide.path': 'inside',
      }.entries) {
        final id = 'a${++i}'.padRight(8, '0');
        const stamp = '2026-12-06T18:00:00.000Z';
        server.items[id] = {
          'id': id,
          'kind': 'answer',
          'definition_key': e.key,
          'definition_snapshot': {'sv': e.key, 'en': e.key},
          'recorded_at': '2026-12-06T18:00:0$i.000Z',
          'updated_at': stamp,
          'detail': {
            'values': [e.value],
          },
          'related_ids': <String>[],
          'status': 'current',
          'state': 'active',
          'revision': 1,
        };
      }
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final sync = AnalysisSync(
        eventId: 'event',
        services: server,
        store: MemoryAnalysisStore(),
        retryEvery: null,
      );
      addTearDown(sync.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('sv'),
          supportedLocales: const [Locale('sv'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: LiveAnalysisWorkspace(
              sync: sync,
              loadMatch: () async => null,
              matchChanges: const Stream.empty(),
              loadContent: () async => content,
            ),
          ),
        ),
      );
      unawaited(sync.open());
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      addTearDown(() => tester.pumpWidget(const SizedBox()));

      final card = find.byKey(Key('live2-solution-${close.id}'));
      expect(
        find.descendant(
          of: card,
          matching: find.textContaining('2 fungerade · 1 delvis · 1 inte'),
        ),
        findsOneWidget,
      );
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('live2-experience')), findsOneWidget);
      expect(find.text('Fungerade: 2'), findsOneWidget);
      expect(find.byKey(const Key('live2-experience-note')), findsOneWidget);
    });
  });

  group('Match → Erfarenheter', () {
    Future<void> open(WidgetTester tester, _Bank bank) async {
      tester.view.physicalSize = const Size(600, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('sv'),
          supportedLocales: const [Locale('sv'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: TacticalExperiencesView(
              teamId: 'team',
              source: bank,
              loadContent: () async => content,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('search, filters and recurring execution problems', (
      tester,
    ) async {
      await open(
        tester,
        _Bank([
          row(close.id, 'working', opponent: 'IK Rival'),
          row(
            close.id,
            'not_working',
            classification: 'insufficiently_tested',
            execution: 'partly',
            opponent: 'BK Grann',
            period: 2,
          ),
          row(
            close.id,
            'working',
            classification: 'not_fair_test',
            execution: 'poor',
            opponent: 'FF Fjärran',
            comment: 'Nian sov.',
          ),
          row(
            trap.id,
            'partly',
            classification: 'adjust',
            opponent: 'IK Rival',
          ),
        ]),
      );
      Finder card(String id) => find.byKey(Key('experience-$id'));
      expect(find.byType(Card), findsNWidgets(4));
      // STÄNG INSIDAN fell short twice: train what the package names.
      expect(
        find.byKey(Key('experiences-training-${close.id}')),
        findsOneWidget,
      );
      expect(find.textContaining('Pressvinklar'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('experiences-search')),
        'rival',
      );
      await tester.pumpAndSettle();
      expect(find.byType(Card), findsNWidgets(2));
      await tester.enterText(find.byKey(const Key('experiences-search')), '');
      await tester.tap(find.byKey(const Key('experiences-class-adjust')));
      await tester.pumpAndSettle();
      expect(find.byType(Card), findsOneWidget);
      await tester.tap(find.byKey(const Key('experiences-class-adjust')));
      await tester.tap(find.byKey(const Key('experiences-period-2')));
      await tester.pumpAndSettle();
      expect(find.byType(Card), findsOneWidget);
      expect(card('e${n - 2}'), findsOneWidget);
    });

    testWidgets('without the right: who it is for', (tester) async {
      await open(
        tester,
        _Bank(const [])..fail = const AnalysisRejected('not_found'),
      );
      expect(find.byKey(const Key('experiences-problem')), findsOneWidget);
    });

    testWidgets('none yet', (tester) async {
      await open(tester, _Bank(const []));
      expect(find.byKey(const Key('experiences-empty')), findsOneWidget);
    });
  });
}
