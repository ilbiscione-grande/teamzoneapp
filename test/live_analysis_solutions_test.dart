import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';

/// Live Analysis 2.0, step 2a: the example package's solutions matched
/// against answers.
void main() {
  final content = validateContent(
    jsonDecode(
      File('assets/live_analysis/teamzone_example.json').readAsStringSync(),
    ),
  ).content!;

  List<SolutionSuggestion> suggest(
    Map<String, List<String>> answers, {
    List<EngineDecision> decisions = const [],
    int seen = 2,
    List<EngineFlag> flags = const [],
  }) {
    var order = 0;
    return suggestSolutions(
      content,
      EngineState(
        answers: {
          for (final entry in answers.entries)
            entry.key: EngineAnswer(
              entry.key,
              entry.value.toSet(),
              order: ++order,
              seen: seen,
            ),
        },
        decisions: decisions,
        flags: flags,
      ),
    );
  }

  List<String> ids(List<SolutionSuggestion> found) => [
    for (final suggestion in found) suggestion.response.id,
  ];

  SolutionSuggestion of(List<SolutionSuggestion> found, String id) =>
      found.firstWhere((suggestion) => suggestion.response.id == id);

  // Short build-up via the flank, the full-back looking inside.
  const inside = {
    'q.build_up.type': ['short'],
    'q.bu.route': ['wide'],
    'q.wide.path': ['inside'],
  };

  // Matchläge (2026-12-13): a category, never the percentage on screen.
  test('confirmed: Rekommenderad; a behaviour seen once: Undersök vidare', () {
    final sure = of(suggest(inside), 'resp.close_inside');
    expect(sure.category, SolutionCategory.recommended);
    // A check not answered yet: look into it first.
    expect(
      of(suggest(inside), 'resp.trap_middle').category,
      SolutionCategory.investigate,
    );
    final once = of(suggest(inside, seen: 1), 'resp.close_inside');
    expect(once.category, SolutionCategory.investigate);
    expect(once.checks.any((c) => c.state == CheckState.once), isTrue);
    // The first block's answers are states: one look is enough.
    final shortOnce = suggest({
      'q.build_up.type': ['short'],
    }, seen: 1);
    expect(
      shortOnce.every((s) => s.category != SolutionCategory.recommended),
      isTrue,
    );
  });

  test('the insight behind it gives the reason', () {
    final trap = of(suggest(inside), 'resp.close_inside');
    expect(trap.insights.single.id, 'ins.wide_to_pressable_mid');
    expect(trap.reason, trap.insights.single.short);
    // Without insights of its own: its own why.
    for (final other in suggest(inside)) {
      if (other.response.insights.isEmpty) {
        expect(other.insights, isEmpty);
        expect(other.reason, other.response.why);
      }
    }
  });

  test('a question a solution waits for is asked for', () {
    final found = allSolutionsFor(
      content,
      EngineState(
        answers: {
          'q.build_up.type': const EngineAnswer('q.build_up.type', {
            'short',
          }, order: 1),
        },
      ),
    );
    final wanted = questionsWanted(content, found);
    expect(wanted, isNotEmpty);
    expect(wanted.keys, contains('q.bu.route'));
  });

  test('a mark ranks within its category, never above it', () {
    final plain = allSolutionsFor(
      content,
      EngineState(answers: _answers(inside)),
    );
    final marked = allSolutionsFor(
      content,
      EngineState(
        answers: _answers(inside),
        flags: const [EngineFlag('problem', 'on_win')],
      ),
    );
    List<SolutionCategory> cats(List<SolutionSuggestion> l) => [
      for (final s in l) s.category,
    ];
    final sorted = [...cats(marked)]
      ..sort((a, b) => a.index.compareTo(b.index));
    expect(cats(marked), sorted);
    expect(plain.length, marked.length);
  });

  test('nothing answered: nothing suggested', () {
    expect(suggest({}), isEmpty);
  });

  test('every requirement holds: first choice; a check open: to check', () {
    final found = suggest(inside);
    // Best hit first; then those partly matched (half their requirements,
    // LÅS KANTEN among them), up to the package's maximum.
    expect(ids(found).take(2), ['resp.close_inside', 'resp.trap_middle']);
    expect(found, hasLength(content.maxSolutions));
    expect(
      found.skip(2).every((s) => s.standing == SolutionStanding.partial),
      isTrue,
    );
    expect(of(found, 'resp.close_inside').percent, 100);
    expect(
      of(found, 'resp.close_inside').standing,
      SolutionStanding.firstChoice,
    );
    final trap = of(found, 'resp.trap_middle');
    expect(trap.standing, SolutionStanding.toCheck);
    // Built on: its requirement (hit), then its check (open).
    expect(
      [for (final c in trap.checks) c.question],
      ['q.wide.path', 'q.wide.cm_sensitive'],
    );
    expect(trap.checks.last.state, CheckState.unknown);
    expect(trap.percent, 67);
  });

  test('a hit percentage: shown from 30 %, best first', () {
    // The route only: a third of STÄNG INSIDAN.
    final short = suggest({
      'q.bu.route': ['wide'],
    });
    expect(of(short, 'resp.close_inside').percent, 33);
    expect(of(short, 'resp.close_inside').standing, SolutionStanding.partial);
    // Two of three requirements.
    final wide = suggest({
      'q.build_up.type': ['short'],
      'q.bu.route': ['wide'],
    });
    expect(of(wide, 'resp.close_inside').percent, 67);
    final percents = [for (final s in wide) s.percent];
    expect(percents, [...percents]..sort((a, b) => b.compareTo(a)));
    // Below the threshold: not shown (STÄNG INSIDAN with nothing of it
    // hit; the formation brings no solution).
    expect(
      ids(
        suggest({
          'q.shape.formation': ['4-3-3'],
        }),
      ),
      isEmpty,
    );
  });

  test('Ibland and Delvis count half', () {
    final found = suggest({
      'q.bu.route': ['wide'],
      'q.wide.path': ['varies'],
    });
    // FÄLLA MITTEN: insida ½ of its requirement, the check open: 2 × ½ / 3.
    expect(of(found, 'resp.trap_middle').percent, 33);
  });

  test('a requirement answered otherwise: not suggested', () {
    final found = suggest({
      ...inside,
      'q.build_up.type': ['long'],
    });
    expect(ids(found), isNot(contains('resp.close_inside')));
  });

  test('blocks: not suggested however well the rest fits', () {
    final found = suggest({
      ...inside,
      'q.wide.can_close': ['no'],
    });
    expect(ids(found), isNot(contains('resp.close_inside')));
  });

  test('supports rank it higher', () {
    final plain = of(suggest(inside), 'resp.close_inside');
    final supported = of(
      suggest({
        ...inside,
        'q.wide.can_close': ['yes'],
        'q.bu.first_line': ['4-2'],
      }),
      'resp.close_inside',
    );
    expect(supported.supportsHeld, 2);
    expect(supported.score, plain.score + 2 * supportBonus);
  });

  test('situational when it holds at times or a check fails', () {
    const wide = {
      'q.bu.route': ['wide'],
    };
    SolutionStanding lock(Map<String, List<String>> more) =>
        of(suggest({...wide, ...more}), 'resp.lock_wide').standing;
    expect(
      lock({
        'q.wide.our_fb': ['sometimes'],
      }),
      SolutionStanding.situational,
    );
    expect(
      lock({
        'q.wide.our_fb': ['yes'],
        'q.wide.can_close': ['yes'],
      }),
      SolutionStanding.firstChoice,
    );
    expect(
      lock({
        'q.wide.our_fb': ['yes'],
        'q.wide.can_close': ['no'],
      }),
      SolutionStanding.situational,
    );
    // Oklart checks nothing.
    expect(
      lock({
        'q.wide.our_fb': ['yes'],
        'q.wide.can_close': ['unclear'],
      }),
      SolutionStanding.toCheck,
    );
  });

  test('the first choice before the rest; at most three', () {
    final found = suggest({
      ...inside,
      'q.wide.our_fb': ['sometimes'],
      'q.wide.cm_sensitive': ['yes'],
      'q.on_loss.type': ['counter_press'],
      'q.cp.free_player': ['far_side'],
    });
    expect(found, hasLength(content.maxSolutions));
    expect(
      found.map((s) => s.standing),
      orderedEquals(
        [...found.map((s) => s.standing)]
          ..sort((a, b) => a.index.compareTo(b.index)),
      ),
    );
    expect(found.first.standing, SolutionStanding.firstChoice);
  });

  test('keep only once an instruction in force works', () {
    expect(
      ids(
        suggest(
          {},
          decisions: const [
            EngineDecision(
              'resp.close_inside',
              'evaluated',
              evaluation: 'not_working',
            ),
          ],
        ),
      ),
      isNot(contains('resp.keep')),
    );
    expect(ids(suggest({})), isNot(contains('resp.keep')));
    expect(
      ids(
        suggest(
          {},
          decisions: const [
            EngineDecision(
              'resp.close_inside',
              'evaluated',
              evaluation: 'working',
            ),
          ],
        ),
      ),
      contains('resp.keep'),
    );
  });

  test('FÖRBI from either free-space question (package 0.3.1)', () {
    // Individual counter-press: q.cp.free_player is never asked, the free
    // space comes from q.loss.free_space.
    final found = ids(
      suggest({
        'q.on_loss.type': ['counter_press'],
        'q.loss.coordination': ['individual'],
        'q.loss.free_space': ['far_side'],
      }),
    );
    expect(found, contains('resp.play_past_counter_press'));
    expect(
      ids(
        suggest({
          'q.on_loss.type': ['counter_press'],
          'q.loss.free_space': ['none'],
        }),
      ),
      isNot(contains('resp.play_past_counter_press')),
    );
  });

  test('a solution in force is not offered again; a closed one is', () {
    List<String> withDecision(String status) => ids(
      suggest(inside, decisions: [EngineDecision('resp.close_inside', status)]),
    );
    expect(withDecision('active'), isNot(contains('resp.close_inside')));
    expect(withDecision('closed'), contains('resp.close_inside'));
  });

  // Package 0.4.0 (2026-12-08, the user's wish): solutions in every phase
  // of play, each brought by the answers that describe it.
  final scenarios = <String, (Map<String, List<String>>, String)>{
    'keeper in the build-up': (
      {
        'q.build_up.type': ['short'],
        'q.bu.keeper': ['yes'],
      },
      'resp.press_keeper',
    ),
    'build-up through their six': (
      {
        'q.build_up.type': ['short'],
        'q.bu.route': ['central'],
      },
      'resp.shadow_pivot',
    ),
    'they lose it under press': (
      {
        'q.build_up.type': ['short'],
        'q.bu.under_press': ['loses_ball'],
      },
      'resp.match_up_press',
    ),
    'they play through our press': (
      {
        'q.build_up.type': ['short'],
        'q.bu.under_press': ['plays_through'],
      },
      'resp.mid_block',
    ),
    'inverted full-backs': (
      {
        'q.build_up.type': ['short'],
        'q.bu.full_backs': ['inverted'],
      },
      'resp.follow_inverted',
    ),
    'they win the first ball': (
      {
        'q.build_up.type': ['long'],
        'q.long.first_ball': ['theirs'],
      },
      'resp.first_ball',
    ),
    'long into depth': (
      {
        'q.build_up.type': ['long'],
        'q.long.target': ['depth'],
      },
      'resp.guard_depth',
    ),
    'varied, long when pressed': (
      {
        'q.build_up.type': ['varied'],
        'q.var.our_press': ['goes_long'],
      },
      'resp.force_long',
    ),
    'high press leaves a man free': (
      {
        'q.press.height': ['high'],
        'q.press.free_player': ['fb'],
      },
      'resp.find_free_man',
    ),
    'high press with many': (
      {
        'q.press.height': ['high'],
        'q.press.first_line': ['3'],
      },
      'resp.over_the_press',
    ),
    'high press directing outside': (
      {
        'q.press.height': ['high'],
        'q.press.direction': ['outside'],
      },
      'resp.play_inside',
    ),
    'our six followed': (
      {
        'q.press.our_six': ['yes'],
        'q.six.follow': ['yes'],
      },
      'resp.drag_six',
    ),
    'mid block shifts slowly': (
      {
        'q.press.height': ['mid'],
        'q.mid.shift': ['slow'],
      },
      'resp.switch_play',
    ),
    'mid block far apart': (
      {
        'q.press.height': ['mid'],
        'q.mid.distances': ['large'],
      },
      'resp.between_lines',
    ),
    'low block, half-spaces open': (
      {
        'q.press.height': ['low'],
        'q.low.gaps': ['half_spaces'],
      },
      'resp.half_spaces',
    ),
    'low block, far side open': (
      {
        'q.press.height': ['low'],
        'q.low.far_side': ['open'],
      },
      'resp.far_post',
    ),
    'space behind their full-back': (
      {
        'q.space.cause': ['fb_steps'],
        'q.space.use': ['winger_run'],
      },
      'resp.behind_full_back',
    ),
    'they counter with one': (
      {
        'q.on_win.type': ['direct'],
        'q.win.numbers': ['1'],
      },
      'resp.press_their_win',
    ),
    'they counter with runs': (
      {
        'q.on_win.type': ['direct'],
        'q.win.runs': ['yes'],
      },
      'resp.rest_defence',
    ),
    'their first pass forward': (
      {
        'q.on_win.type': ['direct'],
        'q.win.first_pass': ['forward'],
      },
      'resp.delay_first_pass',
    ),
    'they counter wide': (
      {
        'q.on_win.type': ['direct'],
        'q.win.first_pass': ['wide'],
      },
      'resp.cover_wide_counter',
    ),
    'they retreat on a loss': (
      {
        'q.on_loss.type': ['retreat'],
      },
      'resp.before_they_settle',
    ),
    'weak rest defence': (
      {
        'q.on_loss.type': ['counter_press'],
        'q.loss.rest_defence': ['weak'],
      },
      'resp.attack_weak_rest',
    ),
    'individual counter-press': (
      {
        'q.on_loss.type': ['counter_press'],
        'q.loss.coordination': ['individual'],
      },
      'resp.beat_individual_press',
    ),
  };
  for (final scenario in scenarios.entries) {
    final (answers, solution) = scenario.value;
    test('${scenario.key}: $solution, every requirement hit', () {
      final found = suggest(answers);
      expect(ids(found), contains(solution));
      expect(of(found, solution).standing, isNot(SolutionStanding.partial));
    });
  }

  test('one ground-picture answer already brings its phase, in red', () {
    final found = suggest({
      'q.on_win.type': ['direct'],
    });
    expect(found, isNotEmpty);
    expect(found.every((s) => s.response.area == 'on_win'), isTrue);
    expect(found.every((s) => s.percent < 100), isTrue);
  });

  test('an answer that contradicts a solution keeps it away', () {
    final found = suggest({
      'q.build_up.type': ['short'],
      'q.bu.under_press': ['plays_through'],
    });
    expect(ids(found), contains('resp.mid_block'));
    expect(ids(found), isNot(contains('resp.match_up_press')));
    expect(ids(found), isNot(contains('resp.press_keeper')));
  });
}

Map<String, EngineAnswer> _answers(Map<String, List<String>> answers) {
  var order = 0;
  return {
    for (final entry in answers.entries)
      entry.key: EngineAnswer(
        entry.key,
        entry.value.toSet(),
        order: ++order,
        seen: 2,
      ),
  };
}
