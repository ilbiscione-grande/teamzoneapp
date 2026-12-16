// T3 (2026-12-16): the tactical core's Matchläge – the ground picture in
// three taps, the deepening card, the solutions as the engine gives them,
// and the instructions with their quick evaluation (spec §15 A–E).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';

import 'support/core_content.dart';
import 'support/core_match_harness.dart';

void main() {
  final content = coreContent(eksjo: true);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<CoreRun> gullringen(WidgetTester tester) async {
    final run = CoreRun(tester, content);
    await run.open();
    for (final key in [
      'core-ground-q_a_base_formation-3-4-3',
      'core-ground-q_a_base_type-man',
      'core-ground-q_a_base_height-high',
    ]) {
      await run.tapKey(key);
    }
    return run;
  }

  group('A – the ground picture', () {
    testWidgets('three observations, three taps; the options fold', (
      tester,
    ) async {
      final run = CoreRun(tester, content);
      await run.open();
      // Empty, the first observation open at once.
      expect(find.byKey(const Key('core-layout-compact')), findsOneWidget);
      expect(
        find.byKey(const Key('core-ground-q_a_base_formation-3-4-3')),
        findsOneWidget,
      );
      expect(run.kind('answer'), isEmpty);
      await run.tapKey('core-ground-q_a_base_formation-3-4-3');
      await run.tapKey('core-ground-q_a_base_type-man');
      await run.tapKey('core-ground-q_a_base_height-high');
      expect(run.kind('answer'), hasLength(3));
      // All answered: nothing open, the values in their cells.
      expect(
        find.byKey(const Key('core-ground-skip-q_a_base_height')),
        findsNothing,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('core-ground-value-q_a_base_type')),
            )
            .data,
        'Man',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('skip registers nothing; Oklart and a change do', (
      tester,
    ) async {
      final run = CoreRun(tester, content);
      await run.open();
      await run.tapKey('core-ground-skip-q_a_base_formation');
      expect(run.kind('answer'), isEmpty);
      // The next one opened, not Oklart registered.
      await run.tapKey('core-ground-q_a_base_type-unclear');
      expect(run.kind('answer').single['detail']['values'], ['unclear']);
      // Any order: back to the skipped one, then change an answer.
      await run.tapKey('core-ground-cell-q_a_base_formation');
      await run.tapKey('core-ground-q_a_base_formation-4-4-2');
      await run.tapKey('core-ground-cell-q_a_base_type');
      await run.tapKey('core-ground-q_a_base_type-zone');
      final type = [
        for (final item in run.kind('answer'))
          if (item['definition_key'] == 'q_a_base_type') item,
      ];
      expect(type, hasLength(2));
      expect(type.last['detail']['revision'], 'change');
    });

    testWidgets('the base formation is apart and blocks nothing', (
      tester,
    ) async {
      final run = CoreRun(tester, content);
      await run.open();
      await run.tapKey('core-ground-q_a_base_formation-3-4-3');
      expect(find.byKey(const Key('core-solutions-us')), findsOneWidget);
      await run.tapKey('core-formation');
      await run.tapKey('core-ground-q_base_formation-4-2-3-1');
      expect(
        tester.widget<Text>(find.byKey(const Key('core-formation-value'))).data,
        '4-2-3-1',
      );
    });

    testWidgets('switching tracks loses nothing', (tester) async {
      final run = await gullringen(tester);
      await run.tapKey('core-activate-us');
      final question = run.question('us');
      await run.tap(find.text('De har bollen'));
      expect(find.byKey(const Key('core-ground-them')), findsOneWidget);
      await run.tapKey('core-ground-q_b_base_structure-3_2');
      await run.tap(find.text('Vi har bollen'));
      expect(run.question('us'), question);
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('core-ground-value-q_a_base_height')),
            )
            .data,
        'Hög',
      );
      expect(find.byKey(const Key('core-instructions')), findsOneWidget);
    });
  });

  group('B – the deepening', () {
    testWidgets('at most four; swipe and Hoppa register nothing', (
      tester,
    ) async {
      final run = await gullringen(tester);
      final position = tester
          .widget<Text>(find.byKey(const Key('core-question-position-us')))
          .data!;
      expect(int.parse(position.split('/').last), lessThanOrEqualTo(4));
      final first = run.question('us');
      expect(first, isNotNull);
      await tester.fling(
        find.byKey(const Key('core-question-text-us')),
        const Offset(-300, 0),
        1000,
      );
      await run.settle();
      final second = run.question('us');
      expect(second, isNot(first));
      await run.tapKey('core-question-skip-us');
      expect(run.question('us'), isNot(second));
      await run.tapKey('core-question-back-us');
      expect(run.question('us'), second);
      expect(run.kind('answer'), hasLength(3));
    });

    testWidgets('an answer moves on and the solutions follow the engine', (
      tester,
    ) async {
      final run = await gullringen(tester);
      final asked = run.question('us')!;
      await run.tapKey('core-answer-us-yes');
      expect(run.kind('answer').last['definition_key'], asked);
      expect(run.question('us'), isNot(asked));
      expect(run.picks('us'), run.engine('us'));
      // Change it from Tidigare svar: the card shows it again.
      await run.tapKey('core-answered-us');
      await run.tap(find.byKey(Key('core-question-tile-$asked')));
      expect(run.question('us'), asked);
      await run.tapKey('core-answer-us-no');
      expect(run.picks('us'), run.engine('us'));
    });
  });

  group('C – Gullringen', () {
    testWidgets('3-4-3, man, high: the engine\'s three, first marked', (
      tester,
    ) async {
      final run = await gullringen(tester);
      expect(run.picks('us'), run.engine('us'));
      expect(run.picks('us').toSet(), {'s_a01', 's_a02', 's_a10'});
      expect(find.text('Förstahandsval'), findsOneWidget);
      expect(find.byKey(const Key('core-basis-us')), findsOneWidget);
    });

    testWidgets('our 6, rotations, space behind, and a contradiction', (
      tester,
    ) async {
      final run = await gullringen(tester);
      // Whatever the card shows, answer it: Ja, Ja, then Nej against it.
      for (final answer in ['yes', 'yes', 'no', 'sometimes']) {
        if (run.question('us') == null) break;
        await run.tapKey('core-answer-us-$answer');
        expect(run.picks('us'), run.engine('us'), reason: answer);
      }
      // A ground observation against it: the order follows, nothing is
      // removed, the deeper answers are kept.
      final answers = run.kind('answer').length;
      await run.tapKey('core-ground-cell-q_a_base_type');
      await run.tapKey('core-ground-q_a_base_type-zone');
      expect(run.kind('answer').length, answers + 1);
      expect(run.picks('us'), isNotEmpty);
    });
  });

  group('D – solutions', () {
    testWidgets('one card at a time; looking is not activating', (
      tester,
    ) async {
      final run = await gullringen(tester);
      final picks = run.picks('us');
      expect(picks.length, lessThanOrEqualTo(3));
      await run.tapKey('core-pick-us-${picks[1]}');
      expect(find.byKey(Key('core-card-us-${picks[1]}')), findsOneWidget);
      expect(find.byKey(Key('core-card-us-${picks[0]}')), findsNothing);
      expect(run.kind('decision'), isEmpty);
      // Mer info opens and closes in place.
      await run.tapKey('core-more-us');
      expect(find.text('Varför'), findsOneWidget);
      // Aktivera: at once, no dialog, the match picture with it.
      await run.tapKey('core-activate-us');
      expect(find.byType(AlertDialog), findsNothing);
      final decision = run.kind('decision').single;
      expect(decision['status'], 'active');
      expect(decision['definition_key'], picks[1].split('/').first);
      final context = decision['detail']['context'] as Map;
      expect((context['answers'] as Map).keys, contains('q_a_base_type'));
      expect(decision['detail']['content'], content.versionKey);
      // Not twice.
      await run.tapKey('core-activate-us');
      expect(run.kind('decision'), hasLength(1));
      expect(find.text('Mer info'), findsOneWidget);
    });
  });

  group('E – instructions and the quick evaluation', () {
    testWidgets('four on one row; two taps; Ångra; Avsluta', (tester) async {
      final run = await gullringen(tester);
      for (final pick in run.picks('us')) {
        await run.tapKey('core-pick-us-$pick');
        await run.tapKey('core-activate-us');
      }
      await run.tap(find.text('De har bollen'));
      await run.tapKey('core-ground-q_b_base_structure-3_2');
      await run.tapKey('core-activate-them');
      final decisions = run.kind('decision');
      expect(decisions.length, greaterThanOrEqualTo(4));
      // One row, whatever the number.
      final pills = [
        for (final item in decisions)
          find.byKey(Key('core-pill-${item['id']}')),
      ];
      final row = tester.getTopLeft(pills.first).dy;
      for (final pill in pills) {
        expect(tester.getTopLeft(pill).dy, row);
      }
      // Open one: its own question, four answers.
      final id = decisions.first['id'];
      await run.tap(pills.first);
      expect(find.byKey(const Key('core-evaluation-question')), findsOneWidget);
      await run.tapKey('core-evaluate-working');
      expect(find.byKey(const Key('core-instruction-card')), findsNothing);
      expect(find.byKey(const Key('core-evaluated')), findsOneWidget);
      // Again, twice: each a situation of its own.
      for (final result in ['partly', 'working']) {
        await run.tap(pills.first);
        await run.tapKey('core-evaluate-$result');
      }
      expect(run.kind('evaluation'), hasLength(3));
      // Ångra the last: exactly that one.
      final last = run.kind('evaluation').last['id'];
      await run.tapKey('core-evaluated-undo');
      expect(run.kind('evaluation'), hasLength(2));
      expect(run.server.items[last]!['state'], 'voided');
      await run.tap(pills.first);
      expect(
        tester.widget<Text>(find.byKey(const Key('core-tally'))).data,
        '1 Ja · 1 Delvis',
      );
      // Avsluta: out of the row, into Tidigare beslut with its tally.
      await run.tapKey('core-end');
      expect(run.server.items[id]!['status'], 'closed');
      expect(find.byKey(Key('core-pill-$id')), findsNothing);
      await run.tapKey('core-past-button');
      expect(find.byKey(Key('core-past-$id')), findsOneWidget);
      expect(find.text('1 Ja · 1 Delvis'), findsOneWidget);
    });

    testWidgets('a changed match picture marks the instruction', (
      tester,
    ) async {
      final run = await gullringen(tester);
      await run.tapKey('core-activate-us');
      final id = run.kind('decision').single['id'];
      expect(find.byKey(Key('core-pill-stale-$id')), findsNothing);
      await run.tapKey('core-ground-cell-q_a_base_height');
      await run.tapKey('core-ground-q_a_base_height-low');
      expect(find.byKey(Key('core-pill-stale-$id')), findsOneWidget);
      // Still in force, its snapshot unchanged.
      final decision = run.server.items[id]!;
      expect(decision['status'], 'active');
      expect(
        (decision['detail']['context']['answers'] as Map)['q_a_base_height'],
        ['high'],
      );
    });
  });

  test('old matches keep their method; registrations map by meaning', () {
    expect(analysedWithOldMethod(emptyAnalysis()), isFalse);
    expect(
      analysedWithOldMethod(
        analysisWith({
          'content': 'eksjo.a@1.0.4',
          'values': ['yes'],
        }),
      ),
      isTrue,
    );
    expect(
      analysedWithOldMethod(
        analysisWith({
          'content': content.versionKey,
          'values': ['yes'],
        }),
      ),
      isFalse,
    );
    expect(isGround(content.question('q_a_base_type')!), isTrue);
  });
}
