// Tactical core 1.0 (docs/implementation/live-analysis-tactical-core.md):
// the package, the six scenarios in §30, match pictures not used to set
// the weights, the robustness cases in §31, and how answers change what
// is asked and offered.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_context.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_questions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

import 'support/core_content.dart';

const s1 = {'a_form': '3-4-3', 'a_type': 'man', 'a_height': 'high'};
const s2 = {'a_form': '4-4-2', 'a_type': 'zone', 'a_height': 'mid'};
const s3 = {'a_form': '5-4-1', 'a_type': 'zone', 'a_height': 'low'};
const s4 = {'b_struct': '3_2', 'b_type': 'short', 'b_area': 'central'};
const s5 = {'b_struct': '4_2', 'b_type': 'short', 'b_area': 'wide'};
const s6 = {'b_struct': '4_1', 'b_type': 'long', 'b_area': 'central'};

void main() {
  final content = coreContent(eksjo: true);

  Set<String> relevant(EngineState state, String track) => {
    for (final s in coreSolutions(content, state, track: track).all)
      s.solution.id,
  };

  /// What every suggestion must be, whatever the picture: in its track,
  /// unanswered, at most four, brought forward by the picture or about a
  /// relevant solution, and at most two about one solution (the starting
  /// point the approval gives, 2026-12-14).
  void sound(EngineState state, String track) {
    final suggested = coreQuestions(content, state, track: track);
    expect(suggested.length, lessThanOrEqualTo(maxCoreQuestions));
    final solutions = relevant(state, track);
    final perSolution = <String, int>{};
    for (final item in suggested) {
      final question = item.question;
      expect(question.track, track);
      expect(state.answers.containsKey(question.id), isFalse);
      final aboutRelevant = question.links.any(
        (l) => l.primary && solutions.contains(l.solution),
      );
      expect(
        item.rules.isNotEmpty || aboutRelevant,
        isTrue,
        reason: '${question.id} has no reason',
      );
      final about = item.solution;
      if (about == null) continue;
      perSolution[about] = (perSolution[about] ?? 0) + 1;
      expect(
        perSolution[about],
        lessThanOrEqualTo(2),
        reason: '${question.id}: a third question about $about',
      );
    }
  }

  group('package', () {
    final json = coreJson();

    test('validates, with the bank the spec asks for', () {
      expect(validateContent(json).issues, isEmpty);
      final plain = coreContent();
      final deep = plain.questions.where((q) => q.block == 'b2').toList();
      // T2.1 §21: Q_A31 and Q_B37 added.
      expect(deep, hasLength(68));
      expect(deep.where((q) => q.track == 'us'), hasLength(31));
      expect(deep.where((q) => q.track == 'them'), hasLength(37));
      for (final track in ['us', 'them']) {
        expect(
          plain.questions.where((q) => q.block == 'b1' && q.track == track),
          hasLength(3),
        );
      }
      final formation = plain.question('q_base_formation')!;
      expect(formation.track, isNull);
      expect(formation.links, isEmpty, reason: 'background only (§5)');
      expect(plain.responses, hasLength(24));
      expect(plain.isCore, isTrue);
    });

    test('every question has a link, every solution what it needs', () {
      final plain = coreContent();
      for (final question in plain.questions.where((q) => q.block == 'b2')) {
        expect(question.links, isNotEmpty, reason: question.id);
        for (final answer in ['yes', 'sometimes', 'no', 'unclear']) {
          expect(question.answer(answer), isNotNull);
        }
      }
      final reached = {
        for (final question in plain.questions)
          for (final link in question.links)
            if (link.type != 'context') link.solution,
      };
      for (final solution in plain.responses) {
        expect(solution.prerequisites, isNotEmpty, reason: solution.id);
        expect(solution.risks, isNotEmpty, reason: solution.id);
        expect(solution.evaluation, isNotNull, reason: solution.id);
        expect(solution.track, isNotNull, reason: solution.id);
        expect(reached, contains(solution.id));
      }
      // Ids: questions and solutions in their own namespaces.
      for (final question in plain.questions) {
        expect(question.id, startsWith('q_'));
      }
      for (final solution in plain.responses) {
        expect(solution.id, startsWith('s_'));
      }
    });

    test('every variant can be reached, the approved ones included', () {
      final plain = coreContent();
      final pointed = {
        for (final question in plain.questions)
          for (final link in question.links)
            if (link.type == 'variant') '${link.solution}/${link.variant}',
      };
      for (final key in [
        's_a10/behind_winger',
        's_a10/inner_channel',
        's_b01/close_inside',
        's_a11/wide',
        's_a11/between_lines',
        's_a11/one_side',
      ]) {
        expect(pointed, contains(key));
      }
      // ÖVERBELASTA centralt is never chosen just for being the default:
      // only Q_A31 points at it (T2.1 §12).
      expect(pointed, contains('s_a11/central'));
      expect([
        for (final question in plain.questions)
          for (final link in question.links)
            if (link.variant == 'central') question.id,
      ], ['q_a31']);
    });

    test('Eksjö adapts all 24 without copying the bank', () {
      final eksjo = eksjoJson();
      expect(eksjo.containsKey('responses'), isFalse);
      expect(eksjo['adaptations'], hasLength(24));
      expect(content.adaptations, hasLength(24));
    });

    test('the validator stops what would break the core', () {
      Map<String, dynamic> broken(void Function(Map<String, dynamic>) edit) {
        final copy = coreJson();
        edit(copy);
        return copy;
      }

      Map<String, dynamic> deepQuestion(Map<String, dynamic> json) =>
          (json['questions'] as List).cast<Map<String, dynamic>>().firstWhere(
            (q) => q['id'] == 'q_a19',
          );
      Map<String, dynamic> response(Map<String, dynamic> json) =>
          (json['responses'] as List).cast<Map<String, dynamic>>().first;

      final cases = {
        'link to a solution that does not exist': broken(
          (j) => (deepQuestion(j)['links'] as List).add({
            'solution': 's_x99',
            'type': 'supports',
            'on': ['yes'],
          }),
        ),
        'a variant that does not exist': broken(
          (j) => ((deepQuestion(j)['links'] as List).first as Map)['variant'] =
              'nowhere',
        ),
        'a link type that does not exist': broken(
          (j) => ((deepQuestion(j)['links'] as List).first as Map)['type'] =
              'proves',
        ),
        'a deepening question without links': broken(
          (j) => deepQuestion(j).remove('links'),
        ),
        'a solution without evaluation': broken(
          (j) => response(j).remove('evaluation'),
        ),
        'a solution without risks': broken((j) => response(j).remove('risks')),
        'an adaptation of nothing': broken(
          (j) => j['adaptations'] = [
            {
              'id': 's_x99',
              'instruction': {'sv': 'x', 'en': 'x'},
            },
          ],
        ),
      };
      for (final entry in cases.entries) {
        expect(validateContent(entry.value).content, isNull, reason: entry.key);
      }
    });
  });

  group('the six scenarios (§30)', () {
    test('1 – high man press in 3-4-3', () {
      final ground = match(s1);
      expect(relevant(ground, 'us'), containsAll(['s_a01', 's_a02', 's_a10']));
      sound(ground, 'us');
      final state = match({
        ...s1,
        'a01': 'yes',
        'a19': 'yes',
        'a02': 'yes',
        'a04': 'sometimes',
      });
      expect(cards(content, state, 'us').toSet(), {
        's_a01',
        's_a10/behind_wb',
        's_a10/behind_cb',
      });
      final keeper = solution(content, state, 's_a02', track: 'us')!;
      expect(keeper.situational, isTrue, reason: 'ANVÄND MV stays, at times');
      sound(state, 'us');
    });

    test('2 – middle zone press in 4-4-2', () {
      final ground = match(s2);
      expect(relevant(ground, 'us'), containsAll(['s_a05', 's_a07', 's_a08']));
      final state = match({
        ...s2,
        'a10': 'yes',
        'a17': 'yes',
        'a25': 'no',
        'a09': 'yes',
      });
      expect(cards(content, state, 'us').toSet(), {'s_a05', 's_a08', 's_a12'});
      final round = solution(content, state, 's_a07', track: 'us')!;
      final before = solution(content, ground, 's_a07', track: 'us')!;
      expect(round.score, lessThan(before.score), reason: 'RUNT goes down');
      sound(state, 'us');
    });

    test('3 – low zone defence in 5-4-1', () {
      final ground = match(s3);
      expect(relevant(ground, 'us'), containsAll(['s_a05', 's_a11', 's_a12']));
      final state = match({
        ...s3,
        'a27': 'yes',
        'a28': 'no',
        'a19': 'sometimes',
        'a29': 'yes',
      });
      // T2.1 §14 (test 8): smalt försvar without other support for an
      // overload on the wing – VÄND and RUNT before ÖVERBELASTA KANTEN,
      // which stays right after the cards.
      expect(cards(content, state, 'us').toSet(), {
        's_a12',
        's_a07',
        's_a10/behind_wb',
      });
      expect(
        coreSolutions(content, state, track: 'us').all[3].key,
        's_a11/wide',
      );
      expect(
        solution(content, state, 's_a10/behind_wb', track: 'us')!.situational,
        isTrue,
        reason: 'bakom wingback när denne kliver fram',
      );
      final through = solution(content, state, 's_a08', track: 'us')!;
      expect(through.level, CoreLevel.suggestion);
      expect(cards(content, state, 'us'), isNot(contains('s_a08')));
      sound(state, 'us');
    });

    test('4 – short central build-up in 3+2', () {
      final ground = match(s4);
      expect(
        relevant(ground, 'them'),
        containsAll(['s_b01', 's_b05', 's_b09']),
      );
      final state = match({
        ...s4,
        'b02': 'no',
        'b09': 'yes',
        'b04': 'yes',
        'b01': 'sometimes',
      });
      expect(cards(content, state, 'them').toSet(), {
        's_b09/lure_cb',
        's_b01',
        's_b05',
      });
      final trap = solution(content, state, 's_b05', track: 'them')!;
      expect(trap.check, isNotNull, reason: 'still on its prerequisite');
      expect(trap.level, isNot(CoreLevel.recommended));
      expect(cards(content, state, 'them'), isNot(contains('s_b08')));
      sound(state, 'them');
    });

    test('5 – short wide build-up in 4+2, with Eksjö', () {
      final ground = match(s5);
      expect(
        relevant(ground, 'them'),
        containsAll(['s_b01', 's_b02', 's_b04']),
      );
      final state = match({
        ...s5,
        'b23': 'yes',
        'b24': 'yes',
        'b08': 'yes',
        'b26': 'sometimes',
      });
      expect(cards(content, state, 'them').toSet(), {
        's_b04',
        's_b01/close_inside',
        's_b07',
      });
      expect(
        solution(content, state, 's_b07', track: 'them')!.situational,
        isTrue,
      );
      final lock = solution(content, state, 's_b04', track: 'them')!;
      expect(lock.teamInstruction!.sv, contains('Bortre YB'));
      expect(lock.teamInstruction!.sv, contains('ytan bakom pressen'));
      sound(state, 'them');
    });

    test('6 – long central build-up in 4+1', () {
      final ground = match(s6);
      expect(
        relevant(ground, 'them'),
        containsAll(['s_b10', 's_b11', 's_b12']),
      );
      final first = asked(content, ground, 'them');
      expect(
        first.where(
          (id) => id.compareTo('q_b14') >= 0 && id.compareTo('q_b18') <= 0,
        ),
        hasLength(greaterThanOrEqualTo(3)),
        reason: 'at long build-up receivers, depth and second balls first',
      );
      final state = match({
        ...s6,
        'b14': 'yes',
        'b16': 'yes',
        'b15': 'no',
        'b18': 'yes',
      });
      final shown = cards(content, state, 'them');
      expect(shown.take(2).toSet(), {'s_b10', 's_b11'});
      // T2.1 §5.2: SÄKRA DJUP is the third long-build-up card, below the
      // two Q_B14/Q_B16 support (Q_B15 Nej lowers it).
      expect(shown.last, 's_b12');
      sound(state, 'them');
    });
  });

  // Pictures and answers not used to set the weights (approval point 12).
  group('other match pictures', () {
    test('4-3-3 man press, high: man-press solutions and the high press', () {
      final state = match({
        'a_form': '4-3-3',
        'a_type': 'man',
        'a_height': 'high',
      });
      final shown = cards(content, state, 'us');
      expect(shown, hasLength(3));
      expect(shown, contains('s_a03'), reason: 'Man, Hög and 4-3-3 agree');
      sound(state, 'us');
      final after = match({
        'a_form': '4-3-3',
        'a_type': 'man',
        'a_height': 'high',
        'a06': 'yes',
        'a05': 'no',
      });
      final third = solution(content, after, 's_a04', track: 'us')!;
      expect(
        third.level,
        CoreLevel.recommended,
        reason: 'TREDJE MAN: Ja, and the question observes its prerequisite',
      );
      sound(after, 'us');
    });

    test('4-2-3-1 zone, middle: through, and overload between the lines', () {
      final state = match({
        'a_form': '4-2-3-1',
        'a_type': 'zone',
        'a_height': 'mid',
        'a07': 'yes',
        'a21': 'yes',
        'a11': 'no',
      });
      final shown = cards(content, state, 'us');
      expect(shown.first, 's_a08');
      expect(
        solution(content, state, 's_a11/between_lines', track: 'us'),
        isNotNull,
      );
      sound(state, 'us');
    });

    test('3-5-2 mixed, low: Nej leaves a variant out, not the solution', () {
      final state = match({
        'a_form': '3-5-2',
        'a_type': 'mixed',
        'a_height': 'low',
        'a19': 'no',
        'a20': 'yes',
      });
      expect(cards(content, state, 'us'), contains('s_a10/between_cbs'));
      expect(solution(content, state, 's_a10/behind_wb', track: 'us'), isNull);
      expect(
        coreHypotheses(content, state, track: 'us').single.$2.sv,
        'Spel via ytterback eller andra frigjorda ytor',
      );
      sound(state, 'us');
    });

    test('2+2 varied, varied area: force long and steer out', () {
      final state = match({
        'b_struct': '2_2',
        'b_type': 'varied',
        'b_area': 'varied',
        'b19': 'yes',
        'b33': 'yes',
      });
      final shown = cards(content, state, 'them');
      expect(shown, containsAll(['s_b02', 's_b06']));
      sound(state, 'them');
    });

    test('4+2 long, wide: depth and first ball', () {
      final state = match({
        'b_struct': '4_2',
        'b_type': 'long',
        'b_area': 'wide',
        'b17': 'yes',
        'b15': 'yes',
      });
      expect(cards(content, state, 'them'), containsAll(['s_b10', 's_b12']));
      sound(state, 'them');
    });

    test('space between full-back and centre-back: a recommendation', () {
      final state = match({...s1, 'a23': 'yes'});
      final channel = solution(
        content,
        state,
        's_a10/inner_channel',
        track: 'us',
      )!;
      expect(channel.level, CoreLevel.recommended);
      // T2.1 §10.1: the space is identified, not that we can reach it.
      expect(channel.prerequisiteConfirmed, isFalse);
      expect(channel.check, isNotNull);
      expect(cards(content, state, 'us').first, 's_a10/inner_channel');
    });
  });

  group('robustness (§31)', () {
    test('one ground observation is enough for suggestions', () {
      for (final (key, value, track) in [
        ('a_type', 'man', 'us'),
        ('a_height', 'high', 'us'),
        ('b_type', 'long', 'them'),
        ('b_area', 'wide', 'them'),
      ]) {
        final state = match({key: value});
        final shown = coreSolutions(content, state, track: track).top;
        expect(shown, isNotEmpty, reason: '$key = $value');
        expect(shown.every((s) => s.level == CoreLevel.suggestion), isTrue);
        expect(asked(content, state, track), isNotEmpty);
        sound(state, track);
      }
    });

    test('all Oklart, or nothing: quiet', () {
      final unclear = match({
        'a_form': 'unclear',
        'a_type': 'unclear',
        'a_height': 'unclear',
        'b_struct': 'unclear',
        'b_type': 'unclear',
        'b_area': 'unclear',
      });
      for (final state in [unclear, match({})]) {
        for (final track in ['us', 'them']) {
          expect(coreSolutions(content, state, track: track).all, isEmpty);
          expect(asked(content, state, track), isEmpty);
        }
      }
    });

    test('Annan creates no formation or structure suggestions', () {
      final state = match({'a_form': 'other', 'b_struct': 'other'});
      expect(coreSolutions(content, state).all, isEmpty);
    });

    test('contradicting observations lower, never mislead', () {
      final man = match({'a_type': 'man'});
      final notFollowing = match({'a_type': 'man', 'a01': 'no'});
      expect(
        solution(content, notFollowing, 's_a01')!.score,
        lessThan(solution(content, man, 's_a01')!.score),
      );
      final noDepth = match({'a_height': 'high', 'a24': 'no'});
      expect(cards(content, noDepth, 'us'), isNot(contains('s_a09')));

      final turning = match({...s4, 'b29': 'yes'});
      final trap = solution(content, turning, 's_b05')!;
      expect(trap.obstacle, isTrue);
      expect(cards(content, turning, 'them'), isNot(contains('s_b05')));
      expect(
        coreSolutions(content, turning, track: 'them').all.last.key,
        anyOf('s_b05', 's_b03'),
        reason: 'an obstacle goes last',
      );

      final switching = match({...s5, 'b27': 'yes', 'b08': 'yes'});
      final lock = solution(content, switching, 's_b04')!;
      // T2.1 §8: a manageable risk is shown with its handling and no
      // longer stops the recommendation.
      expect(lock.risks.single.label.sv, contains('bortre ytterbacken'));
      expect(lock.risks.single.severity, 'manageable');
      expect(lock.level, CoreLevel.recommended);

      final noSecond = match({'b_type': 'long', 'b16': 'no'});
      expect(
        solution(content, noSecond, 's_b11')!.score,
        lessThan(solution(content, match({'b_type': 'long'}), 's_b11')!.score),
      );
      expect(
        coreHypotheses(content, noSecond, track: 'them').single.$2.sv,
        'Möjlighet till snabb omställning efter bollvinst',
      );
    });

    test('Oklart is not Nej, and not unanswered', () {
      final open = match({'a_type': 'man'});
      final unclear = match({'a_type': 'man', 'a01': 'unclear'});
      expect(
        solution(content, unclear, 's_a01')!.score,
        solution(content, open, 's_a01')!.score,
      );
      expect(asked(content, unclear, 'us'), isNot(contains('q_a01')));
    });

    test('a changed picture: what to check again, what may have lost '
        'relevance, nothing deleted', () {
      final before = match({
        'a_form': '4-2-3-1',
        'a_type': 'zone',
        'a_height': 'mid',
        'a21': 'yes',
        'a17': 'yes',
      });
      final after = match({
        'a_form': '4-4-2',
        'a_type': 'zone',
        'a_height': 'mid',
        'a21': 'yes',
        'a17': 'yes',
      });
      final recheck = coreRecheck(
        content,
        after,
        question: 'q_a_base_formation',
        before: {'4-2-3-1'},
      );
      // Q_A21 came only with 4-2-3-1 (and Zon brings it too), Q_A17 comes
      // with 4-4-2 as well: nothing to check again here...
      expect(recheck, isNot(contains('q_a17')));
      // ...but from zone to man everything zone brought must be checked.
      final toMan = match({
        'a_form': '4-4-2',
        'a_type': 'man',
        'a_height': 'mid',
        'a07': 'yes',
        'a11': 'yes',
      });
      expect(
        coreRecheck(
          content,
          toMan,
          question: 'q_a_base_type',
          before: {'zone'},
        ),
        {'q_a07', 'q_a11'},
      );
      expect(after.answers.keys, containsAll(before.answers.keys));
      // An answer to check counts half and never confirms.
      final half = solution(content, toMan, 's_a08')!;
      final checked = coreSolutions(
        content,
        toMan,
        recheck: {'q_a07', 'q_a11'},
      ).all.firstWhere((s) => s.solution.id == 's_a08');
      expect(checked.score, lessThan(half.score));
      // Answers to check stay among the answered ones, marked; they never
      // take a place among the suggestions (approval point 3).
      expect(
        asked(content, toMan, 'us', recheck: {'q_a07', 'q_a11'}),
        isNot(anyOf(contains('q_a07'), contains('q_a11'))),
      );

      final short = match({'b_type': 'short'});
      expect(coreLostRelevance(content, short, 's_b09'), isFalse);
      final nowLong = match({'b_type': 'long'});
      expect(coreLostRelevance(content, nowLong, 's_b07'), isTrue);
    });

    test('experience moves within reason, never past an obstacle', () {
      final state = match({...s4, 'b29': 'yes'});
      final boosted = coreSolutions(
        content,
        state,
        track: 'them',
        experience: {'s_b05': 99},
      );
      expect(boosted.top.map((s) => s.key), isNot(contains('s_b05')));
      final ground = match({'a_type': 'man'});
      expect(
        solution(content, ground, 's_a12', experience: {'s_a12': 99}),
        isNull,
        reason: 'experience never makes a solution relevant',
      );
      final plain = solution(content, ground, 's_a01')!;
      final helped = solution(
        content,
        ground,
        's_a01',
        experience: {'s_a01': 99},
      )!;
      expect(helped.score - plain.score, maxExperienceBonus);
      expect(helped.level, plain.level);
    });
  });

  group('the questions move with the answers', () {
    test('a Ja does not push out a question with another function', () {
      // T2.1 §9.1 (was: "a Ja makes the same question redundant").
      final state = match({'a_type': 'mixed', 'a13': 'yes'});
      final next = coreQuestions(content, state, track: 'us');
      final follows = next.where((q) => q.question.id == 'q_a01').single;
      expect(follows.reasons, contains('complement'));
    });

    test('a Ja opens a more specific possibility', () {
      final before = relevant(match({'a_type': 'zone'}), 'us');
      final after = relevant(match({'a_type': 'zone', 'a12': 'yes'}), 'us');
      expect(before, isNot(contains('s_a07')));
      expect(
        solution(
          content,
          match({'a_type': 'zone', 'a12': 'yes'}),
          's_a11/wide',
        ),
        isNotNull,
      );
      expect(after, contains('s_a11'));
    });

    test('the question the coach is on stays; answered ones leave', () {
      final ground = match(s2);
      final first = asked(content, ground, 'us');
      final pinned = first.last;
      final later = match(
        {
          ...s2,
          first.first: 'yes',
        }.map((k, v) => MapEntry(k.replaceFirst('q_', ''), v)),
      );
      final next = asked(content, later, 'us', pinned: pinned);
      expect(next.first, pinned);
      expect(next, isNot(contains(first.first)));
      expect(next.length, lessThanOrEqualTo(maxCoreQuestions));
    });

    test('the two tracks stay apart', () {
      final state = match({...s1, ...s6});
      expect(
        coreSolutions(
          content,
          state,
          track: 'us',
        ).all.every((s) => s.solution.track == 'us'),
        isTrue,
      );
      expect(
        asked(content, state, 'them').every((id) => id.startsWith('q_b')),
        isTrue,
      );
    });
  });

  test('the activation snapshot fits the detail, whatever was answered', () {
    // Every question answered with its longest answers.
    var order = 0;
    final state = EngineState(
      answers: {
        for (final question in content.questions)
          question.id: EngineAnswer(question.id, {
            for (final answer in question.allAnswers) answer.id,
          }, order: ++order),
      },
    );
    for (final entry in coreSolutions(content, state).all) {
      final context = coreActivationContext(
        content,
        state,
        entry,
        score: {'home': 10, 'away': 10},
      );
      final text = jsonEncode(context);
      expect(
        text.length,
        lessThanOrEqualTo(coreContextLimit),
        reason: entry.key,
      );
      final detail = jsonEncode({
        'response': entry.solution.id,
        'variant': ?entry.variant?.id,
        'area': 'press',
        'instruction': 'x' * 500,
        'adapted': true,
        'content': 'eksjo.a.core@1.0.0',
        'context': context,
      });
      expect(detail.length, lessThanOrEqualTo(4096), reason: entry.key);
      expect(
        utf8.encode(jsonEncode(context['answers'])).length,
        lessThanOrEqualTo(4096),
      );
    }
    final picked = solution(
      content,
      match({...s1, 'a19': 'yes'}),
      's_a10/behind_wb',
    )!;
    final context = coreActivationContext(
      content,
      match({...s1, 'a19': 'yes'}),
      picked,
    );
    expect(context['variant'], 'behind_wb');
    expect(
      (context['answers'] as Map).keys,
      containsAll(['q_a_base_type', 'q_a19']),
    );
    expect(context['because'], contains('q_a19'));
  });

  test('the engine needs nothing from the old method', () {
    final old = AnalysisContent.fromJson(coreJson());
    expect(old.method, 'core');
    expect(const EngineState().answers, isEmpty);
  });
}
