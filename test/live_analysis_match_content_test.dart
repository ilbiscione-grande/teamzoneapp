// D2–D3 (2026-12-15): which content a match is analysed with, by method
// and lock, refusing what this build cannot read, and kept per content key
// for offline use. Scenarios 1–9 of the approval; the server side of
// 2, 3, 5 and 8 is in supabase/tests/live_analysis_tactical_core.local.mjs.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';

void main() {
  Map<String, dynamic> read(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> copy(Map<String, dynamic> json) =>
      jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

  final core = read('assets/live_analysis/teamzone_core.json');
  final eksjoCore = read('docs/content/eksjo-a-core.json');
  final eksjoOld = read('docs/content/packages/eksjo-a.team.json');

  Map<String, dynamic> row(String scope, Map<String, dynamic> content) => {
    'scope': scope,
    'key': (content['package'] as Map)['key'],
    'version': (content['package'] as Map)['version'],
    'content': content,
  };
  // What the server answers today on the test database after D1: the core
  // globally, Eksjö's old and new team packages, nothing locked.
  final active = [
    row('global', core),
    row('team', eksjoOld),
    row('team', eksjoCore),
  ];

  late MemoryAnalysisStore store;
  setUp(() => store = MemoryAnalysisStore());

  Future<MatchContent> load(
    String method, {
    MatchContentAnswer? answer,
    bool offline = false,
    String event = 'match',
  }) => loadMatchContent(
    event,
    method: method,
    fetch: (_) async => offline
        ? throw Exception('offline')
        : answer ?? const MatchContentAnswer(),
    store: store,
    bundle: _FileBundle(),
  );

  late String coreKey;
  setUpAll(() async {
    store = MemoryAnalysisStore();
    coreKey = (await load(
      'core',
      answer: MatchContentAnswer(packages: active),
    )).content!.versionKey;
  });

  test(
    '1 – a new match gets the core and the team package that extends it',
    () async {
      final result = await load(
        'core',
        answer: MatchContentAnswer(packages: active),
      );
      expect(result.status, MatchContentStatus.ready);
      expect(result.content!.isCore, isTrue);
      expect(result.content!.info.key, 'eksjo.a.core');
      expect(result.content!.adaptations, isNotEmpty);
      expect(result.content!.versionKey, startsWith('eksjo.a.core@1.2.0#'));
    },
  );

  test('2 – two devices build the same locked content', () async {
    final answer = MatchContentAnswer(
      locked: coreKey,
      packages: [row('global', core), row('team', eksjoCore)],
    );
    final first = await load('core', answer: answer);
    store = MemoryAnalysisStore();
    final second = await load('core', answer: answer);
    expect(first.content!.versionKey, coreKey);
    expect(second.content!.versionKey, coreKey);
    expect(first.locked, coreKey);
  });

  test('3 – an older match keeps its original content', () async {
    // Locked to Eksjö's old package on the bundled example.
    final old = await load(
      'levels',
      answer: MatchContentAnswer(packages: [row('team', eksjoOld)]),
    );
    final oldKey = old.content!.versionKey;
    final result = await load(
      // Even when the view asks for the core: the lock decides.
      'core',
      answer: MatchContentAnswer(
        locked: oldKey,
        packages: [row('team', eksjoOld)],
      ),
    );
    expect(result.status, MatchContentStatus.ready);
    expect(result.method, 'levels');
    expect(result.content!.versionKey, oldKey);
    expect(result.content!.isCore, isFalse);
  });

  test('4 – a locked match opens offline with its kept content', () async {
    await load(
      'core',
      answer: MatchContentAnswer(
        locked: coreKey,
        packages: [row('global', core), row('team', eksjoCore)],
      ),
    );
    final offline = await load('core', offline: true);
    expect(offline.status, MatchContentStatus.ready);
    expect(offline.fromCache, isTrue);
    expect(offline.content!.versionKey, coreKey);
    expect(offline.locked, coreKey);
  });

  test('5 – a new version does not reach a locked match', () async {
    final newer = copy(core);
    (newer['package'] as Map)['version'] = '1.3.0';
    // The key is the content's own: a new version must change something.
    ((newer['responses'] as List).first as Map)['priority'] = 51;
    // The server answers with the locked rows, not the newer active one.
    final locked = await load(
      'core',
      answer: MatchContentAnswer(
        locked: coreKey,
        packages: [row('global', core), row('team', eksjoCore)],
      ),
    );
    expect(locked.content!.versionKey, coreKey);
    // A match not yet locked takes the newer one (its team layer still
    // extends teamzone.core).
    final fresh = await load(
      'core',
      event: 'fresh',
      answer: MatchContentAnswer(
        packages: [row('global', newer), row('team', eksjoCore)],
      ),
    );
    expect(fresh.content!.versionKey, isNot(coreKey));
    // And if this build is handed rows that do not rebuild the lock, it
    // says so instead of analysing with them.
    final wrong = await load(
      'core',
      event: 'wrong',
      answer: MatchContentAnswer(
        locked: coreKey,
        packages: [row('global', newer), row('team', eksjoCore)],
      ),
    );
    expect(wrong.status, MatchContentStatus.incompatible);
    expect(wrong.problem, 'lock_mismatch');
    expect(wrong.content, isNull);
  });

  group('6 – a network error', () {
    test('never writes over what works', () async {
      await load('core', answer: MatchContentAnswer(packages: active));
      final before = Map.of(store.values);
      final offline = await load('core', offline: true);
      expect(store.values, before);
      expect(offline.status, MatchContentStatus.ready);
      expect(offline.fromCache, isTrue);
      expect(offline.content!.info.key, 'eksjo.a.core');
    });

    test('nothing kept: the bundled core, marked unconfirmed', () async {
      final offline = await load('core', offline: true, event: 'never');
      expect(offline.status, MatchContentStatus.unconfirmed);
      expect(offline.problem, 'offline');
      expect(offline.content!.info.key, 'teamzone.core');
      expect(store.values, isEmpty);
    });

    test('a refused answer does not replace the kept one', () async {
      await load('core', answer: MatchContentAnswer(packages: active));
      final before = Map.of(store.values);
      final future = copy(core);
      (future['settings'] as Map)['engine'] = 99;
      final refused = await load(
        'core',
        answer: MatchContentAnswer(packages: [row('global', future)]),
      );
      expect(refused.status, MatchContentStatus.incompatible);
      expect(store.values, before);
    });
  });

  group('7 – a client without support for the content', () {
    test('a newer engine is refused, not replaced', () async {
      final future = copy(core);
      (future['settings'] as Map)['engine'] = 2;
      final result = await load(
        'core',
        answer: MatchContentAnswer(packages: [row('global', future)]),
      );
      expect(result.status, MatchContentStatus.incompatible);
      expect(result.problem, 'engine');
      expect(result.content, isNull);
    });

    test('an unknown field is refused', () async {
      final future = copy(core);
      (future['responses'] as List).first['shape'] = 'new';
      final result = await load(
        'core',
        answer: MatchContentAnswer(packages: [row('global', future)]),
      );
      expect(result.status, MatchContentStatus.incompatible);
      expect(result.problem, 'invalid');
    });

    test('another schema version is refused', () async {
      final future = copy(core)..['schema_version'] = 2;
      final result = await load(
        'core',
        answer: MatchContentAnswer(packages: [row('global', future)]),
      );
      expect(result.problem, 'schema');
    });

    test('a team package the core cannot take is not left out', () async {
      final broken = copy(eksjoCore);
      (broken['adaptations'] as List).first['solution'] = 's_nothing';
      final result = await load(
        'core',
        answer: MatchContentAnswer(
          packages: [row('global', core), row('team', broken)],
        ),
      );
      expect(result.status, MatchContentStatus.incompatible);
      expect(result.problem, 'layer');
    });
  });

  test('8 – no lock and nothing registered: the active packages', () async {
    final result = await load(
      'core',
      answer: MatchContentAnswer(packages: active),
    );
    expect(result.locked, isNull);
    expect(result.status, MatchContentStatus.ready);
    // With no core on the server: the bundled core, as the server has none.
    final bare = await load(
      'core',
      event: 'bare',
      answer: MatchContentAnswer(packages: [row('team', eksjoOld)]),
    );
    expect(bare.content!.info.key, 'teamzone.core');
    expect(bare.status, MatchContentStatus.ready);
  });

  group('9 – old and new methods side by side', () {
    test('the old method never takes the core or its team package', () async {
      final result = await load(
        'levels',
        answer: MatchContentAnswer(packages: active),
      );
      expect(result.method, 'levels');
      expect(result.content!.isCore, isFalse);
      expect(result.content!.info.key, 'eksjo.a');
    });

    test('the core never takes the old team package', () async {
      final result = await load(
        'core',
        answer: MatchContentAnswer(packages: active),
      );
      expect(result.content!.info.key, 'eksjo.a.core');
      // The same content as with no old package on the server at all.
      final alone = await load(
        'core',
        event: 'alone',
        answer: MatchContentAnswer(
          packages: [row('global', core), row('team', eksjoCore)],
        ),
      );
      expect(result.content!.versionKey, alone.content!.versionKey);
    });

    test('the old workspace still gets its content', () async {
      final content = await loadLiveAnalysisContent(
        'match',
        store: store,
        source: _Source(MatchContentAnswer(packages: active)),
        bundle: _FileBundle(),
      );
      expect(content.info.key, 'eksjo.a');
    });

    test('kept content is the content: a key names nothing else', () async {
      await load('core', answer: MatchContentAnswer(packages: active));
      final key = store.values.keys.firstWhere(
        (k) => k.startsWith('content.key.'),
      );
      expect(
        key,
        'content.key.${(await load('core', offline: true)).content!.versionKey}',
      );
    });
  });
}

class _Source implements LiveAnalysisContentSource {
  _Source(this.value);
  final MatchContentAnswer value;

  @override
  Future<MatchContentAnswer> answer(String eventId) async => value;
}

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}
