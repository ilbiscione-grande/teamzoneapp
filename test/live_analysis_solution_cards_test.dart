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
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 2a: the solution cards in the workspace.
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

  /// An answer already on the server; [times] over: a behaviour seen
  /// again, so confirmed (2026-12-13).
  void given(
    FakeAnalysisServer server,
    String question,
    List<String> values, {
    int times = 1,
  }) {
    for (var i = 1; i < times; i++) {
      given(server, question, values);
    }
    final id = 'a${++seconds}'.padRight(8, '0');
    final stamp = DateTime.utc(2026, 12, 6, 18, 0, seconds).toIso8601String();
    server.items[id] = {
      'id': id,
      'kind': 'answer',
      'definition_key': question,
      'definition_snapshot': {'sv': question, 'en': question},
      'recorded_at': stamp,
      'updated_at': stamp,
      'detail': {
        'values': values,
        'content': content.versionKey,
        // Seen again: asked again, as the workspace marks it.
        if (server.items.values.any((i) => i['definition_key'] == question))
          'again': true,
      },
      'related_ids': <String>[],
      'status': 'current',
      'state': 'active',
      'revision': 1,
    };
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

  testWidgets('no solution before the answers call for one', (tester) async {
    await open(tester, FakeAnalysisServer());
    expect(find.byKey(const Key('live2-solutions')), findsNothing);
  });

  testWidgets('the answers bring their solutions; a check is a tap away', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    given(server, 'q.build_up.type', ['short']);
    given(server, 'q.bu.route', ['wide'], times: 2);
    given(server, 'q.wide.path', ['inside'], times: 2);
    await open(tester, server);

    final close = find.byKey(const Key('live2-solution-resp.close_inside'));
    final trap = find.byKey(const Key('live2-solution-resp.trap_middle'));
    expect(close, findsOneWidget);
    expect(trap, findsOneWidget);
    expect(
      find.descendant(of: close, matching: find.text('STÄNG INSIDAN')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: close,
        matching: find.textContaining('Rekommenderad'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: trap,
        matching: find.textContaining('Undersök vidare'),
      ),
      findsOneWidget,
    );
    // No percentage anywhere (2026-12-13, decision 4).
    expect(find.byKey(const Key('live2-solution-percent')), findsNothing);
    // Rekommenderad comes first.
    expect(tester.getTopLeft(close).dy, lessThan(tester.getTopLeft(trap).dy));

    // The rest is in the sheet; the open check leads to its question.
    await tap(tester, trap);
    expect(find.byKey(const Key('live2-solution-sheet')), findsOneWidget);
    // The sheet up to its full height: the list of what it builds on.
    await tester.drag(
      find.byKey(const Key('live2-solution-sheet')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('live2-check-q.wide.cm_sensitive')));
    await tap(tester, find.byKey(const Key('live2-answer-yes')).last);
    // Seen once: a behaviour, not yet a pattern.
    expect(find.textContaining('Sett en gång'), findsOneWidget);
    expect(
      find.descendant(
        of: trap,
        matching: find.textContaining('Undersök vidare'),
      ),
      findsOneWidget,
    );
    // The same tap again at once is not a second sighting (2026-12-14):
    // still to look into.
    await tap(tester, find.byKey(const Key('live2-check-q.wide.cm_sensitive')));
    await tap(tester, find.byKey(const Key('live2-answer-yes')).last);
    expect(
      find.descendant(
        of: trap,
        matching: find.textContaining('Undersök vidare'),
      ),
      findsOneWidget,
    );
    expect(
      server.items.values.where(
        (item) =>
            item['kind'] == 'answer' &&
            item['definition_key'] == 'q.wide.cm_sensitive',
      ),
      hasLength(1),
    );
  });

  testWidgets('not sure yet: Undersök vidare, grey; confirmed: green', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    given(server, 'q.bu.route', ['wide']);
    await open(tester, server);
    final close = find.byKey(const Key('live2-solution-resp.close_inside'));
    expect(close, findsOneWidget);
    expect(
      find.descendant(
        of: close,
        matching: find.textContaining('Undersök vidare'),
      ),
      findsOneWidget,
    );
    Color border() =>
        ((tester.widget<Card>(close).shape! as RoundedRectangleBorder).side)
            .color;
    expect(border(), isNot(const Color(0xFF2E7D32)));

    // All of it, seen again: Rekommenderad, green.
    given(server, 'q.build_up.type', ['short']);
    given(server, 'q.bu.route', ['wide']);
    given(server, 'q.wide.path', ['inside'], times: 2);
    await tester.pumpWidget(const SizedBox());
    await open(tester, server);
    expect(
      find.descendant(
        of: close,
        matching: find.textContaining('Rekommenderad'),
      ),
      findsOneWidget,
    );
    expect(border(), const Color(0xFF2E7D32));
  });

  // 2026-12-09: the phase is on the card's second line, not a heading;
  // three cards show, the rest behind Visa fler.
  testWidgets('each card names its phase; three show, then Visa fler', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    given(server, 'q.build_up.type', ['short']);
    given(server, 'q.bu.route', ['wide'], times: 2);
    given(server, 'q.wide.path', ['inside'], times: 2);
    given(server, 'q.on_loss.type', ['retreat']);
    await open(tester, server);
    final cards = find.byWidgetPredicate(
      (widget) =>
          widget is Card &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'live2-solution-resp.',
          ),
    );
    final shown = cards.evaluate().length;
    expect(shown, lessThanOrEqualTo(3));
    expect(
      find.descendant(
        of: find.byKey(const Key('live2-solution-phase-resp.close_inside')),
        matching: find.textContaining('De har bollen ·'),
      ),
      findsOneWidget,
    );
    final more = find.byKey(const Key('live2-solutions-more'));
    if (more.evaluate().isNotEmpty) {
      await tap(tester, more);
      expect(cards.evaluate().length, greaterThan(shown));
    }
    final settle = find.byKey(
      const Key('live2-solution-phase-resp.before_they_settle'),
    );
    expect(
      find.descendant(
        of: settle,
        matching: find.textContaining('De tappar bollen ·'),
      ),
      findsOneWidget,
    );
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    // Best first: STÄNG INSIDAN (100 %, priority 80) before INNAN DE SAMLAS.
    expect(
      top(find.byKey(const Key('live2-solution-resp.close_inside'))),
      lessThan(top(settle)),
    );
  });

  testWidgets('the sheet shows the answers given, and changes them', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    given(server, 'q.bu.route', ['wide']);
    await open(tester, server);
    await tap(
      tester,
      find.byKey(const Key('live2-solution-resp.close_inside')),
    );
    final sheet = find.byKey(const Key('live2-solution-sheet'));
    await tester.drag(sheet, const Offset(0, -300));
    await tester.pumpAndSettle();

    final given_ = find.byKey(const Key('live2-check-answer-q.bu.route'));
    final build = find.byKey(const Key('live2-check-answer-q.build_up.type'));
    expect(
      tester.widget<Text>(given_).data,
      allOf(startsWith('Ditt svar: '), isNot(contains('Passar'))),
    );
    expect(
      tester.widget<Text>(build).data,
      allOf(startsWith('Inte besvarad än'), contains('Passar: ')),
    );
    String standing() => tester
        .widget<Text>(find.byKey(const Key('live2-solution-standing')))
        .data!;
    expect(
      standing(),
      allOf(contains('Undersök vidare'), isNot(contains('%'))),
    );

    // Answered in the sheet: it stays open and follows.
    await tap(tester, find.byKey(const Key('live2-check-q.build_up.type')));
    final card = find.byKey(const Key('live2-check-card-q.build_up.type'));
    expect(card, findsOneWidget);
    await tap(
      tester,
      find.descendant(
        of: card,
        matching: find.byKey(const Key('live2-answer-short')),
      ),
    );
    expect(sheet, findsOneWidget);
    expect(card, findsNothing);
    expect(tester.widget<Text>(build).data, startsWith('Ditt svar: '));
    // Up at the top of the sheet: still to look into (seen once).
    await tester.drag(sheet, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(standing(), contains('Undersök vidare'));
    await tester.drag(sheet, const Offset(0, -300));
    await tester.pumpAndSettle();

    // Changed again: the answer before is marked.
    await tap(tester, find.byKey(const Key('live2-check-q.build_up.type')));
    final short = find.descendant(
      of: card,
      matching: find.byKey(const Key('live2-answer-short')),
    );
    expect(tester.widget(short), isA<FilledButton>());
  });

  test('each category has its own colour and words', () {
    const scheme = ColorScheme.light();
    final colours = {
      for (final category in SolutionCategory.values)
        categoryColor(category, scheme),
    };
    expect(colours, hasLength(SolutionCategory.values.length));
    expect(categoryText.keys, SolutionCategory.values);
  });
}
