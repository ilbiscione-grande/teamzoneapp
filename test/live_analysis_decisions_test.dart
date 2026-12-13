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
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 2b: deciding on a solution, its steps, the
/// conflict question and the coach's own instruction.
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

  var seconds = 0;

  void given(FakeAnalysisServer server, String question, List<String> values) {
    final id = 'a${++seconds}'.padRight(8, '0');
    final stamp = DateTime.utc(2026, 12, 6, 18, 0, seconds).toIso8601String();
    server.items[id] = {
      'id': id,
      'kind': 'answer',
      'definition_key': question,
      'definition_snapshot': {'sv': question, 'en': question},
      'recorded_at': stamp,
      'updated_at': stamp,
      'detail': {'values': values, 'content': content.versionKey},
      'related_ids': <String>[],
      'status': 'current',
      'state': 'active',
      'revision': 1,
    };
  }

  /// Their build-up goes wide and then inside: two solutions in build_up.
  FakeAnalysisServer wideInside({bool decide = true}) {
    final server = FakeAnalysisServer()..canDecide = decide;
    given(server, 'q.build_up.type', ['short']);
    given(server, 'q.bu.route', ['wide']);
    given(server, 'q.wide.path', ['inside']);
    return server;
  }

  Future<void> open(WidgetTester tester, FakeAnalysisServer server) async {
    tester.view.physicalSize = const Size(420, 900);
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

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Opens a solution's sheet and taps [button] in it.
  Future<void> inSheet(
    WidgetTester tester,
    String response,
    String button,
  ) async {
    await tap(tester, find.byKey(Key('live2-solution-$response')));
    final target = find.byKey(Key(button));
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live2-solution-sheet')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // The buttons sit under the instruction (step 4c): bring them in view.
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  List<Map<String, dynamic>> decisions(FakeAnalysisServer server) => [
    for (final item in server.items.values)
      if (item['kind'] == 'decision') item,
  ];

  testWidgets('without the plan right a solution can only be saved', (
    tester,
  ) async {
    final server = wideInside(decide: false);
    await open(tester, server);
    await tap(
      tester,
      find.byKey(const Key('live2-solution-resp.close_inside')),
    );
    expect(find.byKey(const Key('live2-choose')), findsNothing);
    // E4: rewriting for the team needs the plan right too.
    expect(find.byKey(const Key('live2-solution-rewrite')), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await inSheet(tester, 'resp.close_inside', 'live2-save');
    final saved = decisions(server).single;
    expect(saved['status'], 'suggested');
    expect(
      find.descendant(
        of: find.byKey(const Key('live2-active')),
        matching: find.text('STÄNG INSIDAN'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Sparad'), findsOneWidget);
    expect(find.byKey(const Key('live2-own')), findsNothing);
  });

  testWidgets(
    'chosen, communicated, active, closed – with the match as it was',
    (tester) async {
      final server = wideInside();
      await open(tester, server);
      await inSheet(tester, 'resp.close_inside', 'live2-choose');

      final chosen = decisions(server).single;
      expect(chosen['status'], 'chosen');
      final detail = chosen['detail'] as Map;
      expect(detail['response'], 'resp.close_inside');
      expect(detail['area'], 'build_up');
      expect(detail.containsKey('adapted'), isFalse);
      final context = detail['context'] as Map;
      expect((context['answers'] as Map)['q.wide.path'], ['inside']);
      expect(context['standing'], 'firstChoice');

      final chip = find.byKey(Key('live2-decision-${chosen['id']}'));
      expect(
        find.descendant(
          of: find.byKey(const Key('live2-active')),
          matching: find.text('STÄNG INSIDAN'),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Vald'), findsOneWidget);
      await tap(tester, chip);
      await tap(tester, find.byKey(const Key('live2-next-step')));
      expect(chosen['status'], 'communicated');
      await tap(tester, chip);
      await tap(tester, find.byKey(const Key('live2-next-step')));
      expect(chosen['status'], 'active');
      await tap(tester, chip);
      expect(find.byKey(const Key('live2-next-step')), findsNothing);
      await tap(tester, find.byKey(const Key('live2-close')));
      expect(chosen['status'], 'closed');
      expect(find.byKey(const Key('live2-active')), findsNothing);
    },
  );

  // E4: from the sheet to the form; with no content library here it says
  // it could not load, and the match goes on.
  testWidgets('Skriv om för laget in the sheet', (tester) async {
    final server = wideInside();
    await open(tester, server);
    await inSheet(tester, 'resp.close_inside', 'live2-solution-rewrite');
    expect(
      find.textContaining('Kunde inte hämta lagets lösningar'),
      findsOneWidget,
    );
    expect(decisions(server), isEmpty);
  });

  testWidgets('a second decision in the same area asks first', (tester) async {
    final server = wideInside();
    await open(tester, server);
    await inSheet(tester, 'resp.close_inside', 'live2-choose');
    final first = decisions(server).single;

    // Called off: nothing new.
    await inSheet(tester, 'resp.trap_middle', 'live2-choose');
    expect(find.byKey(const Key('live2-conflict')), findsOneWidget);
    await tap(tester, find.text('Avbryt'));
    expect(decisions(server), hasLength(1));

    // Replaced: the first stays in the history.
    await tap(tester, find.byKey(const Key('live2-choose')));
    await tap(tester, find.byKey(const Key('live2-conflict-replace')));
    expect(first['status'], 'replaced');
    final second = decisions(server).firstWhere((item) => item != first);
    expect(second['status'], 'chosen');
    expect(second['related_ids'], [first['id']]);
  });

  testWidgets('an adapted instruction is marked so', (tester) async {
    final server = wideInside();
    await open(tester, server);
    await inSheet(tester, 'resp.close_inside', 'live2-adapt');
    await tester.enterText(
      find.byKey(const Key('live2-instruction')),
      'Nia och tia in centralt.',
    );
    await tap(tester, find.byKey(const Key('live2-instruction-done')));
    final detail = decisions(server).single['detail'] as Map;
    expect(detail['instruction'], 'Nia och tia in centralt.');
    expect(detail['adapted'], isTrue);
  });

  testWidgets('the coach\'s own instruction', (tester) async {
    final server = FakeAnalysisServer()..canDecide = true;
    await open(tester, server);
    await tap(tester, find.byKey(const Key('live2-own')));
    await tap(tester, find.byKey(const Key('live2-own-area-build_up')));
    await tester.enterText(find.byKey(const Key('live2-own-command')), 'LÅG');
    await tester.enterText(
      find.byKey(const Key('live2-instruction')),
      'Alla bakom bollen.',
    );
    await tap(tester, find.byKey(const Key('live2-instruction-done')));
    final own = decisions(server).single;
    expect(own['definition_key'], 'own');
    expect((own['detail'] as Map)['own'], isTrue);
    expect(find.text('LÅG'), findsOneWidget);
    expect(find.byTooltip('Vald'), findsOneWidget);
  });
}
