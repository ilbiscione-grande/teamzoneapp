import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';
import 'package:teamzone_app/src/shared/theme/app_theme.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Responsive Matchläge (R1–R5, docs/implementation/live-analysis-
/// responsive.md): the room decides the layout, and at every size the
/// questions, the instructions in force and their evaluation stay whole
/// and in reach – with long texts, two instructions and a recommendation
/// at once, and with bigger text.
void main() {
  final json =
      jsonDecode(File(bundledContentAsset).readAsStringSync())
          as Map<String, dynamic>;
  final content = validateContent(json).content!;
  final long = validateContent(_lengthened(json)).content!;

  // The app's own fonts: the test font draws every letter a full square,
  // far wider than the app's, and would make every layout look too small.
  setUpAll(() async {
    for (final (family, files) in [
      ('Geist', ['Regular', 'Medium', 'SemiBold', 'Bold']),
      (
        'BricolageGrotesque',
        ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'],
      ),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(
          rootBundle.load('assets/fonts/$family/$family-$file.ttf'),
        );
      }
      await loader.load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the layout rules', () {
    test('the room decides, not the device', () {
      final expected = {
        const Size(360, 640): MatchLayout.compact,
        const Size(390, 844): MatchLayout.compact,
        const Size(844, 390): MatchLayout.short,
        const Size(700, 390): MatchLayout.short,
        const Size(560, 390): MatchLayout.compact,
        const Size(768, 1024): MatchLayout.medium,
        const Size(1024, 768): MatchLayout.wide,
        const Size(1280, 800): MatchLayout.wide,
        const Size(1920, 1080): MatchLayout.wide,
      };
      for (final entry in expected.entries) {
        expect(matchLayoutFor(entry.key), entry.value, reason: '${entry.key}');
      }
    });

    test('bigger text counts as less room', () {
      expect(
        matchLayoutFor(const Size(768, 1024), textScale: 1.3),
        MatchLayout.compact,
      );
      expect(
        matchLayoutFor(const Size(1024, 768), textScale: 1.3),
        MatchLayout.medium,
      );
      expect(
        matchLayoutFor(const Size(844, 390), textScale: 1.3),
        MatchLayout.short,
      );
    });

    test('the reporting panel: from 1024, on from 1280, then as chosen', () {
      expect(reportingPanelShown(1000), isFalse);
      expect(reportingPanelShown(1100), isFalse);
      expect(reportingPanelShown(1280), isTrue);
      expect(reportingPanelShown(1100, choice: true), isTrue);
      expect(reportingPanelShown(1920, choice: false), isFalse);
      // Too narrow: hidden whatever was chosen.
      expect(reportingPanelShown(900, choice: true), isFalse);
      expect(sharedWorkspace(1100, textScale: 1.3), isFalse);
    });
  });

  const sizes = [
    Size(360, 640),
    Size(390, 844),
    Size(844, 390),
    Size(768, 1024),
    Size(1024, 768),
    Size(1280, 800),
    Size(1366, 768),
    Size(1920, 1080),
  ];

  for (final scale in const [1.0, 1.3]) {
    for (final size in sizes) {
      testWidgets(
        'whole and in reach at ${size.width.toInt()}x${size.height.toInt()}, '
        'text $scale',
        (tester) async {
          final run = _Run(tester, long, size, textScale: scale);
          // Behaviours seen twice: a recommendation; two instructions in
          // force elsewhere, one with a long text.
          run.given('q.build_up.type', ['short']);
          run.given('q.bu.route', ['wide'], times: 2);
          run.given('q.wide.path', ['inside'], times: 2);
          run.decision('d1', 'set_pieces', 'BEVAKA ZON', 'Kort.');
          run.decision(
            'd2',
            'pressing',
            'HÖG PRESS PÅ DERAS MITTBACKAR',
            'Forwards pressar mittbackarna direkt vid inspel, närmaste '
                'mittfältare kliver upp på deras sexa och ytterbackarna '
                'flyttar fram en linje så att avstånden mellan lagdelarna '
                'hålls korta hela vägen.',
          );
          await run.open();
          expect(tester.takeException(), isNull);
          // No text cut short anywhere in the analysis.
          for (final paragraph in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byKey(const Key('mm-body')),
              matching: find.byType(RichText),
            ),
          )) {
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: paragraph.text.toPlainText(),
            );
          }
          // Big enough to hit: answers and evaluations.
          for (final prefix in const ['mm-answer-', 'mm-eval-']) {
            for (final element in _keyed(prefix).evaluate()) {
              expect(
                element.size!.height,
                greaterThanOrEqualTo(48),
                reason: '$prefix at $size',
              );
            }
          }
          // The evaluation of the instruction given last is in reach
          // without scrolling; so is an answer in each track shown.
          expect(
            find.byKey(const Key('mm-eval-d2-working')).hitTestable(),
            findsOneWidget,
          );
          expect(_keyed('mm-answer-').hitTestable(), findsWidgets);
          // One answer, and the analysis moves on.
          await tester.tap(_keyed('mm-answer-').hitTestable().first);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
          expect(run.kind('answer'), hasLength(6));
          await tester.tap(find.byKey(const Key('mm-eval-d2-working')));
          await tester.pumpAndSettle();
          expect(run.kind('evaluation'), hasLength(1));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  // S5 (2026-12-14): the swipe groups, what we know, the way towards a
  // solution – whole and in reach at every size, with bigger text too.
  for (final size in sizes) {
    testWidgets('groups and the way to a solution at '
        '${size.width.toInt()}x${size.height.toInt()}, text 1.3', (
      tester,
    ) async {
      final run = _Run(tester, long, size, textScale: 1.3);
      run.given('q.press.height', ['high'], times: 2);
      run.given('q.press.free_player', ['fb']);
      await run.open();
      expect(tester.takeException(), isNull);
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byKey(const Key('mm-body')),
          matching: find.byType(RichText),
        ),
      )) {
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: paragraph.text.toPlainText(),
        );
      }
      // The way towards HITTA FRIA, whole.
      expect(find.byKey(const Key('mm-path')), findsOneWidget);
      expect(find.byKey(const Key('mm-path-left')), findsOneWidget);
      // Each track can be swiped by its arrows, big enough to hit.
      for (final track in const ['us', 'them']) {
        final next = find.byKey(Key('mm-next-$track'));
        if (next.evaluate().isEmpty) continue;
        expect(
          tester.getSize(next).height,
          greaterThanOrEqualTo(48),
          reason: '$track at $size',
        );
      }
      final next = find.byKey(const Key('mm-next-them'));
      if (next.hitTestable().evaluate().isNotEmpty) {
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(run.kind('answer'), hasLength(3));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('wide: both instructions, then the recommendation under them', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(1366, 768));
    run.given('q.build_up.type', ['short']);
    run.given('q.bu.route', ['wide'], times: 2);
    run.given('q.wide.path', ['inside'], times: 2);
    run.decision('d1', 'set_pieces', 'BEVAKA ZON', 'Kort.');
    run.decision('d2', 'pressing', 'HÖG PRESS', 'Kort.');
    await run.open();
    expect(find.byKey(const Key('mm-layout-wide')), findsOneWidget);
    final first = tester.getTopLeft(find.byKey(const Key('mm-active-d1')));
    final second = tester.getTopLeft(find.byKey(const Key('mm-active-d2')));
    final recommend = tester.getTopLeft(find.byKey(const Key('mm-recommend')));
    expect(first.dy, lessThan(second.dy));
    expect(second.dy, lessThan(recommend.dy));
    // The alternatives below, lower down; the tracks side by side.
    expect(find.byKey(const Key('mm-alternatives')), findsOneWidget);
    final us = tester.getTopLeft(find.byKey(const Key('mm-track-us')));
    final them = tester.getTopLeft(find.byKey(const Key('mm-track-them')));
    expect(us.dy, them.dy);
    expect(us.dx, lessThan(them.dx));
  });

  testWidgets('a standing tablet: the work in one place, no gap', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(768, 1024));
    run.given('q.build_up.type', ['short']);
    run.given('q.bu.route', ['wide'], times: 2);
    run.given('q.wide.path', ['inside'], times: 2);
    run.decision('d1', 'pressing', 'HÖG PRESS', 'Kort.');
    await run.open();
    expect(find.byKey(const Key('mm-layout-medium')), findsOneWidget);
    final tracksBottom = [
      for (final key in const ['mm-track-us', 'mm-track-them'])
        tester.getBottomLeft(find.byKey(Key(key))).dy,
    ].reduce((a, b) => a > b ? a : b);
    final active = tester.getRect(find.byKey(const Key('mm-active-d1')));
    final recommend = tester.getRect(find.byKey(const Key('mm-recommend')));
    // Right under the tracks, side by side: instruction left.
    expect(active.top - tracksBottom, lessThan(40));
    expect(active.top, recommend.top);
    expect(active.left, lessThan(recommend.left));
  });

  testWidgets('nothing to ask, nothing to recommend: said quietly', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(1366, 768));
    // At the start: questions, but nothing to use yet.
    await run.open();
    expect(find.byKey(const Key('mm-nothing')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Finder _keyed(String prefix) => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith(prefix),
);

/// The package with every question and answer made long, as a club's
/// own wording may be: the layout must wrap, never cut.
Map<String, dynamic> _lengthened(Map<String, dynamic> json) {
  final copy = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
  for (final question in copy['questions'] as List) {
    final label = question['label'] as Map;
    label['sv'] =
        '${label['sv']} – hur ser det ut när de spelar ut från '
        'egen planhalva under press?';
    for (final answer in (question['answers'] as List? ?? const [])) {
      final text = answer['label'] as Map;
      text['sv'] = '${text['sv']} oftast';
    }
  }
  return copy;
}

class _Run {
  _Run(this.tester, this.content, this.size, {this.textScale = 1});

  final WidgetTester tester;
  final AnalysisContent content;
  final Size size;
  final double textScale;
  final server = FakeAnalysisServer()..canDecide = true;
  final _changes = StreamController<void>.broadcast();
  var _given = 0;

  void given(String question, List<String> values, {int times = 1}) {
    for (var i = 0; i < times; i++) {
      final id = 'g${++_given}'.padRight(8, '0');
      final stamp = DateTime.utc(2026, 12, 13, 17, 0, _given).toIso8601String();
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
          if (i > 0) 'again': true,
        },
        'related_ids': <String>[],
        'status': 'current',
        'state': 'active',
        'revision': 1,
      };
    }
  }

  /// An own instruction in force in [area].
  void decision(String id, String area, String command, String text) {
    final stamp = DateTime.utc(2026, 12, 13, 17, 1, ++_given).toIso8601String();
    server.items[id] = {
      'id': id,
      'kind': 'decision',
      'definition_key': 'own',
      'definition_snapshot': {
        'sv': command,
        'en': command,
        'command': {'sv': command, 'en': command},
      },
      'recorded_at': stamp,
      'updated_at': stamp,
      'detail': {
        'area': area,
        'instruction': text,
        'own': true,
        'active_minute': 10 + _given,
      },
      'related_ids': <String>[],
      'status': 'active',
      'state': 'active',
      'revision': 1,
    };
  }

  List<Map<String, dynamic>> kind(String kind) => [
    for (final item in server.items.values)
      if (item['kind'] == kind) item,
  ];

  Future<void> open() async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sync = AnalysisSync(
      eventId: 'event',
      services: server,
      store: MemoryAnalysisStore(),
      retryEvery: null,
    );
    addTearDown(sync.dispose);
    addTearDown(_changes.close);
    final start = DateTime.utc(2026, 12, 13, 17);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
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
            loadMatch: () async => MatchSnapshot(
              eventId: 'event',
              state: 'live',
              revision: 1,
              rosterRevision: 0,
              scoreUs: 0,
              scoreOpponent: 0,
              cursor: '',
              clock: {
                'started_at': start.toIso8601String(),
                'paused_at': start
                    .add(const Duration(minutes: 30))
                    .toIso8601String(),
                'current_period': 1,
                'period_minutes': [45, 45],
              },
              facts: const [],
            ),
            matchChanges: _changes.stream,
            loadContent: () async => content,
          ),
        ),
      ),
    );
    unawaited(sync.open());
    await tester.pumpAndSettle();
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }
}
