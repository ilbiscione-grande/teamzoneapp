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

/// Live Analysis 2.0, step 2a: the solution cards in the workspace.
void main() {
  final content = validateContent(
    jsonDecode(File(bundledContentAsset).readAsStringSync()),
  ).content!;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  var seconds = 0;

  /// An answer already on the server.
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
    given(server, 'q.bu.route', ['wide']);
    given(server, 'q.wide.path', ['inside']);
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
      find.descendant(of: close, matching: find.textContaining('Förstahand')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: trap, matching: find.textContaining('Att undersöka')),
      findsOneWidget,
    );
    // The first choice comes first.
    expect(tester.getTopLeft(close).dy, lessThan(tester.getTopLeft(trap).dy));

    // The rest is in the sheet; the open check leads to its question.
    await tap(tester, trap);
    expect(find.byKey(const Key('live2-solution-sheet')), findsOneWidget);
    await tap(tester, find.byKey(const Key('live2-check-q.wide.cm_sensitive')));
    await tap(tester, find.byKey(const Key('live2-answer-yes')).last);
    expect(
      find.descendant(of: trap, matching: find.textContaining('Förstahand')),
      findsOneWidget,
    );
  });
}
