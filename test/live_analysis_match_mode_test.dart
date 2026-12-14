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
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_view.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;

/// Matchläge (2026-12-13): two tracks, one tap, one box in the middle,
/// and a first half where the coach looks only now and then. Besides the
/// taps, the simulation counts what there is to read – the question, the
/// answers, the recommendation – since attention, not taps, is the cost.
void main() {
  final content = validateContent(
    jsonDecode(File(bundledContentAsset).readAsStringSync()),
  ).content!;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('two tracks in fixed places; one tap; the other stays', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844));
    await run.open();
    final us = find.byKey(const Key('mm-track-us'));
    final them = find.byKey(const Key('mm-track-them'));
    expect(us, findsOneWidget);
    expect(them, findsOneWidget);
    // Vi har bollen on top, De har bollen below.
    expect(tester.getTopLeft(us).dy, lessThan(tester.getTopLeft(them).dy));
    // No percentage, no block menu, no progress.
    expect(find.byKey(const Key('live2-solution-percent')), findsNothing);
    expect(find.byKey(const Key('live2-blocks')), findsNothing);
    expect(find.textContaining('%'), findsNothing);

    final themBefore = run.questionIn('them');
    final usBefore = run.questionIn('us');
    final usTop = tester.getTopLeft(us).dy;
    await run.answer('us');
    expect(run.kind('answer'), hasLength(1));
    // The other track stays as it was; this one moves on.
    expect(run.questionIn('them'), themBefore);
    expect(run.questionIn('us'), isNot(usBefore));
    expect(tester.getTopLeft(us).dy, usTop);
  });

  testWidgets('a swipe brings another question, never an answer', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844));
    await run.open();
    final first = run.questionIn('them');
    final second = run.questionIn('us');
    // A swipe to the left: the next in the group.
    await tester.fling(
      find.byKey(const Key('mm-track-them')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    final swiped = run.questionIn('them');
    expect(swiped, isNot(first));
    // Nothing registered, and the other track untouched.
    expect(run.kind('answer'), isEmpty);
    expect(run.questionIn('us'), second);
    // The arrow back: the first again, in its place.
    await run.touch(find.byKey(const Key('mm-prev-them')));
    expect(run.questionIn('them'), first);
    // Answer the second after all, in any order: it stays a swipe away
    // to look at and correct.
    await run.touch(find.byKey(const Key('mm-next-them')));
    expect(run.questionIn('them'), swiped);
    await run.answer('them');
    expect(run.kind('answer'), hasLength(1));
    expect(run.questionIn('them'), isNot(swiped));
    for (var i = 0; i < 6 && run.questionIn('them') != swiped; i++) {
      await run.touch(find.byKey(const Key('mm-prev-them')));
    }
    expect(run.questionIn('them'), swiped);
    expect(find.byKey(Key('mm-answered-$swiped')), findsOneWidget);
    // No progress anywhere: dots only, no count.
    expect(find.byKey(const Key('mm-dots-them')), findsOneWidget);
    expect(find.textContaining('/'), findsNothing);
  });

  testWidgets('a pattern says so; answer buttons are big enough', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(360, 640));
    await run.open();
    for (final button
        in find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith('mm-answer-'),
            )
            .evaluate()) {
      expect(button.size!.height, greaterThanOrEqualTo(48));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Använd: in force at once; evaluated again and again', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844), clock: true);
    // What a recommendation needs, behaviours seen twice.
    run.given('q.build_up.type', ['short']);
    run.given('q.bu.route', ['wide'], times: 2);
    run.given('q.wide.path', ['inside'], times: 2);
    await run.open();
    await run.minute(20);
    final recommend = find.byKey(const Key('mm-recommend'));
    expect(recommend, findsOneWidget);
    expect(
      find.descendant(of: recommend, matching: find.text('STÄNG INSIDAN')),
      findsOneWidget,
    );
    // Why, in one line: the insight behind it.
    expect(find.byKey(const Key('mm-recommend-why')), findsOneWidget);

    await run.touch(find.byKey(const Key('mm-use')));
    final decision = run.kind('decision').single;
    expect(decision['status'], 'active');
    expect((decision['detail'] as Map)['active_minute'], isNotNull);
    final id = decision['id'] as String;
    expect(find.byKey(Key('mm-active-$id')), findsOneWidget);

    await run.touch(find.byKey(Key('mm-eval-$id-partly')));
    await run.touch(find.byKey(Key('mm-eval-$id-working')));
    expect(run.kind('evaluation'), hasLength(2));
    // Still in force: evaluating is not its life.
    expect(run.server.items[id]!['status'], 'active');
    expect(find.byKey(Key('mm-active-$id')), findsOneWidget);
    expect(find.byKey(Key('mm-active-last-$id')), findsOneWidget);
  });

  testWidgets('a solution not sure yet asks; it is never the recommendation', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844));
    // Seen once: FÄLLA MITTEN and STÄNG INSIDAN are to look into.
    run.given('q.build_up.type', ['short']);
    run.given('q.bu.route', ['wide']);
    run.given('q.wide.path', ['inside']);
    await run.open();
    expect(find.byKey(const Key('mm-recommend')), findsNothing);
    // A question that settles it is asked instead, in a track: the
    // behaviour seen once, again, or what the solution still needs.
    final asked = {run.questionIn('us'), run.questionIn('them')};
    expect(
      asked.intersection({'q.wide.path', 'q.bu.route', 'q.wide.cm_sensitive'}),
      isNotEmpty,
    );
  });

  // 2026-12-14: Problem and Möjlighet as concrete situations – a
  // priority, not a lock.
  testWidgets('a problem chosen: in focus, first, and ended with Avsluta', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844));
    run.given('q.press.height', ['high'], times: 2);
    await run.open();
    final them = run.questionIn('them');
    await run.touch(find.byKey(const Key('live2-problem')));
    await run.touch(
      find.byKey(const Key('live2-situation-sit.stuck_build_up')),
    );
    expect(find.byKey(const Key('live2-focus')), findsOneWidget);
    expect(find.textContaining('Vi fastnar i uppspelet'), findsOneWidget);
    // Its question in front in Vi har bollen, with why…
    final own = content.situation('sit.stuck_build_up')!.questions;
    final us = run.questionIn('us')!;
    expect(own, contains(us));
    // …what was answered already is used, not asked again…
    expect(us, isNot('q.press.height'));
    // …and the other track still works.
    expect(run.questionIn('them'), isNotNull);
    expect(run.questionIn('them'), them);
    await run.answer('them');
    // Two given before, one now.
    expect(run.kind('answer'), hasLength(3));
    // Avsluta: the ordinary guided analysis again, the flag kept resolved.
    await run.touch(find.byKey(const Key('live2-focus-end')));
    expect(find.byKey(const Key('live2-focus')), findsNothing);
    final flag = run.kind('flag').single;
    expect(flag['detail']['situation'], 'sit.stuck_build_up');
    expect(flag['status'], 'resolved');
  });

  testWidgets('the way towards a solution, then the recommendation', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844));
    run.given('q.press.height', ['high'], times: 2);
    run.given('q.press.free_player', ['fb']);
    await run.open();
    // What it rests on and what is left, no button to use it yet.
    expect(find.byKey(const Key('mm-path')), findsOneWidget);
    expect(find.byKey(const Key('mm-path-resp.find_free_man')), findsOneWidget);
    expect(find.byKey(const Key('mm-path-left')), findsOneWidget);
    expect(find.byKey(const Key('mm-use')), findsNothing);
    // What we know shows above the question.
    expect(
      find.descendant(
        of: find.byKey(const Key('mm-track-us')),
        matching: find.textContaining('Vi vet'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('confirmed: it can be used while other questions are open', (
    tester,
  ) async {
    final run = _Run(tester, content, const Size(390, 844));
    run.given('q.press.height', ['high'], times: 2);
    run.given('q.press.free_player', ['fb'], times: 2);
    await run.open();
    expect(find.byKey(const Key('mm-path')), findsNothing);
    expect(
      find.byKey(const Key('mm-recommend-resp.find_free_man')),
      findsOneWidget,
    );
    // Other questions still open: nothing has to be answered first.
    expect(run.questionIn('us'), isNotNull);
    await run.touch(find.byKey(const Key('mm-use')));
    expect(run.kind('decision').single['status'], 'active');
  });

  testWidgets('Fördjupat and back, kept on the device', (tester) async {
    final run = _Run(tester, content, const Size(390, 844));
    await run.open();
    await run.touch(find.byKey(const Key('live2-mode')));
    expect(find.byKey(const Key('mm-track-us')), findsNothing);
    expect(find.byKey(const Key('live2-mode')), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('teamzone.analysis.live2.mode'), 'deep');
    await run.touch(find.byKey(const Key('live2-mode')));
    expect(find.byKey(const Key('mm-track-us')), findsOneWidget);
  });

  for (final entry in {
    'small phone 360x640': const Size(360, 640),
    'phone 390x844': const Size(390, 844),
  }.entries) {
    testWidgets('a first half now and then on a ${entry.key}', (tester) async {
      final run = _Run(tester, content, entry.value, clock: true);
      await run.open();
      const preferred = {
        'q.build_up.type': 'short',
        'q.bu.route': 'wide',
        'q.wide.path': 'inside',
        'q.wide.cm_sensitive': 'yes',
      };
      final glances = <double>[];
      String? decision;
      int? usedAt;
      for (var minute = 0; minute <= 30; minute++) {
        // Away from the app for ten minutes: nothing piles up.
        if (minute > 12 && minute < 23) continue;
        await run.minute(minute);
        final before = run.seconds;
        if (decision != null && minute - usedAt! >= 2 && minute.isEven) {
          run.read(4 * 2);
          await run.touch(find.byKey(Key('mm-eval-$decision-working')));
        } else if (find.byKey(const Key('mm-use')).evaluate().isNotEmpty &&
            decision == null) {
          run.readRecommendation();
          await run.touch(find.byKey(const Key('mm-use')));
          decision = run.kind('decision').single['id'] as String;
          usedAt = minute;
        } else {
          // One question, the track with the most to gain.
          final track = minute.isEven ? 'us' : 'them';
          final other = track == 'us' ? 'them' : 'us';
          if (!await run.answer(track, preferred: preferred)) {
            await run.answer(other, preferred: preferred);
          }
        }
        if (run.seconds > before) glances.add(run.seconds - before);
        // Never a list of questions waiting: one per track at most.
        expect(
          find
              .byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith('mm-q-'),
              )
              .evaluate()
              .length,
          lessThanOrEqualTo(2),
        );
      }
      expect(tester.takeException(), isNull);
      final average = glances.reduce((a, b) => a + b) / glances.length;
      final longest = glances.reduce((a, b) => a > b ? a : b);
      // ignore: avoid_print
      print(
        '${entry.key}: ${glances.length} glances, '
        'average ${average.toStringAsFixed(1)} s, longest '
        '${longest.toStringAsFixed(1)} s, ${run.scrolls} scrolls; '
        '${run.kind('answer').length} answers, decision '
        '${decision == null ? 'none' : run.server.items[decision]!['status']}, '
        '${run.kind('evaluation').length} evaluations',
      );
      // A glance of a few seconds (§18): reading included. The lines that
      // say what we know and why a question is asked (2026-12-14) cost
      // about a second a glance: 4.5 s before, under 6 s with them.
      expect(average, lessThanOrEqualTo(6));
      expect(longest, lessThanOrEqualTo(10));
      expect(decision, isNotNull, reason: 'a recommendation came up');
      expect(run.server.items[decision]!['status'], 'active');
      expect(run.kind('evaluation'), isNotEmpty);
      if (entry.value.height >= 800) expect(run.scrolls, 0);
    });
  }
}

/// One match in Matchläge, with what the coach reads and taps.
class _Run {
  _Run(this.tester, this.content, this.size, {this.clock = false});

  final WidgetTester tester;
  final AnalysisContent content;
  final Size size;
  final bool clock;
  final server = FakeAnalysisServer()..canDecide = true;
  final _changes = StreamController<void>.broadcast();
  final _start = DateTime.utc(2026, 12, 13, 18);
  var _minute = 0;
  var _given = 0;
  final _known = <String, String>{};
  var scrolls = 0;

  /// Attention spent, in seconds: a tap 1 s, a scroll 1 s, reading at
  /// four words a second, and half a second to find the place.
  var seconds = 0.0;

  void read(int words) => seconds += 0.5 + words / 4;

  int _words(String text) =>
      text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  void readRecommendation() {
    final box = find.byKey(const Key('mm-recommend'));
    var words = 0;
    for (final text
        in find.descendant(of: box, matching: find.byType(Text)).evaluate()) {
      words += _words((text.widget as Text).data ?? '');
    }
    read(words);
  }

  /// An answer already on the server; [times] over: seen again.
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

  MatchSnapshot _snapshot() => MatchSnapshot(
    eventId: 'event',
    state: 'live',
    revision: _minute,
    rosterRevision: 0,
    scoreUs: 0,
    scoreOpponent: 0,
    cursor: '',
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
            loadMatch: () async => clock ? _snapshot() : null,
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

  /// The question in [track], if any.
  String? questionIn(String track) {
    final found = find.descendant(
      of: find.byKey(Key('mm-track-$track')),
      matching: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('mm-q-'),
      ),
    );
    if (found.evaluate().isEmpty) return null;
    return (found.evaluate().first.widget.key! as ValueKey<String>).value
        .substring('mm-q-'.length);
  }

  Future<void> touch(Finder target) async {
    expect(target, findsOneWidget);
    if (target.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      scrolls++;
      seconds += 1;
    }
    await tester.tap(target);
    seconds += 1;
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Answers the question in [track]: read it and its answers, one tap (a
  /// multi-answer question settles by itself). False when there is none.
  Future<bool> answer(
    String track, {
    Map<String, String> preferred = const {},
  }) async {
    final question = questionIn(track);
    if (question == null) return false;
    final card = find.byKey(Key('mm-track-$track'));
    // What there is to read: the question, why it is asked, the answers –
    // not the track's name, which stands in the same place, nor what we
    // know when it has not changed since the last look (2026-12-14).
    var words = 0;
    for (final text
        in find.descendant(of: card, matching: find.byType(Text)).evaluate()) {
      final data = (text.widget as Text).data ?? '';
      final key = text.widget.key;
      if (key == Key('mm-known-$track')) {
        if (_known[track] == data) continue;
        _known[track] = data;
      }
      words += _words(data);
      if (Platform.environment['MM_DUMP'] != null) {
        // ignore: avoid_print
        print('  [$track] $data');
      }
    }
    read(words);
    final want = preferred[question];
    final target = want != null
        ? find.byKey(Key('mm-answer-$question-$want'))
        : find
              .descendant(
                of: card,
                matching: find.byWidgetPredicate(
                  (w) =>
                      w.key is ValueKey<String> &&
                      (w.key! as ValueKey<String>).value.startsWith(
                        'mm-answer-$question-',
                      ),
                ),
              )
              .first;
    await touch(target);
    // A multi-answer question registers by itself after 2 s.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    return true;
  }
}
