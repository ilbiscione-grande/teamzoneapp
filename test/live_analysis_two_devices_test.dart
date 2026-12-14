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

/// Live Analysis 2.0, step 1e: two leaders analyse the same match on two
/// devices; what one registers, the other sees.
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

  /// Two phones side by side, each with its own sync and device store.
  Future<void> open(WidgetTester tester, FakeAnalysisServer server) async {
    tester.view.physicalSize = const Size(840, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget device(String name) {
      final sync = AnalysisSync(
        eventId: 'event',
        services: server,
        store: MemoryAnalysisStore(),
        retryEvery: null,
      );
      addTearDown(sync.dispose);
      unawaited(sync.open());
      return Expanded(
        child: KeyedSubtree(
          key: Key(name),
          child: LiveAnalysisWorkspace(
            sync: sync,
            loadMatch: () async => null,
            matchChanges: const Stream.empty(),
            loadContent: () async => content,
          ),
        ),
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: Row(children: [device('a'), device('b')])),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  Finder on(String device, String key) => find.descendant(
    of: find.byKey(Key(device)),
    matching: find.byKey(Key(key)),
  );

  /// A tap on [device], then the other device hears of it (the server's
  /// signal, gathered for a moment, then a read).
  Future<void> tap(WidgetTester tester, String device, String key) async {
    final target = on(device, key);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  /// Opens Matchbilden on [device] (one line on a phone, 2026-12-09).
  Future<void> openAnswers(WidgetTester tester, String device) async {
    final row = on(device, 'live2-picture-q.shape.formation');
    final toggle = on(device, 'live2-answers-toggle');
    if (row.evaluate().isNotEmpty || toggle.evaluate().isEmpty) return;
    // To the middle: at the bottom edge the bar below would cover it
    // (more solution cards since 2026-12-13).
    await Scrollable.ensureVisible(toggle.evaluate().first, alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }

  Future<Finder> picture(
    WidgetTester tester,
    String device,
    String text,
  ) async {
    await openAnswers(tester, device);
    return find.descendant(
      of: on(device, 'live2-picture-q.shape.formation'),
      matching: find.text(text),
    );
  }

  // S5 (2026-12-14): a situation one leader picks is the other's focus
  // too, and either can end it.
  testWidgets('a problem chosen on one device is in focus on the other', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'a', 'live2-problem');
    // The sheet opens over both devices (one app in the test).
    await tester.tap(
      find.byKey(const Key('live2-situation-sit.past_our_press')),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(on('a', 'live2-focus'), findsOneWidget);
    expect(on('b', 'live2-focus'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('b')),
        matching: find.textContaining('De spelar förbi vår press'),
      ),
      findsOneWidget,
    );
    // B ends it; A's band goes too.
    await tap(tester, 'b', 'live2-focus-end');
    expect(on('a', 'live2-focus'), findsNothing);
    expect(on('b', 'live2-focus'), findsNothing);
  });

  testWidgets('an answer, a change and an undo reach the other device', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);

    await tap(tester, 'a', 'live2-answer-4-3-3');
    expect(await picture(tester, 'b', '4-3-3'), findsOneWidget);
    // B moves on too: the question is answered.
    expect(on('b', 'live2-card-q.shape.formation'), findsNothing);
    expect(on('b', 'live2-card-q.press.height'), findsOneWidget);

    // B sees it differently and changes it; A follows.
    await openAnswers(tester, 'b');
    await tap(tester, 'b', 'live2-picture-q.shape.formation');
    await tester.tap(find.byKey(const Key('live2-answer-4-4-2')).last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(await picture(tester, 'a', '4-4-2'), findsOneWidget);

    // Ångra on A takes back A's own step only: B's change stands.
    await tap(tester, 'a', 'live2-undo');
    expect(await picture(tester, 'a', '4-4-2'), findsOneWidget);
    expect(await picture(tester, 'b', '4-4-2'), findsOneWidget);
    expect(
      server.items.values.where((item) => item['state'] == 'active'),
      hasLength(1),
    );
  });

  testWidgets('a Problem marked on one device is dealt with on the other', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    await tap(tester, 'a', 'live2-problem');
    await tester.tap(find.byKey(const Key('live2-area-build_up')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final flag = server.items.values.single;
    expect(on('b', 'live2-flag-${flag['id']}'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: on('b', 'live2-flag-${flag['id']}'),
        matching: find.byIcon(Icons.check),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(on('a', 'live2-flag-${flag['id']}'), findsNothing);
    expect(server.items[flag['id']]!['status'], 'resolved');
  });

  testWidgets('offline: registered at once, sent when back, then shared', (
    tester,
  ) async {
    final server = FakeAnalysisServer();
    await open(tester, server);
    server.online = false;
    await tap(tester, 'a', 'live2-answer-4-3-3');
    // A shows it at once; nothing has reached the server or B.
    expect(await picture(tester, 'a', '4-3-3'), findsOneWidget);
    expect(server.items, isEmpty);
    expect(await picture(tester, 'b', '4-3-3'), findsNothing);

    server.online = true;
    // Back: the next registration takes the waiting one along.
    await tap(tester, 'a', 'live2-answer-high');
    expect(server.items, hasLength(2));
    expect(await picture(tester, 'b', '4-3-3'), findsOneWidget);
  });
}
