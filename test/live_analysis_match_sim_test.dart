import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Live Analysis 2.0, step 4c: a first half simulated in match tempo.
///
/// The match clock runs minute by minute through 25 minutes; at each
/// minute the coach glances at the workspace and answers at most one of
/// the questions it puts forward (2026-12-13: no quota, so the coach –
/// not the block – decides how much), and on the way flags a Problem, notes a
/// set piece, chooses the solution the answers bring, takes it to active
/// and evaluates it. Every touch (a tap, or a scroll to reach a button)
/// is counted at 2 s – reading included – and the sum must stay within
/// the plan's 75 s per 25 minutes (§12). Run on a small and a large
/// phone, a phone on its side and a tablet.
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

  /// Answers the coach gives, so that their build-up via the flank – and
  /// with it STÄNG INSIDAN – comes up; any other question gets its first
  /// answer.
  const preferred = {
    'q.press.height': 'high',
    'q.build_up.type': 'short',
    'q.bu.route': 'wide',
    'q.wide.path': 'inside',
  };

  const secondsPerTouch = 2;
  // Fördjupat (the deep mode, one question at a time) since 2026-12-13:
  // with no quota the coach sets the pace, and on its side the phone
  // scrolls a little. Matchläge gets its own simulation (step M3).
  const budgetSeconds = 80;

  final sizes = {
    'small phone 360x640': const Size(360, 640),
    'phone 390x844': const Size(390, 844),
    'phone on its side 844x390': const Size(844, 390),
    'tablet 1024x768': const Size(1024, 768),
  };

  // No quota per block since 2026-12-13 (Matchläge §7): questions keep
  // coming while they are worth asking, and a mark brings its own.
  testWidgets('no quota: questions keep coming; a mark brings its own', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(420, 900));
    await run.open();
    await run.minute(2);
    for (var i = 0; i < 7; i++) {
      expect(await run.answerShown(const {}), isTrue);
    }
    // A Möjlighet on the flank brings its questions.
    await run.touch(find.byKey(const Key('live2-opportunity')));
    await run.touch(find.byKey(const Key('live2-area-wide_depth')));
    final own = content.rules
        .singleWhere((r) => r.id == 'r.opportunity.wide_depth')
        .questions;
    expect(
      own.any(
        (id) => find.byKey(ValueKey('live2-card-$id')).evaluate().isNotEmpty,
      ),
      isTrue,
    );
  });

  for (final entry in sizes.entries) {
    testWidgets('25 minutes in match tempo on a ${entry.key}', (tester) async {
      final run = _Run(tester, content, entry.value);
      await run.open();

      final solution = find.byKey(
        const Key('live2-solution-resp.close_inside'),
      );
      String? decisionId;
      int? chosenAt, activeAt;
      var evaluated = false;

      for (var minute = 0; minute <= 25; minute++) {
        await run.minute(minute);
        final before = run.touches;
        if (minute == 10) {
          await run.touch(find.byKey(const Key('live2-problem')));
          await run.touch(find.byKey(const Key('live2-area-build_up')));
        }
        if (minute == 14) {
          await run.touch(find.byKey(const Key('live2-set-piece')));
          await run.touch(find.text('Vår'));
          await run.touch(find.byKey(const Key('live2-set-piece-corner')));
        }
        // The decision: chosen, then told, then active, then evaluated.
        if (decisionId != null) {
          final chip = find.byKey(Key('live2-decision-$decisionId'));
          final status = run.server.items[decisionId]!['status'];
          if (evaluated) {
            // Done with it.
          } else if (status != 'active' && minute > chosenAt!) {
            await run.touch(chip);
            await run.touch(find.byKey(const Key('live2-next-step')));
            if (run.server.items[decisionId]!['status'] == 'active') {
              activeAt = minute;
            }
          } else if (status == 'active' && minute >= activeAt! + 2) {
            await run.touch(chip);
            await run.touch(find.byKey(const Key('live2-eval-working')));
            evaluated = true;
          }
        } else if (solution.evaluate().isNotEmpty) {
          await run.choose(solution);
          decisionId = run.kind('decision').single['id'] as String;
          chosenAt = minute;
        }
        // One thing per glance: a minute spent on a mark, a set piece or
        // the decision is not also spent on a question.
        if (run.touches == before) await run.answerShown(preferred);
      }

      expect(tester.takeException(), isNull);
      final answers = run.kind('answer');
      final answered = {for (final a in answers) a['definition_key']};
      // Questions the coach calls up with a set piece (2026-12-09) are
      // counted apart: the 75 s is the guided analysis.
      final calledUp = run.calledUpTouches * secondsPerTouch;
      final screenTime = run.touches * secondsPerTouch - calledUp;
      // ignore: avoid_print
      print(
        '${entry.key}: ${run.touches} touches (${run.scrolls} to scroll) '
        '= $screenTime s of $budgetSeconds s (+ $calledUp s set piece); '
        '${answered.length} questions '
        'answered; decision ${run.server.items[decisionId]?['status']}, '
        'evaluated $evaluated',
      );
      expect(
        answered,
        containsAll(['q.build_up.type', 'q.bu.route', 'q.wide.path']),
      );
      expect(run.kind('flag'), hasLength(1));
      expect(run.kind('set_piece'), hasLength(1));
      expect(decisionId, isNotNull, reason: 'STÄNG INSIDAN came up');
      // Active, then evaluated.
      // Still in force: evaluating is not its life (2026-12-13).
      expect(run.server.items[decisionId]!['status'], 'active');
      expect(evaluated, isTrue);
      expect(run.kind('evaluation'), hasLength(1));
      expect(screenTime, lessThanOrEqualTo(budgetSeconds));
      expect(answered, contains('q.sp.their_defending'));
      expect(calledUp, lessThanOrEqualTo(8));
      // Upright, an answer never needs a scroll – but on the smallest
      // phone Fördjupat may: a solution's verification questions go first
      // since 2026-12-13 and fill the card. Matchläge, the default, is the
      // view for a glance; its own test holds it to no scroll.
      if (entry.value.height > entry.value.width) {
        expect(
          run.answerScrolls,
          lessThanOrEqualTo(entry.value.height < 700 ? 3 : 0),
        );
      }
    });
  }
}

