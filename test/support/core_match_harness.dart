// Shared by the T3 tests: the tactical core's Matchläge in a workspace on
// the fake server, at a given size.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import '../match_live_analysis_sync_test.dart' show FakeAnalysisServer;

class CoreRun {
  CoreRun(
    this.tester,
    this.content, {
    this.size = const Size(390, 844),
    this.textScale = 1,
    FakeAnalysisServer? server,
  }) : server = server ?? (FakeAnalysisServer()..canDecide = true);

  final WidgetTester tester;

  /// Null: the workspace reads the match's content itself (D2–D4).
  final AnalysisContent? content;
  final Size size;
  final double textScale;
  final FakeAnalysisServer server;
  late AnalysisSync sync;
  final _changes = StreamController<void>.broadcast();

  Future<void> open() async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    sync = AnalysisSync(
      eventId: 'event',
      services: server,
      store: MemoryAnalysisStore(),
      retryEvery: null,
    );
    addTearDown(sync.dispose);
    addTearDown(_changes.close);
    await sync.open();
    final given = content;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: LiveAnalysisWorkspace(
            sync: sync,
            loadMatch: () async => null,
            matchChanges: _changes.stream,
            loadContent: given == null ? null : () async => given,
          ),
        ),
      ),
    );
    await settle();
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  Future<void> settle() async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder target) async {
    expect(target, findsOneWidget);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await settle();
  }

  Future<void> tapKey(String key) => tap(find.byKey(Key(key)));

  List<Map<String, dynamic>> kind(String kind) => [
    for (final item in server.items.values)
      if (item['kind'] == kind && item['state'] == 'active') item,
  ];

  /// The question on the card in [track].
  String? question(String track) {
    final found = find.byKey(Key('core-question-text-$track'));
    if (found.evaluate().isEmpty) return null;
    final text = tester.widget<Text>(found).data;
    return content?.questions
        .where((q) => q.label.of(swedish: true) == text)
        .firstOrNull
        ?.id;
  }

  /// The solutions in [track]'s picker, in order.
  List<String> picks(String track) {
    final prefix = 'core-pick-$track-';
    return [
      for (final element
          in find
              .byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith(prefix),
              )
              .evaluate())
        (element.widget.key! as ValueKey<String>).value.substring(
          prefix.length,
        ),
    ];
  }

  /// What the engine says for [track] from what the server holds.
  List<String> engine(String track) => [
    for (final s in coreSolutions(
      content!,
      engineStateFrom(sync.analysis),
      track: track,
    ).top)
      s.key,
  ];
}

MatchAnalysis emptyAnalysis() => MatchAnalysis(eventId: 'event');

/// A match with one answer item whose detail is [detail].
MatchAnalysis analysisWith(Map<String, dynamic> detail) =>
    MatchAnalysis.fromJson({
      'event_id': 'event',
      'items': [
        {
          'id': 'item-1',
          'kind': 'answer',
          'definition_key': 'q_a01',
          'recorded_at': '2026-12-16T12:00:00.000Z',
          'detail': detail,
          'status': 'current',
          'state': 'active',
          'revision': 1,
        },
      ],
    });
