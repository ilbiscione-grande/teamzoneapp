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
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_review.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 4c: who may do what in the workspace, at
/// half-time and after the match – a reader (match.read), an analyst
/// (match.analysis) and the one who plans the match (match.plan) – and
/// every view on every screen size without overflow.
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

  const stamp = '2026-12-07T18:10:00.000Z';
  var n = 0;
  Map<String, dynamic> row(Map<String, dynamic> fields) {
    final id = 'i${++n}'.padRight(8, '0');
    return {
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
  }

  /// Their build-up via the flank and inside (STÄNG INSIDAN comes up), a
  /// Problem, and an active instruction to evaluate.
  FakeAnalysisServer match({required bool edit, required bool decide}) {
    final server = FakeAnalysisServer()
      ..canEdit = edit
      ..canDecide = decide;
    void add(Map<String, dynamic> item) => server.items[item['id']] = item;
    for (final (question, value) in [
      ('q.build_up.type', 'short'),
      ('q.bu.route', 'wide'),
      ('q.wide.path', 'inside'),
    ]) {
      add(
        row({
          'kind': 'answer',
          'definition_key': question,
          'definition_snapshot': {'sv': question, 'en': question},
          'detail': {
            'values': [value],
            'content': content.versionKey,
          },
          'status': 'current',
        }),
      );
    }
    add(
      row({
        'kind': 'flag',
        'detail': {'type': 'problem', 'area': 'press'},
        'status': 'open',
      }),
    );
    add(
      row({
        'kind': 'decision',
        'definition_key': 'resp.trap_middle',
        'definition_snapshot': {
          'sv': 'Fälla centralt',
          'en': 'Trap centrally',
          'command': {'sv': 'FÄLLA', 'en': 'TRAP'},
        },
        'detail': {
          'response': 'resp.trap_middle',
          'area': 'press',
          'instruction': 'Locka in och fäll.',
        },
        'status': 'active',
      }),
    );
    return server;
  }

  String decisionOf(FakeAnalysisServer server) =>
      server.items.values.firstWhere((item) => item['kind'] == 'decision')['id']
          as String;

  Future<void> pump(WidgetTester tester, Size size, Widget body) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: body),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  Future<void> workspace(
    WidgetTester tester,
    FakeAnalysisServer server, {
    // Tall enough that every solution card and the own instruction are
    // built (package 0.4.0 shows up to five cards).
    Size size = const Size(420, 1600),
  }) async {
    final sync = AnalysisSync(
      eventId: 'event',
      services: server,
      store: MemoryAnalysisStore(),
      retryEvery: null,
    );
    addTearDown(sync.dispose);
    unawaited(sync.open());
    await pump(
      tester,
      size,
      LiveAnalysisWorkspace(
        sync: sync,
        loadMatch: () async => null,
        matchChanges: const Stream.empty(),
        loadContent: () async => content,
      ),
    );
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    if (target.evaluate().isEmpty) {
      // Further down a short screen's list, not built yet.
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget, reason: key);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Closes the sheet on top, as the back gesture does (a full-height
  /// sheet leaves nothing outside it to tap).
  Future<void> close(WidgetTester tester) async {
    expect(find.byType(BottomSheet), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  }

  bool enabled(WidgetTester tester, String key) {
    final widget = tester.widget(find.byKey(Key(key)));
    return switch (widget) {
      ButtonStyleButton(:final onPressed) => onPressed != null,
      _ => throw StateError('$key is a ${widget.runtimeType}'),
    };
  }

  bool shown(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;

  final roles = {
    'reader': (edit: false, decide: false),
    'analyst': (edit: true, decide: false),
    'planner': (edit: true, decide: true),
  };

  for (final role in roles.entries) {
    testWidgets('the ${role.key} in the workspace and at half-time', (
      tester,
    ) async {
      final edit = role.value.edit, decide = role.value.decide;
      final server = match(edit: edit, decide: decide);
      await workspace(tester, server);
      final card = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> &&
            key.value.startsWith('live2-answer-') &&
            key.value != 'live2-answer-unclear';
      });

      // Answers, Problem, Möjlighet, Fast situation, Övrigt, Ångra.
      expect(
        tester.widget<ButtonStyleButton>(card.first).onPressed != null,
        edit,
      );
      expect(enabled(tester, 'live2-problem'), edit);
      expect(enabled(tester, 'live2-opportunity'), edit);
      expect(enabled(tester, 'live2-set-piece'), edit);
      expect(shown('live2-own'), decide);

      // A solution: choose with the plan right, save with the analysis.
      await tap(tester, 'live2-solution-resp.close_inside');
      expect(shown('live2-choose'), decide);
      expect(shown('live2-adapt'), decide);
      expect(shown('live2-save'), edit);
      await close(tester);

      // The instruction in force: evaluated by both, moved on by the plan.
      await tap(tester, 'live2-decision-${decisionOf(server)}');
      expect(shown('live2-eval-working'), edit);
      expect(shown('live2-eval-deep'), edit);
      expect(shown('live2-adjust'), decide);
      expect(shown('live2-close'), decide);
      await close(tester);

      // Half-time: the three messages are saved by the one who plans.
      await tap(tester, 'live2-picture');
      expect(find.byKey(const Key('live2-picture-sheet')), findsOneWidget);
      expect(shown('live2-picture-save'), decide);
      final message = tester.widget<TextField>(
        find.byKey(const Key('live2-message-fix')),
      );
      expect(message.readOnly, !decide);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the ${role.key} after the match', (tester) async {
      final edit = role.value.edit, decide = role.value.decide;
      final server = match(edit: edit, decide: decide);
      await pump(
        tester,
        const Size(420, 1600),
        SingleChildScrollView(
          child: LiveAnalysisReview(
            eventId: 'event',
            services: server,
            store: MemoryAnalysisStore(),
            loadContent: () async => content,
            fallback: const Text('old review'),
          ),
        ),
      );
      final id = decisionOf(server);
      expect(find.byKey(const Key('live2-review')), findsOneWidget);
      expect(shown('live2-review-eval-$id-working'), edit);
      expect(shown('live2-picture-save'), decide);
    });
  }

  final sizes = {
    'small phone': const Size(320, 568),
    'phone': const Size(390, 844),
    'phone on its side': const Size(844, 390),
    'tablet': const Size(1024, 768),
    'tablet upright': const Size(768, 1024),
    'desktop': const Size(1600, 1000),
  };

  for (final size in sizes.entries) {
    testWidgets('every view fits a ${size.key}', (tester) async {
      final server = match(edit: true, decide: true);
      await workspace(tester, server, size: size.value);
      expect(tester.takeException(), isNull, reason: 'workspace');

      for (final sheet in [
        'live2-solution-resp.close_inside',
        'live2-decision-${decisionOf(server)}',
        'live2-picture',
        'live2-problem',
        'live2-other',
      ]) {
        await tap(tester, sheet);
        expect(tester.takeException(), isNull, reason: sheet);
        await close(tester);
      }
      await tester.pumpWidget(const SizedBox());

      await pump(
        tester,
        size.value,
        SingleChildScrollView(
          child: LiveAnalysisReview(
            eventId: 'event',
            services: match(edit: true, decide: true),
            store: MemoryAnalysisStore(),
            loadContent: () async => content,
            fallback: const Text('old review'),
          ),
        ),
      );
      expect(find.byKey(const Key('live2-review')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'review');
    });
  }
}