/// One simulated match: the clock, the workspace and the touches counted.
class _Run {
  _Run(this.tester, this.content, this.size);

  final WidgetTester tester;
  final dynamic content;
  final Size size;
  final server = FakeAnalysisServer()..canDecide = true;
  final _changes = StreamController<void>.broadcast();
  final _start = DateTime.utc(2026, 12, 7, 18);
  var _minute = 0;
  var touches = 0, scrolls = 0, answerScrolls = 0, calledUpTouches = 0;

  MatchSnapshot _snapshot() => MatchSnapshot(
    eventId: 'event',
    state: 'live',
    revision: _minute,
    rosterRevision: 0,
    scoreUs: 0,
    scoreOpponent: 0,
    cursor: '',
    // Held still at the minute, half a minute in.
    clock: {
      'started_at': _start.toIso8601String(),
      'paused_at': _start
          .add(Duration(seconds: _minute * 60 + 30))
          .toIso8601String(),
      'current_period': 1,
      'period_minutes': [45, 45],
    },
    facts: const [],
  );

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
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sv'),
        supportedLocales: const [Locale('sv'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: LiveAnalysisWorkspace(
            sync: sync,
            loadMatch: () async => _snapshot(),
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

  Future<void> minute(int minute) async {
    _minute = minute;
    _changes.add(null);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  List<Map<String, dynamic>> kind(String kind) => [
    for (final item in server.items.values)
      if (item['kind'] == kind) item,
  ];

  /// One touch; a target out of view costs a scroll first.
  Future<void> touch(Finder target, {bool answer = false}) async {
    expect(target, findsOneWidget);
    if (target.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      touches++;
      scrolls++;
      if (answer) answerScrolls++;
    }
    await tester.tap(target);
    touches++;
    await tester.pumpAndSettle();
    // The sync gathers its change signals for a moment.
    await tester.pump(const Duration(seconds: 1));
  }

  static String? _key(Widget widget, String prefix) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith(prefix)
        ? key.value.substring(prefix.length)
        : null;
  }

  /// Answers the question on show, if there is one; false when none.
  Future<bool> answerShown(Map<String, String> preferred) async {
    final cards = find.byWidgetPredicate(
      (widget) => _key(widget, 'live2-card-') != null,
    );
    if (cards.evaluate().isEmpty) return false;
    final question = _key(cards.evaluate().first.widget, 'live2-card-')!;
    final answers = find.descendant(
      of: cards.first,
      matching: find.byWidgetPredicate((widget) {
        final id = _key(widget, 'live2-answer-');
        return id != null && id != 'unclear';
      }),
    );
    if (answers.evaluate().isEmpty) return false;
    final want = preferred[question];
    final target = want != null
        ? find.descendant(
            of: cards.first,
            matching: find.byKey(Key('live2-answer-$want')),
          )
        : answers.first;
    final before = touches;
    await touch(target, answer: true);
    final done = find.byKey(const Key('live2-done'));
    if (done.evaluate().isNotEmpty) await touch(done, answer: true);
    if (question.startsWith('q.sp.')) calledUpTouches += touches - before;
    return true;
  }

  /// Opens the solution and chooses it; a short screen scrolls to Välj.
  Future<void> choose(Finder solution) async {
    await touch(solution);
    final choose = find.byKey(const Key('live2-choose'));
    if (choose.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        choose,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('live2-solution-sheet')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      touches++;
      scrolls++;
    }
    await touch(choose);
  }
}
