import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 4b: packages laid on each other (global ← club
/// ← team), the import check, Analysinnehåll, and Eksjö's team package.
void main() {
  Map<String, dynamic> read(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> copy(Map<String, dynamic> json) =>
      jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
  final bundled = read(bundledContentAsset);
  const eksjoPath = 'docs/content/packages/eksjo-a.team.json';
  final eksjo = read(eksjoPath);

  // Fördjupat: these tests drive the in-depth view (Matchläge is the
  // default since 2026-12-13 and has its own tests).
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'teamzone.analysis.live2.mode': 'deep',
    }),
  );

  test('a layer adds and replaces by id, in place', () {
    final merged = mergeContentJson(
      {
        'schema_version': 1,
        'package': {'key': 'a'},
        'settings': {
          'max_solutions': 3,
          'suggestions_per_block': {'b1': 5},
        },
        'questions': [
          {'id': 'q1', 'priority': 10},
          {'id': 'q2', 'priority': 20},
        ],
      },
      {
        'schema_version': 1,
        'package': {'key': 'b'},
        'settings': {
          'suggestions_per_block': {'b2': 4},
        },
        'questions': [
          {'id': 'q1', 'priority': 99},
          {'id': 'q3', 'priority': 30},
        ],
        'principles': [
          {'id': 'p1'},
        ],
      },
    );
    expect((merged['package'] as Map)['key'], 'b');
    expect(merged['settings'], {
      'max_solutions': 3,
      'suggestions_per_block': {'b1': 5, 'b2': 4},
    });
    expect(merged['questions'], [
      {'id': 'q1', 'priority': 99},
      {'id': 'q2', 'priority': 20},
      {'id': 'q3', 'priority': 30},
    ]);
    expect(merged['principles'], [
      {'id': 'p1'},
    ]);
  });

  test("Eksjö's package lies on TeamZone's: principles and its command", () {
    final layered = layerContent(bundled, [eksjo]);
    expect(layered.layers.single.issues, isEmpty);
    final content = layered.content;
    expect(content.versionKey, 'eksjo.a@1.0.0');
    expect(content.principles.map((p) => p.id), [
      'eksjo.guiding',
      'eksjo.tempo',
      'eksjo.transitions',
      'eksjo.defending',
    ]);
    expect(content.response('resp.lock_wide')!.command.sv, 'FÄLLA KANT');
    // Everything else is TeamZone's.
    final base = layerContent(bundled, const []).content;
    expect(content.questions.length, base.questions.length);
    expect(content.responses.length, base.responses.length);
  });

  test('a layer that breaks the content is passed over', () {
    final broken = copy(eksjo);
    (broken['package'] as Map)['version'] = '1.0.1';
    broken['questions'] = [
      {
        'id': 'q.eksjo.x',
        'block': 'b9',
        'area': 'build_up',
        'type': 'single',
        'label': {'sv': 'x', 'en': 'x'},
        'answers': [
          {
            'id': 'a',
            'label': {'sv': 'a', 'en': 'a'},
          },
        ],
      },
    ];
    final layered = layerContent(bundled, [eksjo, broken]);
    expect(layered.layers.first.issues, isEmpty);
    expect(layered.layers.last.issues, isNotEmpty);
    expect(layered.content.versionKey, 'eksjo.a@1.0.0');
  });

  group('the loader', () {
    Future<String> load(List<Map<String, dynamic>> rows) async =>
        (await loadLiveAnalysisContent(
          'event',
          store: MemoryAnalysisStore(),
          source: _Source(rows),
          bundle: _FileBundle(),
        )).versionKey;

    test('team on the bundled package when TeamZone has none', () async {
      expect(
        await load([
          {'scope': 'team', 'content': eksjo},
        ]),
        'eksjo.a@1.0.0',
      );
    });

    test("TeamZone's global package is the base", () async {
      final global = copy(bundled);
      (global['package'] as Map)
        ..['key'] = 'teamzone.global'
        ..['version'] = '1.0.0';
      final rows = [
        {'scope': 'global', 'content': global},
      ];
      expect(await load(rows), 'teamzone.global@1.0.0');
      expect(
        await load([
          ...rows,
          {'scope': 'team', 'content': eksjo},
        ]),
        'eksjo.a@1.0.0',
      );
    });
  });

  group('the import check', () {
    test('a team package is checked on what it lies on', () {
      final check = checkContentImport(
        jsonEncode(eksjo),
        scope: 'team',
        base: bundled,
      );
      expect(check.ok, isTrue);
      expect(check.content!.principles, hasLength(4));
    });

    test('wrong level, not JSON, unknown references', () {
      expect(
        checkContentImport(
          jsonEncode(eksjo),
          scope: 'club',
          base: bundled,
        ).issues.single.code,
        'scope',
      );
      expect(
        checkContentImport(
          '{',
          scope: 'team',
          base: bundled,
        ).issues.single.code,
        'json',
      );
      final bad = copy(eksjo);
      (bad['principles'] as List).add({
        'id': 'eksjo.x',
        'label': {'sv': 'x', 'en': 'x'},
        'area': 'nowhere',
      });
      final check = checkContentImport(
        jsonEncode(bad),
        scope: 'team',
        base: bundled,
      );
      expect(check.ok, isFalse);
      expect(check.issues.map((i) => i.path).join(), contains('principles'));
    });
  });

  group('Analysinnehåll', () {
    Future<_Library> open(
      WidgetTester tester, {
      Set<String> may = const {'team'},
      String file = '',
    }) async {
      final source = _Library(may);
      tester.view.physicalSize = const Size(420, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('sv'),
          supportedLocales: const [Locale('sv'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: ContentLibraryView(
              teamId: 'team',
              source: source,
              pickFile: () async => (name: 'paket.json', text: file),
              loadBase: () async => bundled,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return source;
    }

    testWidgets('the head coach imports the team package', (tester) async {
      final source = await open(tester, file: jsonEncode(eksjo));
      expect(find.text('Exempelpaketet som följer med appen.'), findsOneWidget);
      expect(find.byKey(const Key('content-import-club')), findsNothing);
      await tester.tap(find.byKey(const Key('content-import-team')));
      await tester.pumpAndSettle();
      expect(find.textContaining('4 principer'), findsOneWidget);
      await tester.tap(find.byKey(const Key('content-import-confirm')));
      await tester.pumpAndSettle();
      expect(source.imported.single.$1, 'team');
      expect(source.imported.single.$2, eksjo);
      expect(find.text('IF Eksjö Fotboll A – spelidé · 1.0.0'), findsOneWidget);

      // Going back to TeamZone's alone.
      await tester.tap(find.byKey(const Key('content-retire-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('content-retire-confirm')));
      await tester.pumpAndSettle();
      expect(source.retired, ['p1']);
    });

    testWidgets('a broken file is explained and not sent', (tester) async {
      final source = await open(tester, file: '{"schema_version": 1}');
      await tester.tap(find.byKey(const Key('content-import-team')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('content-import-issues')), findsOneWidget);
      expect(source.imported, isEmpty);
    });

    testWidgets('without the right: no import, export only', (tester) async {
      final source = await open(tester, may: const {});
      source.rows.add(_row('p0', 'team', 'active'));
      await tester.drag(
        find.byKey(const Key('content-library')),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('content-import-team')), findsNothing);
      expect(find.byKey(const Key('content-export-p0')), findsOneWidget);
      expect(find.byKey(const Key('content-retire-p0')), findsNothing);
    });
  });

  testWidgets('the half-time picture shows the team\'s playing idea', (
    tester,
  ) async {
    final content = layerContent(bundled, [eksjo]).content;
    final server = FakeAnalysisServer()..canDecide = true;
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
    await tester.tap(find.byKey(const Key('live2-picture')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('live2-picture-principles')),
        matching: find.text('• Kontrollera tempot.'),
      ),
      findsOneWidget,
    );
  });
}

Map<String, dynamic> _row(String id, String scope, String status) => {
  'id': id,
  'scope': scope,
  'key': 'eksjo.a',
  'version': '1.0.0',
  'status': status,
  'title': {
    'sv': 'IF Eksjö Fotboll A – spelidé',
    'en': 'IF Eksjö Fotboll A – playing idea',
  },
  'imported_at': '2026-12-07T10:00:00Z',
  'imported_by': 'Ledare',
};

class _Library implements ContentLibrarySource {
  _Library(this.may);
  final Set<String> may;
  final rows = <Map<String, dynamic>>[];
  final imported = <(String, Map<String, dynamic>)>[];
  final retired = <String>[];

  @override
  Future<ContentLibrary> list(String teamId) async => ContentLibrary.fromJson({
    'may_import': {for (final scope in may) scope: true},
    'packages': rows,
  });

  @override
  Future<Map<String, dynamic>> export(String packageId, String teamId) async =>
      const {};

  @override
  Future<Map<String, dynamic>> import(
    String scope,
    String? teamId,
    Map<String, dynamic> content,
  ) async {
    imported.add((scope, content));
    rows.add(_row('p${imported.length}', scope, 'active'));
    return const {};
  }

  @override
  Future<void> retire(String packageId) async {
    retired.add(packageId);
    for (final row in rows) {
      if (row['id'] == packageId) row['status'] = 'retired';
    }
  }
}

class _Source implements LiveAnalysisContentSource {
  _Source(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Future<MatchContentAnswer> answer(String eventId) async =>
      MatchContentAnswer(packages: rows);
}

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}
