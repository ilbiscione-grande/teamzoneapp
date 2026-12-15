// T2.2 (2026-12-15): the ground suggestions ranked by how much each
// ground observation matters to a solution (`dimensions`), counter fits,
// a deepening answer outweighing a structural hypothesis, Q_B09 and
// Q_B15 as decided. Kinds of solution, not exact points.
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

import 'support/core_content.dart';

void main() {
  final content = coreContent(eksjo: true);
  Set<String> top(EngineState state, [String? track]) => {
    for (final s in coreSolutions(content, state, track: track).top) s.key,
  };
  CoreSolution of(EngineState state, String key) =>
      coreSolutions(content, state).all.firstWhere((s) => s.key == key);

  group('ground suggestions follow the decisive observation', () {
    test('3-4-3, man, high: ROTERA, ANVÄND MV and BAKOM', () {
      final state = match({
        'a_form': '3-4-3',
        'a_type': 'man',
        'a_height': 'high',
      });
      expect(top(state, 'us'), {'s_a01', 's_a02', 's_a10'});
      // Each one is carried by its decisive dimension.
      expect(of(state, 's_a01').hypothesis['q_a_base_type'], 6);
      expect(of(state, 's_a02').hypothesis['q_a_base_height'], 6);
      expect(of(state, 's_a10').hypothesis['q_a_base_formation'], 6);
      // RUNT answers a zone press, not a man press.
      expect(of(state, 's_a07').fit, CoreFit.weak);
    });

    test('the same in any order of registration', () {
      const answers = {'a_height': 'high', 'a_form': '3-4-3', 'a_type': 'man'};
      final reversed = {
        for (final key in answers.keys.toList().reversed) key: answers[key]!,
      };
      expect(
        [for (final s in coreSolutions(content, match(answers)).all) s.key],
        [for (final s in coreSolutions(content, match(reversed)).all) s.key],
      );
    });

    test('the other base pictures of §30', () {
      expect(
        top(match({'a_form': '4-4-2', 'a_type': 'zone', 'a_height': 'mid'})),
        {'s_a08', 's_a07', 's_a05'},
      );
      expect(
        top(match({'a_form': '5-4-1', 'a_type': 'zone', 'a_height': 'low'})),
        {'s_a12', 's_a11', 's_a05'},
      );
      expect(
        top(match({'b_struct': '3_2', 'b_type': 'short', 'b_area': 'central'})),
        {'s_b01', 's_b05', 's_b09'},
      );
      final wide = top(
        match({'b_struct': '4_2', 'b_type': 'short', 'b_area': 'wide'}),
      );
      expect(wide, containsAll(['s_b02', 's_b04']));
      expect(
        top(match({'b_struct': '4_1', 'b_type': 'long', 'b_area': 'central'})),
        {'s_b10', 's_b11', 's_b12'},
      );
    });

    test('pictures not used to set the weights', () {
      // Man press without a back three: rotation and the goalkeeper.
      expect(
        top(match({'a_form': '4-4-2', 'a_type': 'man', 'a_height': 'high'})),
        containsAll(['s_a01', 's_a02']),
      );
      // Zone in 4-1-4-1: through the lines and a central overload.
      expect(
        top(match({'a_form': '4-1-4-1', 'a_type': 'zone', 'a_height': 'mid'})),
        containsAll(['s_a08', 's_a11']),
      );
      // A long build-up to the wing: still the long answers.
      expect(
        top(match({'b_struct': '4_2', 'b_type': 'long', 'b_area': 'wide'})),
        {'s_b10', 's_b11', 's_b12'},
      );
      // Short and central with three in the second line.
      expect(
        top(match({'b_struct': '2_3', 'b_type': 'short', 'b_area': 'central'})),
        containsAll(['s_b01', 's_b05']),
      );
    });

    test('one observation gives a hypothesis on its own', () {
      expect(top(match({'a_type': 'man'})).first, 's_a01');
      expect(top(match({'a_height': 'high'})), containsAll(['s_a02', 's_a09']));
    });

    test('ground observations alone never pass Grundförslag', () {
      final state = match({
        'a_form': '3-4-3',
        'a_type': 'man',
        'a_height': 'high',
        'b_struct': '4_1',
        'b_type': 'long',
        'b_area': 'central',
      });
      expect(
        coreSolutions(
          content,
          state,
        ).all.every((s) => s.level == CoreLevel.suggestion),
        isTrue,
      );
    });

    test('a back three counts against a ball over the press', () {
      final four = of(match({'a_form': '4-4-2', 'a_height': 'high'}), 's_a09');
      final three = of(match({'a_form': '3-4-3', 'a_height': 'high'}), 's_a09');
      expect(three.score, lessThan(four.score));
      expect(three.hypothesis['q_a_base_formation'], isNegative);
      expect(three.fit, CoreFit.primary, reason: 'counter, not weak');
      expect(three.fitAgainst, contains('q_a_base_formation'));
    });
  });

  group('a deepening answer outweighs the structure', () {
    const picture = {'a_form': '3-4-3', 'a_type': 'man', 'a_height': 'high'};

    test('a Ja lifts a solution past every ground suggestion', () {
      final state = match({...picture, 'a24': 'yes'});
      expect(coreSolutions(content, state).top.first.key, 's_a09');
    });

    test('a Nej takes a ground suggestion off the cards', () {
      final state = match({...picture, 'a01': 'no'});
      expect(top(state, 'us'), isNot(contains('s_a01')));
      expect(of(state, 's_a01').against, contains('q_a01'));
      final high = match({'a_height': 'high', 'a24': 'no'});
      expect(top(high, 'us'), isNot(contains('s_a09')));
    });

    test('the ground order never locks what comes next', () {
      // BAKOM WINGBACK, RUNT's formation partner, takes over at Q_A19.
      final state = match({...picture, 'a19': 'yes'});
      expect(top(state, 'us').first, 's_a10/behind_wb');
      // A weak ground fit is lifted by a concrete Ja.
      final around = of(match({...picture, 'a25': 'yes'}), 's_a07');
      expect(around.fit, CoreFit.neutral);
    });
  });

  group('the tactical interpretations', () {
    test('Q_B09 supports central control without confirming our press', () {
      final state = match({
        'b_type': 'short',
        'b_area': 'central',
        'b09': 'yes',
      });
      final close = of(state, 's_b01');
      expect(close.support, contains('q_b09'));
      expect(close.level, CoreLevel.supported);
      expect(close.intent, isNull, reason: 'not "keep what works"');
      expect(close.prerequisiteConfirmed, isFalse);
    });

    test('Q_B15 is a critical risk for TVINGA LÅNGT, not a verdict', () {
      final state = match({'b_type': 'short', 'b19': 'yes', 'b15': 'yes'});
      final force = of(state, 's_b06');
      expect(force.criticalRisk, isTrue);
      expect(force.obstacle, isFalse);
      expect(force.level, CoreLevel.supported);
      expect(force.levelReason, 'critical_risk');
      expect(top(state, 'them'), contains('s_b06'));
    });
  });

  group('validation of dimensions', () {
    List<String> issues(void Function(Map<String, dynamic> json) change) {
      final json = coreJson();
      change(json);
      return [for (final issue in validateContent(json).issues) issue.path];
    }

    Map<String, dynamic> solution(Map<String, dynamic> json, String id) =>
        (json['responses'] as List).cast<Map<String, dynamic>>().firstWhere(
          (r) => r['id'] == id,
        );

    test('a weight is 1, 2 or 3', () {
      expect(
        issues(
          (json) => solution(json, 's_a01')['dimensions'] = [
            {'question': 'q_a_base_type', 'weight': 5},
          ],
        ),
        [contains('weight')],
      );
    });

    test('a dimension is a ground observation, named once', () {
      expect(
        issues(
          (json) => solution(json, 's_a01')['dimensions'] = [
            {'question': 'q_a01', 'weight': 2},
          ],
        ),
        [contains('dimensions')],
      );
      expect(
        issues(
          (json) => solution(json, 's_a01')['dimensions'] = [
            {'question': 'q_a_base_type', 'weight': 2},
            {'question': 'q_a_base_type', 'weight': 3},
          ],
        ),
        [contains('dimensions')],
      );
    });
  });
}
