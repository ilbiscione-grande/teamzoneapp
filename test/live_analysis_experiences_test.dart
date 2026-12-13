import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

class _Bank implements TacticalExperienceSource {
  final saved = <({String decision, String evaluation, Map extra})>[];
  Object? fail;

  @override
  Future<Map<String, dynamic>> save(
    String decisionId,
    String evaluationId,
    Map<String, dynamic> extra,
  ) async {
    final error = fail;
    if (error != null) throw error;
    saved.add((decision: decisionId, evaluation: evaluationId, extra: extra));
    return {'id': 'x'};
  }

  @override
  Future<List<Map<String, dynamic>>> list(
    String teamId, {
    List<String>? responses,
  }) async => const [];
}

/// Live Analysis 2.0, step 3b: a deep evaluation goes into the experience
/// bank once it is on the server, with what only the package knows.
void main() {
  final content = validateContent(
    jsonDecode(File(bundledContentAsset).readAsStringSync()),
  ).content!;
  const decisionId = 'd0000000';

  FakeAnalysisServer server0() {
    final server = FakeAnalysisServer()..canDecide = true;
    const stamp = '2026-12-06T18:10:00.000Z';
    server.items['a0000001'] = {
      'id': 'a0000001',
      'kind': 'answer',
      'definition_key': 'q.bu.route',
      'definition_snapshot': {'sv': 'Spelväg', 'en': 'Route'},
      'recorded_at': stamp,
      'updated_at': stamp,
      'detail': {
        'values': ['wide'],
      },
      'related_ids': <String>[],
      'status': 'current',
      'state': 'active',
      'revision': 1,
    };
    server.items[decisionId] = {
      'id': decisionId,
      'kind': 'decision',
      'definition_key': 'resp.close_inside',
      'definition_snapshot': {'sv': 'Stäng insidan', 'en': 'Close inside'},
      'recorded_at': stamp,
      'updated_at': stamp,
      'detail': {
        'response': 'resp.close_inside',
        'area': 'build_up',
        'instruction': 'Stäng insidan.',
        'active_from': 600,
      },
      'related_ids': <String>[],
      'status': 'active',
      'state': 'active',
      'revision': 1,
    };
    return server;
  }

  Future<(AnalysisSync, LiveWorkspaceController)> start(
    FakeAnalysisServer server,
    _Bank bank,
    MemoryAnalysisStore store, {
    MemoryAnalysisStore? outbox,
  }) async {
    final sync = AnalysisSync(
      eventId: 'event',
      services: server,
      store: outbox ?? MemoryAnalysisStore(),
      retryEvery: null,
    );
    addTearDown(sync.dispose);
    await sync.open();
    final controller = LiveWorkspaceController(
      sync: sync,
      content: content,
      clock: () => const AnalysisTime(
        period: 1,
        elapsedSeconds: 1200,
        displayMinute: '21',
        clockSource: 'match_clock',
      ),
      store: store,
      experiences: bank,
    );
    addTearDown(controller.dispose);
    await pumpEventQueue();
    return (sync, controller);
  }

  Future<void> evaluate(LiveWorkspaceController controller) =>
      controller.evaluateDeep(
        controller.analysis.items[decisionId]!,
        result: 'partly',
        execution: 'good',
        situations: '3-5',
        effects: ['fewer_inside', 'beaten_wide'],
        next: 'keep',
      );

  test(
    'saved with the factors, the negative effects and the expectation',
    () async {
      final server = server0();
      final bank = _Bank();
      final (_, controller) = await start(server, bank, MemoryAnalysisStore());
      await evaluate(controller);
      await pumpEventQueue();

      final saved = bank.saved.single;
      expect(saved.decision, decisionId);
      expect(server.items[saved.evaluation]?['kind'], 'evaluation');
      final extra = saved.extra;
      expect(extra['factors'], containsAll(['route.wide', 'build_up.short']));
      expect(extra['side_effects'], ['beaten_wide']);
      expect(extra['expected_effect'], isA<String>());
      expect(extra['content_version'], content.versionKey);
      expect(controller.experiences.waiting, 0);
    },
  );

  // 2026-12-13 (Matchläge): a quick evaluation is a preliminary
  // experience; the server keeps one row per decision and a deep one
  // before any quick one.
  test('a quick evaluation goes into the bank as preliminary', () async {
    final server = server0();
    final bank = _Bank();
    final (_, controller) = await start(server, bank, MemoryAnalysisStore());
    await controller.evaluateQuick(
      controller.analysis.items[decisionId]!,
      'working',
    );
    await pumpEventQueue();
    final saved = bank.saved.single;
    expect(saved.decision, decisionId);
    expect(
      (server.items[saved.evaluation]?['detail'] as Map?)?['type'],
      'quick',
    );
    // The decision stays as it was: evaluating is not its life.
    expect(server.items[decisionId]?['status'], 'active');
  });

  test('a quick evaluation waits behind a deep one, not instead', () async {
    final server = server0();
    final bank = _Bank()..fail = Exception('offline');
    final (_, controller) = await start(server, bank, MemoryAnalysisStore());
    await evaluate(controller);
    await controller.evaluateQuick(
      controller.analysis.items[decisionId]!,
      'not_working',
    );
    await pumpEventQueue();
    expect(controller.experiences.waiting, 1);
    bank.fail = null;
    await controller.evaluateQuick(
      controller.analysis.items[decisionId]!,
      'working',
    );
    await pumpEventQueue();
    final saved = bank.saved.single;
    expect(
      (server.items[saved.evaluation]?['detail'] as Map?)?['type'],
      'deep',
    );
  });

  test('offline it waits, also across a restart', () async {
    final server = server0();
    final bank = _Bank();
    final store = MemoryAnalysisStore();
    final outbox = MemoryAnalysisStore();
    final (_, controller) = await start(server, bank, store, outbox: outbox);
    server.online = false;
    bank.fail = Exception('offline');
    await evaluate(controller);
    await pumpEventQueue();
    expect(bank.saved, isEmpty);
    expect(controller.experiences.waiting, 1);

    // Back online on a new start: the evaluation reaches the server, then
    // the experience follows.
    server.online = true;
    bank.fail = null;
    final (sync2, _) = await start(server, bank, store, outbox: outbox);
    await sync2.flush();
    await pumpEventQueue();
    expect(bank.saved.single.decision, decisionId);
  });

  test('one the server refuses is dropped', () async {
    final bank = _Bank()..fail = const AnalysisRejected('invalid_experience');
    final (_, controller) = await start(server0(), bank, MemoryAnalysisStore());
    await evaluate(controller);
    await pumpEventQueue();
    expect(controller.experiences.waiting, 0);
  });
}
