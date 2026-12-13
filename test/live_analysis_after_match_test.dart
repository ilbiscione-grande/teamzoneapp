import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_review.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 4a: asking again where they changed, the
/// half-time picture with its three messages, and the review after the
/// match.
void main() {
  final content = validateContent(
    jsonDecode(File(bundledContentAsset).readAsStringSync()),
  ).content!;

  // Fördjupat: these tests drive the in-depth view (Matchläge is the
  // default since 2026-12-13 and has its own tests).
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'teamzone.analysis.live2.mode': 'deep',
    }),
  );

  const stamp = '2026-12-06T18:10:00.000Z';
  Map<String, dynamic> row(String id, Map<String, dynamic> fields) => {
    'id': id,
    'definition_snapshot': <String, dynamic>{},
    'period': 1,
    'elapsed_seconds': 540,
    'display_minute': '10',
    'recorded_at': stamp,
    'updated_at': stamp,
    'detail': <String, dynamic>{},
    'related_ids': <String>[],
    'state': 'active',
    'revision': 1,
    ...fields,
  };

  Map<String, dynamic> answer(String id) => row(id, {
    'kind': 'answer',
    'definition_key': 'q.shape.formation',
    'definition_snapshot': {'sv': 'Grundformation', 'en': 'Formation'},
    'detail': {
      'values': ['4-3-3'],
    },
    'status': 'current',
  });

  Map<String, dynamic> decision(String id) => row(id, {
    'kind': 'decision',
    'definition_key': 'resp.close_inside',
    'definition_snapshot': {
      'sv': 'Stäng insidan',
      'en': 'Close inside',
      'command': {'sv': 'STÄNG INSIDAN', 'en': 'CLOSE INSIDE'},
    },
    'detail': {
      'response': 'resp.close_inside',
      'area': 'build_up',
      'instruction': 'Nia stänger insidan.',
    },
    'status': 'active',
  });

  List<Map<String, dynamic>> kind(FakeAnalysisServer server, String kind) => [
    for (final item in server.items.values)
      if (item['kind'] == kind) item,
  ];

  Future<void> pumpApp(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: SingleChildScrollView(child: body)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  Future<void> openWorkspace(
    WidgetTester tester,
    FakeAnalysisServer server,
  ) async {
    tester.view.physicalSize = const Size(420, 1600);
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
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  test('a reopened question is asked again, and says why', () {
    EngineResult result(Set<String> reopened) => evaluateEngine(
      content,
      EngineState(
        answers: {
          'q.shape.formation': EngineAnswer('q.shape.formation', {
            '4-3-3',
          }, order: 1),
        },
        context: const EngineContext(block: 'b1'),
        reopened: reopened,
      ),
    );
    bool asked(EngineResult r) =>
        r.suggestions.any((s) => s.question.id == 'q.shape.formation');
    expect(asked(result(const {})), isFalse);
    final again = result(const {'q.shape.formation'});
    expect(asked(again), isTrue);
    expect(
      again.suggestions
          .firstWhere((s) => s.question.id == 'q.shape.formation')
          .why
          .first
          .sv,
      startsWith('Fråga igen'),
    );
  });

  testWidgets('De har ändrat sig här asks the area again', (tester) async {
    final server = FakeAnalysisServer();
    await openWorkspace(tester, server);
    await tap(tester, 'live2-answer-4-3-3');
    expect(
      find.byKey(const ValueKey('live2-card-q.shape.formation')),
      findsNothing,
    );

    await tap(tester, 'live2-other');
    await tap(tester, 'live2-other-area-organisation');
    await tap(tester, 'live2-reopen-organisation');
    expect(
      find.byKey(const ValueKey('live2-card-q.shape.formation')),
      findsOneWidget,
    );
    // Shared (2026-12-13): a change flag every leader's device reads.
    final change = kind(server, 'flag').single;
    expect((change['detail'] as Map)['type'], 'change');
    expect((change['detail'] as Map)['area'], 'organisation');
    // It is no Problem or Möjlighet on screen.
    expect(find.byKey(Key('live2-flag-${change['id']}')), findsNothing);
    // The same answer again confirms it: a new registration.
    await tap(tester, 'live2-answer-4-3-3');
    final answers = kind(server, 'answer');
    expect(answers, hasLength(2));
    expect(
      find.byKey(const ValueKey('live2-card-q.shape.formation')),
      findsNothing,
    );
  });

  testWidgets('the half-time picture: structure and three saved messages', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await openWorkspace(tester, server);
    await tap(tester, 'live2-answer-4-3-3');
    await tap(tester, 'live2-picture');
    expect(find.byKey(const Key('live2-picture-sheet')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('live2-picture-structure')),
        matching: find.text('• Grundformation: 4-3-3'),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('live2-message-fix')),
      'Stäng insidan tidigare.',
    );
    await tap(tester, 'live2-picture-save');
    final summary = kind(server, 'summary').single;
    expect(summary['definition_key'], 'live2.halftime.p1');
    expect((summary['detail'] as Map)['fix'], 'Stäng insidan tidigare.');
    expect(find.byKey(const Key('live2-picture-sheet')), findsNothing);
  });

  testWidgets('without the plan right the messages are only read', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await openWorkspace(tester, server);
    await tap(tester, 'live2-answer-4-3-3');
    await tap(tester, 'live2-picture');
    expect(find.byKey(const Key('live2-picture-save')), findsNothing);
  });

  testWidgets('after the match: finish evaluations, the match in order', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canDecide = true;
    server.items['a1'] = answer('a1');
    server.items['d1'] = decision('d1');
    server.items['o1'] = row('o1', {
      'kind': 'decision',
      'definition_key': 'own',
      'definition_snapshot': {
        'sv': 'Ensam press',
        'en': 'Ensam press',
        'command': {'sv': 'Ensam press', 'en': 'Ensam press'},
      },
      'detail': {
        'response': 'own',
        'area': 'press',
        'instruction': 'Nian pressar ensam.',
        'own': true,
      },
      'status': 'active',
    });
    await pumpApp(
      tester,
      LiveAnalysisReview(
        eventId: 'event',
        services: server,
        store: MemoryAnalysisStore(),
        loadContent: () async => content,
        fallback: const Text('old review'),
      ),
    );
    expect(find.byKey(const Key('live2-review')), findsOneWidget);
    expect(find.text('old review'), findsNothing);
    expect(find.byKey(const Key('live2-review-item-a1')), findsOneWidget);
    expect(find.byKey(const Key('live2-review-item-d1')), findsOneWidget);
    expect(find.byKey(const Key('live2-picture-live2.after')), findsOneWidget);
    // E5: only an own instruction can be saved as a solution.
    expect(find.byKey(const Key('live2-review-save-d1')), findsNothing);
    expect(find.byKey(const Key('live2-review-save-o1')), findsOneWidget);

    await tap(tester, 'live2-review-eval-d1-working');
    final evaluation = kind(server, 'evaluation').single;
    expect(evaluation['related_ids'], ['d1']);
    expect(evaluation['status'], 'working');
    expect(find.byKey(const Key('live2-review-open-d1')), findsNothing);
  });

  testWidgets('a match analysed the old way keeps its review', (tester) async {
    final server = FakeAnalysisServer();
    server.items['o1'] = row('o1', {
      'kind': 'observation',
      'definition_key': 'obs.press',
      'status': null,
    });
    await pumpApp(
      tester,
      LiveAnalysisReview(
        eventId: 'event',
        services: server,
        store: MemoryAnalysisStore(),
        loadContent: () async => content,
        fallback: const Text('old review'),
      ),
    );
    expect(find.text('old review'), findsOneWidget);
    expect(find.byKey(const Key('live2-review')), findsNothing);
  });
}
