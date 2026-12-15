import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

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

  /// The workspace on a phone (or [size]), with a fresh match.
  Future<AnalysisSync> open(
    WidgetTester tester,
    FakeAnalysisServer server, {
    Size size = const Size(420, 900),
  }) async {
    tester.view.physicalSize = size;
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
    // The widget's timers end with it.
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    return sync;
  }

  List<Map<String, dynamic>> kind(FakeAnalysisServer server, String kind) => [
    for (final item in server.items.values)
      if (item['kind'] == kind) item,
  ];

  Finder card(String question) => find.byKey(ValueKey('live2-card-$question'));

  /// Opens Matchbilden (one line on a phone, 2026-12-09).
  Future<void> openAnswers(WidgetTester tester) async {
    final toggle = find.byKey(const Key('live2-answers-toggle'));
    if (find
            .byKey(const Key('live2-picture-q.shape.formation'))
            .evaluate()
            .isNotEmpty ||
        toggle.evaluate().isEmpty) {
      return;
    }
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    if (key.startsWith('live2-picture-q')) await openAnswers(tester);
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    // The sync gathers its change signals for a moment.
    await tester.pump(const Duration(seconds: 1));
  }

  // 2026-12-14: area tabs instead of the block menu – going deeper by
  // hand, free of the engine's order.
  testWidgets('Fördjupat: an area tab, a question picked, answered there', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    expect(find.byKey(const Key('live2-tabs')), findsOneWidget);
    expect(find.byKey(const Key('live2-blocks')), findsNothing);
    // On a phone the tabs are a menu where the block menu stood.
    await tap(tester, 'live2-tabs');
    await tap(tester, 'live2-tab-press');
    expect(find.byKey(const Key('live2-area-list-press')), findsOneWidget);
    // A level-3 question, picked by hand though nothing calls for it.
    // The list sits under the question: scrolled to first.
    final tile = find.byKey(const Key('live2-area-q-q.six.space'));
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tap(tester, 'live2-area-q-q.six.space');
    expect(card('q.six.space'), findsOneWidget);
    expect(find.byKey(const Key('live2-stage')), findsOneWidget);
    expect(
      find.descendant(
        of: card('q.six.space'),
        matching: find.text('Taktiska samband och möjligheter'),
      ),
      findsOneWidget,
    );
    // Back to what is suggested.
    await tap(tester, 'live2-tabs');
    await tap(tester, 'live2-tab-suggested');
    expect(card('q.six.space'), findsOneWidget);
  });

  testWidgets('one tap answers; the next question comes; the picture grows', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    expect(card('q.shape.formation'), findsOneWidget);
    expect(find.text('Grundformation'), findsOneWidget);
    expect(find.text('ORGANISATION'), findsOneWidget);
    // The level, no minutes (2026-12-14).
    expect(find.text('Grundstruktur'), findsOneWidget);

    await tap(tester, 'live2-answer-4-3-3');
    final answer = kind(server, 'answer').single;
    expect(answer['definition_key'], 'q.shape.formation');
    expect(answer['status'], 'current');
    expect(answer['detail'], {
      'values': ['4-3-3'],
      'content': content.versionKey,
    });
    expect(answer['definition_snapshot']['sv'], 'Grundformation');
    // The situation is over the question: Deras press is ours with the ball.
    expect(
      find.descendant(
        of: card('q.press.height'),
        matching: find.text('VI HAR BOLLEN · Deras press'),
      ),
      findsOneWidget,
    );
    expect(card('q.press.height'), findsOneWidget);
    await openAnswers(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('live2-picture-q.shape.formation')),
        matching: find.text('4-3-3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a change replaces the answer; Ångra brings the old back', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-answer-4-3-3');
    final first = kind(server, 'answer').single;

    await tap(tester, 'live2-picture-q.shape.formation');
    // The answer given is marked; another replaces it.
    await tap(tester, 'live2-answer-4-4-2');
    final answers = kind(server, 'answer');
    expect(answers, hasLength(2));
    final second = answers.firstWhere((item) => item['id'] != first['id']);
    expect(second['related_ids'], [first['id']]);
    expect(find.text('4-4-2'), findsOneWidget);

    // The same answer again adds nothing.
    await tap(tester, 'live2-picture-q.shape.formation');
    await tap(tester, 'live2-answer-4-4-2');
    expect(kind(server, 'answer'), hasLength(2));

    await tap(tester, 'live2-undo');
    expect(server.items[second['id']]!['state'], 'voided');
    expect(server.items[first['id']]!['state'], 'active');
    expect(
      find.descendant(
        of: find.byKey(const Key('live2-picture-q.shape.formation')),
        matching: find.text('4-3-3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Hoppa sets a question aside; Ångra takes it back', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-skip');
    expect(card('q.shape.formation'), findsNothing);
    expect(card('q.press.height'), findsOneWidget);
    expect(server.items, isEmpty);
    await tap(tester, 'live2-undo');
    expect(card('q.shape.formation'), findsOneWidget);
  });

  testWidgets('the build-up shape: first line plus holding players', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-other');
    await tap(tester, 'live2-other-area-build_up');
    await tap(tester, 'live2-other-q.bu.first_line');
    for (final shape in ['2+1', '2+3', '3+2', '4+1', '4+2', '5+1']) {
      expect(find.text(shape), findsOneWidget);
    }
    await tap(tester, 'live2-answer-3-2');
    final answer = kind(server, 'answer').single;
    expect(answer['detail']['values'], ['3-2']);
    expect(answer['definition_snapshot']['answers'], [
      {'id': '3-2', 'sv': '3+2', 'en': '3+2'},
    ]);
  });

  testWidgets('the first press line: the forward alone, or with wingers', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-other');
    await tap(tester, 'live2-other-area-press');
    await tap(tester, 'live2-other-q.press.first_line');
    for (final line in ['1', '1+2', '2', '2+2', '3', '4+']) {
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(line),
        ),
        findsOneWidget,
      );
    }
    await tap(tester, 'live2-answer-1-2');
    expect(kind(server, 'answer').single['detail']['values'], ['1-2']);
  });

  // 2026-12-14: no block menu and no counter – the analysis follows
  // what we know, not the clock.
  testWidgets('the top row has no block menu and no counter', (tester) async {
    await open(tester, FakeAnalysisServer());
    expect(find.byKey(const Key('live2-blocks')), findsNothing);
    expect(find.textContaining('/8'), findsNothing);
    expect(find.text('Synkat'), findsNothing);
  });

  testWidgets('Oklart is an answer of its own', (tester) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-answer-unclear');
    expect(kind(server, 'answer').single['detail']['values'], ['unclear']);
  });

  testWidgets('a multi is toggled and given with Klar', (tester) async {
    final server = FakeAnalysisServer();
    final sync = await open(tester, server);
    // Bring the follow-up through Övrigt.
    await tap(tester, 'live2-other');
    await tap(tester, 'live2-other-area-press');
    await tester.scrollUntilVisible(
      find.byKey(const Key('live2-other-q.six.who')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live2-other-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(
      find.byKey(const Key('live2-other-list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'live2-other-q.six.who');
    await tap(tester, 'live2-answer-cf');
    await tap(tester, 'live2-answer-cm');
    expect(kind(server, 'answer'), isEmpty);
    await tap(tester, 'live2-done');
    expect(kind(server, 'answer').single['detail']['values'], ['cf', 'cm']);
    expect(currentAnswerItems(sync.analysis).keys, ['q.six.who']);
  });

  // Package 0.5.0 (2026-12-09): a set piece brings its questions at once.
  testWidgets('a set piece brings its questions', (tester) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-set-piece');
    await tap(tester, 'live2-set-piece-corner');
    final piece = kind(server, 'set_piece').single;
    expect(piece['detail'], containsPair('side', 'them'));
    expect(card('q.sp.their_delivery'), findsOneWidget);
  });

  testWidgets('Problem in an area: registered, first, and dealt with', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-problem');
    await tap(tester, 'live2-area-wide_depth');
    final flag = kind(server, 'flag').single;
    expect(flag['detail']['type'], 'problem');
    expect(flag['detail']['area'], 'wide_depth');
    expect(flag['status'], 'open');
    await tap(tester, 'live2-opportunity');
    await tap(tester, 'live2-area-wide_depth');
    // A mark on the flank brings its questions at once.
    final marked = {
      for (final type in ['problem', 'opportunity'])
        ...content.rules
            .singleWhere((r) => r.id == 'r.$type.wide_depth')
            .questions,
    };
    expect(marked.any((id) => card(id).evaluate().isNotEmpty), isTrue);

    await tester.tap(
      find.descendant(
        of: find.byKey(Key('live2-flag-${flag['id']}')),
        matching: find.byIcon(Icons.check),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(server.items[flag['id']]!['status'], 'resolved');
    expect(find.byKey(Key('live2-flag-${flag['id']}')), findsNothing);
  });

  testWidgets('a set piece: whose, then the type', (tester) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'live2-set-piece');
    await tester.tap(find.text('Vår'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, 'live2-set-piece-corner');
    final item = kind(server, 'set_piece').single;
    expect(item['detail'], {'type': 'corner', 'side': 'us'});
  });

  testWidgets('a reader without the right sees, but cannot register', (
    tester,
  ) async {
    final server = FakeAnalysisServer()..canEdit = false;
    await open(tester, server);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('live2-answer-4-3-3')),
    );
    expect(button.onPressed, isNull);
    final problem = tester.widget<TextButton>(
      find.byKey(const Key('live2-problem')),
    );
    expect(problem.onPressed, isNull);
  });

  testWidgets('a tablet shows the question beside the picture', (tester) async {
    final server = FakeAnalysisServer();
    await open(tester, server, size: const Size(1200, 800));
    await tap(tester, 'live2-answer-4-3-3');
    expect(tester.takeException(), isNull);
    final question = tester.getCenter(card('q.press.height'));
    final picture = tester.getCenter(
      find.byKey(const Key('live2-picture-q.shape.formation')),
    );
    expect(picture.dx, greaterThan(question.dx));
  });

  test('the engine reads the latest active answer; a voided one is gone', () {
    AnalysisItem item(
      String id,
      String value,
      int second, {
      bool void_ = false,
    }) => AnalysisItem.fromJson({
      'id': id,
      'kind': 'answer',
      'definition_key': 'q.press.height',
      'recorded_at': DateTime.utc(2026, 12, 6, 18, 0, second).toIso8601String(),
      'detail': {
        'values': [value],
      },
      'status': 'current',
      'state': void_ ? 'voided' : 'active',
    });
    var analysis = MatchAnalysis(
      eventId: 'e',
      items: {'a': item('a', 'high', 1), 'b': item('b', 'low', 2)},
    );
    var state = engineStateFrom(analysis);
    expect(state.answers['q.press.height']!.values, {'low'});
    expect(state.answers['q.press.height']!.changed, isTrue);
    analysis = analysis.withItem(item('b', 'low', 2, void_: true));
    state = engineStateFrom(analysis);
    expect(state.answers['q.press.height']!.values, {'high'});
    expect(state.answers['q.press.height']!.changed, isFalse);
  });

  test('the stage: the level, no minutes', () {
    expect(stageText(content, 'b1', swedish: true), 'Grundstruktur');
    expect(
      stageText(content, 'b3', swedish: false),
      'Tactical links and opportunities',
    );
  });

  test('the bundled package is used when the server has none', () async {
    final loaded = await loadLiveAnalysisContent(
      'event',
      store: MemoryAnalysisStore(),
      source: _Source(const []),
      bundle: _FileBundle(),
    );
    expect(loaded.versionKey, content.versionKey);
  });

  test('a valid server package wins; a broken one is passed over', () async {
    final json =
        jsonDecode(File(bundledContentAsset).readAsStringSync())
            as Map<String, dynamic>;
    final team = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
    (team['package'] as Map)['key'] = 'team.own';
    final store = MemoryAnalysisStore();
    final loaded = await loadLiveAnalysisContent(
      'event',
      store: store,
      source: _Source([
        {'content': team},
        {
          'content': {'schema_version': 1},
        },
      ]),
      bundle: _FileBundle(),
    );
    expect(loaded.info.key, 'team.own');
    // Offline, what the device kept is used.
    final offline = await loadLiveAnalysisContent(
      'event',
      store: store,
      source: _Source(null),
      bundle: _FileBundle(),
    );
    expect(offline.info.key, 'team.own');
  });
}

class _Source implements LiveAnalysisContentSource {
  _Source(this.rows);

  /// Null: offline.
  final List<Map<String, dynamic>>? rows;

  @override
  Future<MatchContentAnswer> answer(String eventId) async =>
      MatchContentAnswer(packages: rows ?? (throw Exception('offline')));
}

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}
