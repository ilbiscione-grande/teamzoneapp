// T2.1 (spec "TeamZone Live Analysis – T2.1", 2026-12-14): the new tests
// 1–18 (§23) and match pictures not used to set the weights (§24). They
// check tactical behaviour – the kind of solution, the level, what is
// asked – not exact points. Test 15 is in
// live_analysis_version_conflict_test.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_questions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

import 'support/core_content.dart';

void main() {
  final content = coreContent(eksjo: true);
  const long = {'b_type': 'long', 'b_area': 'central'};
  const shortCentral = {'b_type': 'short', 'b_area': 'central'};

  CoreSolution of(
    EngineState state,
    String key, {
    Set<String> recheck = const {},
  }) => coreSolutions(
    content,
    state,
    recheck: recheck,
  ).all.firstWhere((s) => s.key == key);
  CoreQuestion? suggested(EngineState state, String track, String id) =>
      coreQuestions(
        content,
        state,
        track: track,
        pinned: id,
      ).where((x) => x.question.id == id).firstOrNull;

  test('1 – long central build-up whatever the structure', () {
    for (final structure in ['3_2', '4_1', '4_2']) {
      final state = match({'b_struct': structure, ...long});
      expect(cards(content, state, 'them').toSet(), {
        's_b10',
        's_b11',
        's_b12',
      }, reason: structure);
      // Short-build-up solutions activated by the structure are weak here.
      for (final s in coreSolutions(content, state, track: 'them').all) {
        if (!{'s_b10', 's_b11', 's_b12'}.contains(s.solution.id)) {
          expect(s.fit, CoreFit.weak, reason: '$structure ${s.key}');
        }
      }
    }
  });

  test('2 – long build-up to the wing: receivers, depth, second balls', () {
    final state = match({
      'b_struct': '4_2',
      'b_type': 'long',
      'b_area': 'wide',
    });
    final first = asked(content, state, 'them');
    expect(first.take(3).toSet(), {'q_b14', 'q_b15', 'q_b16'});
    for (final trap in ['q_b09', 'q_b10', 'q_b11', 'q_b12', 'q_b37']) {
      expect(first, isNot(contains(trap)));
    }
    // Target player or depth decides which comes first.
    final target = match({'b_type': 'long', 'b_area': 'wide', 'b14': 'yes'});
    expect(cards(content, target, 'them').first, 's_b10');
    final depth = match({'b_type': 'long', 'b_area': 'wide', 'b15': 'yes'});
    expect(cards(content, depth, 'them').first, 's_b12');
  });

  test('3 – Q_A13 Ja keeps position switches and handovers in play', () {
    final state = match({'a_type': 'mixed', 'a13': 'yes'});
    final next = coreQuestions(content, state, track: 'us');
    final ids = [for (final x in next) x.question.id];
    expect(ids, containsAll(['q_a01', 'q_a14']));
    expect(
      next.firstWhere((x) => x.question.id == 'q_a01').reasons,
      contains('complement'),
    );
    // Q_A13 identifies the behaviour: ROTERA is Stöds, not yet recommended.
    final rotate = of(state, 's_a01');
    expect(rotate.level, CoreLevel.supported);
    expect(rotate.levelReason, 'identify_only');
    // Q_A01 Ja shows the possibility.
    expect(
      of(match({'a_type': 'mixed', 'a13': 'yes', 'a01': 'yes'}), 's_a01').level,
      CoreLevel.recommended,
    );
    // Q_A14 Ja (they hand over) lowers it again.
    final handover = of(
      match({'a_type': 'mixed', 'a13': 'yes', 'a01': 'yes', 'a14': 'yes'}),
      's_a01',
    );
    expect(handover.against, contains('q_a14'));
    expect(
      handover.score,
      lessThan(
        of(
          match({'a_type': 'mixed', 'a13': 'yes', 'a01': 'yes'}),
          's_a01',
        ).score,
      ),
    );
  });

  test('4 – the wingback steps out: BAKOM WINGBACK recommended', () {
    final state = match({
      'a_form': '3-4-3',
      'a_type': 'man',
      'a_height': 'high',
      'a19': 'yes',
    });
    final wing = of(state, 's_a10/behind_wb');
    expect(wing.level, CoreLevel.recommended);
    expect(wing.levelReason, 'concrete_yes');
    expect(wing.solution.prerequisites, isNotEmpty);
    expect(wing.solution.risks, isNotEmpty);
    expect(wing.check, isNotNull, reason: 'the prerequisite is still shown');
    expect(cards(content, state, 'us').first, 's_a10/behind_wb');
  });

  test('5 – wrong-way central receiver: supported, Q_B37 next', () {
    final state = match({...shortCentral, 'b09': 'yes'});
    final trap = of(state, 's_b05');
    expect(trap.level, CoreLevel.supported);
    expect(trap.levelReason, 'requires_missing');
    expect(trap.missing, ['q_b37']);
    expect(trap.intent, 'exploit');
    expect(asked(content, state, 'them').first, 'q_b37');
  });

  test('6 – … and we can press at once: FÄLLA MITTEN recommended', () {
    final state = match({...shortCentral, 'b09': 'yes', 'b37': 'yes'});
    final trap = of(state, 's_b05');
    expect(trap.level, CoreLevel.recommended);
    expect(trap.levelReason, 'requires_met');
    expect(trap.prerequisiteConfirmed, isTrue);
    expect(trap.check, isNull);
  });

  test('7 – … and we cannot: FÄLLA MITTEN and STYR IN get an obstacle', () {
    final state = match({...shortCentral, 'b09': 'yes', 'b37': 'no'});
    for (final key in ['s_b05', 's_b03']) {
      expect(of(state, key).obstacle, isTrue, reason: key);
      expect(cards(content, state, 'them'), isNot(contains(key)));
    }
  });

  test('8 – narrow low zone, no wing overload: VÄND and RUNT first', () {
    final state = match({'a_type': 'zone', 'a_height': 'low', 'a27': 'yes'});
    final shown = cards(content, state, 'us');
    expect(shown.take(2).toSet(), {'s_a12', 's_a07'});
    final wide = of(state, 's_a11/wide');
    expect(wide.primarySupported, isFalse, reason: 'a hypothesis only');
    expect(shown.indexOf('s_a11/wide'), anyOf(-1, 2));
  });

  test('9 – central overload: the central variant, Eksjö in the middle', () {
    final state = match({'a_type': 'zone', 'a31': 'yes'});
    final central = of(state, 's_a11/central');
    expect(central.level, CoreLevel.recommended);
    expect(central.teamInstruction!.sv, contains('mötande 9:a'));
    expect(central.instruction.sv, contains('centralt'));
    // Nej leaves the central variant out, not ÖVERBELASTA.
    final no = match({'a_type': 'zone', 'a31': 'no'});
    final keys = {for (final s in coreSolutions(content, no).all) s.key};
    expect(keys, isNot(contains('s_a11/central')));
    expect(keys.any((k) => k.startsWith('s_a11')), isTrue);
    // Ibland: situational.
    final sometimes = of(
      match({'a_type': 'zone', 'a31': 'sometimes'}),
      's_a11/central',
    );
    expect(sometimes.situational, isTrue);
    expect(sometimes.level, CoreLevel.supported);
  });

  test('10 – varied build-up and area: what drives the variation', () {
    final state = match({'b_type': 'varied', 'b_area': 'varied'});
    final first = asked(content, state, 'them');
    final drivers = {
      'q_b19',
      'q_b20',
      'q_b21',
      'q_b22',
      'q_b33',
      'q_b34',
      'q_b35',
      'q_b36',
    };
    expect(first.where(drivers.contains), hasLength(4));
    expect(
      first.take(2).every({'q_b33', 'q_b34', 'q_b35', 'q_b36'}.contains),
      isTrue,
    );
    // Varierat is not "every solution equally relevant".
    expect(
      coreSolutions(
        content,
        state,
        track: 'them',
      ).all.every((s) => s.level == CoreLevel.suggestion),
      isTrue,
    );
  });

  test('11 – a manageable risk is shown, not disqualifying', () {
    final supported = match({
      'b_type': 'short',
      'b_area': 'wide',
      'b08': 'yes',
    });
    final risky = match({
      ...{'b_type': 'short', 'b_area': 'wide', 'b08': 'yes'},
      'b27': 'yes',
    });
    final lock = of(risky, 's_b04');
    expect(lock.risks.single.severity, 'manageable');
    expect(lock.risks.single.label.sv, contains('bortre ytterbacken säkrar'));
    expect(lock.level, CoreLevel.recommended);
    expect(lock.score, lessThan(of(supported, 's_b04').score));
    // A critical risk blocks the recommendation.
    final force = of(
      match({'b_type': 'short', 'b19': 'yes', 'b15': 'yes'}),
      's_b06',
    );
    expect(force.criticalRisk, isTrue);
    expect(force.level, isNot(CoreLevel.recommended));
  });

  test('12 – zone becomes man: old zone answers count for nothing', () {
    final before = match({'a_type': 'zone', 'a07': 'yes', 'a12': 'yes'});
    expect(of(before, 's_a08').level, CoreLevel.recommended);
    final after = match({'a_type': 'man', 'a07': 'yes', 'a12': 'yes'});
    final recheck = {'q_a07', 'q_a12'};
    final all = coreSolutions(content, after, recheck: recheck).all;
    for (final s in all) {
      expect(s.level, isNot(CoreLevel.recommended), reason: s.key);
      expect(s.support, isNot(contains('q_a07')));
    }
    expect(
      all.map((s) => s.key),
      isNot(contains('s_a11/wide')),
      reason: 'no variant without current support',
    );
    // Kept as history.
    expect(after.answers.keys, containsAll(['q_a07', 'q_a12']));
    // A stale Ja never confirms, nor lifts an obstacle.
    final trap = of(
      match({...shortCentral, 'b09': 'yes', 'b29': 'yes', 'b37': 'yes'}),
      's_b05',
      recheck: {'q_b37'},
    );
    expect(trap.obstacle, isTrue);
    expect(trap.prerequisiteConfirmed, isFalse);
    expect(trap.contradiction, isEmpty);
  });

  test('13 – the order of registration changes nothing', () {
    const answers = {
      'a_form': '3-4-3',
      'a_type': 'man',
      'a_height': 'high',
      'a19': 'yes',
      'a01': 'sometimes',
    };
    final keys = answers.keys.toList();
    List<String> orderOf(List<String> order) => [
      for (final s in coreSolutions(
        content,
        match({for (final k in order) k: answers[k]!}),
        track: 'us',
      ).all)
        '${s.key} ${s.level.name}',
    ];
    final reference = orderOf(keys);
    for (final order in [
      keys.reversed.toList(),
      [keys[2], keys[0], keys[1], keys[4], keys[3]],
      [keys[3], keys[1], keys[4], keys[0], keys[2]],
    ]) {
      expect(orderOf(order), reference);
    }
  });

  test('14 – ground observations alone are never Stöds', () {
    for (final state in [
      match({'a_form': '4-4-2', 'a_type': 'zone', 'a_height': 'mid'}),
      match({'a_form': '3-4-3', 'a_type': 'man', 'a_height': 'high'}),
      match({'b_struct': '3_2', 'b_type': 'short', 'b_area': 'central'}),
      match({'b_struct': '4_1', 'b_type': 'long', 'b_area': 'wide'}),
    ]) {
      final all = coreSolutions(content, state).all;
      expect(all, isNotEmpty);
      expect(all.every((s) => s.level == CoreLevel.suggestion), isTrue);
      expect(all.every((s) => s.levelReason == 'ground_only'), isTrue);
    }
  });

  test('16 – same solution, another function: not lowered after a Ja', () {
    final state = match({'a_type': 'mixed', 'a13': 'yes'});
    final handover = suggested(state, 'us', 'q_a14')!;
    expect(handover.reasons, containsAll(['useful', 'complement']));
    expect(handover.reasons, isNot(contains('overlap')));
  });

  test('17 – true overlap: the second question tells little more', () {
    final plain = match({'a_type': 'zone', 'a_height': 'low'});
    final settled = match({'a_type': 'zone', 'a_height': 'low', 'a07': 'yes'});
    final before = suggested(plain, 'us', 'q_a28')!;
    final after = suggested(settled, 'us', 'q_a28')!;
    expect(after.reasons, contains('overlap'));
    expect(after.score, lessThan(before.score));
    // Oklart settles nothing.
    final unclear = match({
      'a_type': 'zone',
      'a_height': 'low',
      'a07': 'unclear',
    });
    expect(
      suggested(unclear, 'us', 'q_a28')!.reasons,
      isNot(contains('overlap')),
    );
  });

  test('18 – contradicting observations are shown, not summed away', () {
    final state = match({
      ...shortCentral,
      'b09': 'yes',
      'b29': 'yes',
      'b37': 'yes',
    });
    final trap = of(state, 's_b05');
    expect(trap.obstacle, isTrue);
    expect(trap.contradiction, containsAll(['q_b29', 'q_b37']));
    expect(trap.level, isNot(CoreLevel.recommended));
    expect(cards(content, state, 'them'), isNot(contains('s_b05')));
  });

  group('pictures not used to set the weights (§24)', () {
    test('4-3-3 high man press: the goalkeeper as an extra player', () {
      final state = match({
        'a_form': '4-3-3',
        'a_type': 'man',
        'a_height': 'high',
        'a04': 'yes',
      });
      expect(cards(content, state, 'us').first, 's_a02');
      expect(of(state, 's_a02').level, CoreLevel.recommended);
      // Q_A05 alone never makes HITTA FRIA recommended (T2.1 §14).
      final turn = of(match({'a_type': 'man', 'a05': 'yes'}), 's_a03');
      expect(turn.level, isNot(CoreLevel.recommended));
    });

    test('a low 4-5-1 block contradicts using the goalkeeper', () {
      final state = match({
        'a_form': '4-5-1',
        'a_type': 'zone',
        'a_height': 'low',
      });
      // Ibland is no concrete Ja: the picture still contradicts it.
      final keeper = of(
        match({'a_type': 'man', 'a_height': 'low', 'a04': 'sometimes'}),
        's_a02',
      );
      expect(keeper.fit, CoreFit.contradicts);
      expect(cards(content, state, 'us'), isNot(contains('s_a02')));
      expect(cards(content, state, 'us'), contains('s_a12'));
    });

    test('high press with space behind: over the press', () {
      final state = match({'a_type': 'zone', 'a_height': 'high', 'a24': 'yes'});
      expect(of(state, 's_a09').level, CoreLevel.recommended);
      final line = of(state, 's_a10/behind_line');
      expect(line.level, CoreLevel.supported, reason: 'space seen, reach not');
    });

    test('a risk alone never makes a solution relevant', () {
      final state = match({'b27': 'yes'});
      expect(coreSolutions(content, state).all, isEmpty);
    });

    test('Oklart is not Nej, and only Oklart gives nothing', () {
      final base = {'a_form': '3-4-3', 'a_type': 'man', 'a_height': 'high'};
      final plain = of(match(base), 's_a10');
      final unclear = of(match({...base, 'a19': 'unclear'}), 's_a10');
      expect(unclear.score, plain.score);
      expect(
        coreSolutions(
          content,
          match({'a_type': 'unclear', 'b_type': 'unclear'}),
        ).all,
        isEmpty,
      );
    });

    test('Ibland on a prerequisite: situational, never recommended', () {
      final state = match({...shortCentral, 'b09': 'yes', 'b37': 'sometimes'});
      final trap = of(state, 's_b05');
      expect(trap.situational, isTrue);
      expect(trap.level, CoreLevel.supported);
    });

    test('short to long: the trap loses its current support', () {
      final state = match({
        'b_type': 'long',
        'b_area': 'central',
        'b09': 'yes',
      });
      final trap = of(state, 's_b05', recheck: {'q_b09'});
      expect(trap.support, isEmpty);
      expect(trap.stale, ['q_b09']);
      final top = coreSolutions(
        content,
        state,
        track: 'them',
        recheck: {'q_b09'},
      ).top;
      expect(top.take(2).map((s) => s.key).toSet(), {'s_b10', 's_b11'});
    });

    test('experience moves a solution within its level and fit only', () {
      final state = match({...shortCentral, 'b09': 'yes'});
      final plain = cards(content, state, 'them');
      final helped = [
        for (final s in coreSolutions(
          content,
          state,
          track: 'them',
          experience: const {'s_b07': 99, 's_b10': 99},
        ).top)
          s.key,
      ];
      expect(helped, plain, reason: 'not past a solution of a higher level');
      expect(
        coreSolutions(
          content,
          match({'b_area': 'central'}),
          experience: const {'s_b12': 2},
        ).all.map((s) => s.key),
        isNot(contains('s_b12')),
        reason: 'experience never makes a solution relevant',
      );
    });

    test('every solution and suggestion can be explained', () {
      final state = match({
        'a_form': '3-5-2',
        'a_type': 'mixed',
        'a_height': 'mid',
        'a16': 'yes',
        'a26': 'no',
        'b_struct': '2_3',
        'b_type': 'varied',
        'b_area': 'wide',
        'b23': 'yes',
        'b27': 'yes',
      });
      for (final s in coreSolutions(content, state).all) {
        expect(s.because, isNotEmpty, reason: s.key);
        expect(levelReasons, contains(s.levelReason));
      }
      for (final track in ['us', 'them']) {
        for (final x in coreQuestions(content, state, track: track)) {
          expect(x.reasons, isNotEmpty, reason: x.question.id);
          expect(x.affects, isNotEmpty, reason: x.question.id);
        }
      }
    });
  });

  test('English is marked as a draft', () {
    expect(content.draftLanguages, {'en'});
  });

  test('a released version never changes (T2.1 §21)', () {
    // Update only together with a new version number.
    final released = {'teamzone.core@1.2.0': 'cd0c29dc9f61'};
    expect(coreContent().versionKey.split('#').first, released.keys.single);
    expect(coreContent().checksum, released.values.single);
  });

  group('validation of the T2.1 metadata', () {
    List<String> issues(void Function(Map<String, dynamic> json) change) {
      final json = coreJson();
      change(json);
      return [for (final issue in validateContent(json).issues) issue.path];
    }

    Map<String, dynamic> question(Map<String, dynamic> json, String id) =>
        (json['questions'] as List).cast<Map<String, dynamic>>().firstWhere(
          (q) => q['id'] == id,
        );
    Map<String, dynamic> solution(Map<String, dynamic> json, String id) =>
        (json['responses'] as List).cast<Map<String, dynamic>>().firstWhere(
          (r) => r['id'] == id,
        );

    test('the package is clean', () {
      expect(issues((_) {}), isEmpty);
    });

    test('unknown function, severity or intent', () {
      expect(
        issues((json) {
          final links = question(json, 'q_b27')['links'] as List;
          (links.first as Map)['function'] = 'guess';
        }),
        [contains('function')],
      );
      expect(
        issues((json) {
          final links = question(json, 'q_a01')['links'] as List;
          (links.first as Map)['severity'] = 'critical';
        }),
        [contains('severity')],
      );
      expect(
        issues((json) {
          final links = question(json, 'q_b07')['links'] as List;
          (links.first as Map)['intent'] = 'hope';
        }),
        [contains('intent')],
      );
    });

    test('a fit is read from a ground observation with that answer', () {
      expect(
        issues((json) {
          (solution(json, 's_b05')['fits'] as List).add({
            'question': 'q_b09',
            'on': ['yes'],
            'fit': 'weak',
          });
        }),
        [contains('fits')],
      );
      expect(
        issues((json) {
          (solution(json, 's_b05')['fits'] as List).add({
            'question': 'q_b_base_type',
            'on': ['sideways'],
            'fit': 'weak',
          });
        }),
        [contains('fits')],
      );
    });

    test('a required question is linked to the solution', () {
      expect(
        issues((json) {
          solution(json, 's_b05')['recommend_requires'] = ['q_a01'];
        }),
        [contains('recommend_requires')],
      );
    });

    test('topics are short ids', () {
      expect(
        issues((json) => question(json, 'q_a07')['topic'] = 'Mellan ytor'),
        [contains('topic')],
      );
    });
  });
}
