import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 2c: quick and deep evaluation, adjusting, the
/// reminder, and "Som nu" after it works.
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

  const decisionId = 'd0000000';

  /// STÄNG INSIDAN on the pitch since 10:00 of match time.
  FakeAnalysisServer withDecision({bool decide = true}) {
    final server = FakeAnalysisServer()..canDecide = decide;
    const stamp = '2026-12-06T18:10:00.000Z';
    server.items[decisionId] = {
      'id': decisionId,
      'kind': 'decision',
      'definition_key': 'resp.close_inside',
      'definition_snapshot': {
        'sv': 'Stäng insidan',
        'en': 'Close inside',
        'command': {'sv': 'STÄNG INSIDAN', 'en': 'CLOSE INSIDE'},
      },
      'period': 1,
      'elapsed_seconds': 540,
      'display_minute': '10',
      'recorded_at': stamp,
      'updated_at': stamp,
      'detail': {
        'response': 'resp.close_inside',
        'area': 'build_up',
        'instruction': 'Nia stänger insidan.',
        'active_from': 600,
      },
      'related_ids': <String>[],
      'status': 'active',
      'state': 'active',
      'revision': 1,
    };
    return server;
  }

  Future<void> open(WidgetTester tester, FakeAnalysisServer server) async {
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

  Map<String, dynamic> decision(FakeAnalysisServer server) =>
      server.items[decisionId]!;
  List<Map<String, dynamic>> evaluations(FakeAnalysisServer server) => [
    for (final item in server.items.values)
      if (item['kind'] == 'evaluation') item,
  ];

  testWidgets('one tap: it works – and Som nu is offered', (tester) async {
    final server = withDecision();
    await open(tester, server);
    expect(find.byKey(const Key('live2-solution-resp.keep')), findsNothing);

    await tap(tester, 'live2-decision-$decisionId');
    await tap(tester, 'live2-eval-working');
    final evaluation = evaluations(server).single;
    expect(evaluation['status'], 'working');
    expect(evaluation['related_ids'], [decisionId]);
    expect((evaluation['detail'] as Map)['type'], 'quick');
    // Evaluating does not end or change the instruction (2026-12-13).
    expect(decision(server)['status'], 'active');
    expect(find.byKey(const Key('live2-solution-resp.keep')), findsOneWidget);

    // What was said is in the sheet.
    await tap(tester, 'live2-decision-$decisionId');
    expect(
      find.byKey(Key('live2-evaluation-${evaluation['id']}')),
      findsOneWidget,
    );
  });

  testWidgets('too early changes nothing on the decision', (tester) async {
    final server = withDecision();
    await open(tester, server);
    await tap(tester, 'live2-decision-$decisionId');
    await tap(tester, 'live2-eval-too_early');
    expect(evaluations(server).single['status'], 'too_early');
    expect(decision(server)['status'], 'active');
  });

  testWidgets('without the plan right: evaluate, but not decide', (
    tester,
  ) async {
    final server = withDecision(decide: false);
    await open(tester, server);
    await tap(tester, 'live2-decision-$decisionId');
    expect(find.byKey(const Key('live2-adjust')), findsNothing);
    await tap(tester, 'live2-eval-not_working');
    expect(evaluations(server).single['status'], 'not_working');
    expect(decision(server)['status'], 'active');
  });

  testWidgets('deep: carried out apart from what it gave, then adjusted', (
    tester,
  ) async {
    final server = withDecision();
    await open(tester, server);
    await tap(tester, 'live2-decision-$decisionId');
    await tap(tester, 'live2-eval-deep');
    await tap(tester, 'live2-deep-result-partly');
    await tap(tester, 'live2-deep-exec-poor');
    await tap(tester, 'live2-deep-sit-3-5');
    await tap(tester, 'live2-deep-effect-beaten_wide');
    await tester.enterText(
      find.byKey(const Key('live2-deep-note')),
      'Nian kom sent.',
    );
    await tap(tester, 'live2-deep-next-change');
    await tester.enterText(
      find.byKey(const Key('live2-deep-instruction')),
      'Tian stänger insidan, nian följer.',
    );
    await tap(tester, 'live2-deep-save');

    final detail = evaluations(server).single['detail'] as Map;
    expect(detail['type'], 'deep');
    expect(detail['execution'], 'poor');
    expect(detail['situations'], '3-5');
    expect(detail['effects'], ['beaten_wide']);
    expect(detail['note'], 'Nian kom sent.');
    expect(detail['decision'], 'change');
    expect(evaluations(server).single['status'], 'partly');
    expect(decision(server)['status'], 'adjusted');
    final now = decision(server)['detail'] as Map;
    expect(now['instruction'], 'Tian stänger insidan, nian följer.');
    expect(now['adapted'], isTrue);
  });

  testWidgets('deep with Avsluta closes it', (tester) async {
    final server = withDecision();
    await open(tester, server);
    await tap(tester, 'live2-decision-$decisionId');
    await tap(tester, 'live2-eval-deep');
    await tap(tester, 'live2-deep-result-not_working');
    await tap(tester, 'live2-deep-next-stop');
    await tap(tester, 'live2-deep-save');
    expect(decision(server)['status'], 'closed');
    expect(find.byKey(const Key('live2-active')), findsNothing);
  });

  testWidgets('Justera gives a new instruction', (tester) async {
    final server = withDecision();
    await open(tester, server);
    await tap(tester, 'live2-decision-$decisionId');
    await tap(tester, 'live2-adjust');
    await tester.enterText(
      find.byKey(const Key('live2-instruction')),
      'Lägre, stäng insidan.',
    );
    await tap(tester, 'live2-instruction-done');
    expect(decision(server)['status'], 'adjusted');
    expect(
      (decision(server)['detail'] as Map)['instruction'],
      'Lägre, stäng insidan.',
    );
    expect(evaluations(server), isEmpty);
  });

  test(
    'the reminder counts match time since it applied or was evaluated',
    () async {
      final server = withDecision();
      final sync = AnalysisSync(
        eventId: 'event',
        services: server,
        store: MemoryAnalysisStore(),
        retryEvery: null,
      );
      addTearDown(sync.dispose);
      await sync.open();
      var seconds = 840;
      final controller = LiveWorkspaceController(
        sync: sync,
        content: content,
        clock: () => AnalysisTime(
          period: 1,
          elapsedSeconds: seconds,
          displayMinute: '${seconds ~/ 60 + 1}',
          clockSource: 'match_clock',
        ),
      );
      addTearDown(controller.dispose);
      AnalysisItem item() => sync.analysis.items[decisionId]!;

      expect(controller.needsEvaluation(item()), isFalse, reason: '4 min');
      seconds = 900;
      expect(controller.needsEvaluation(item()), isTrue, reason: '5 min');
      await controller.evaluateQuick(item(), 'partly');
      expect(controller.needsEvaluation(item()), isFalse);
      seconds = 1200;
      expect(controller.needsEvaluation(item()), isTrue);
      await controller.close(item());
      expect(controller.needsEvaluation(item()), isFalse);
    },
  );
}
