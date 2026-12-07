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
            ),
        },
        decisions: decisions,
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

  test('nothing answered: nothing suggested', () {
    expect(suggest({}), isEmpty);
  });

  test('every requirement holds: first choice; a check open: to check', () {
    final found = suggest(inside);
    // Best hit first; LÅS KANTEN is partly matched (the route only).
    expect(ids(found), [
      'resp.close_inside',
      'resp.trap_middle',
      'resp.lock_wide',
    ]);
    expect(of(found, 'resp.close_inside').percent, 100);
    expect(of(found, 'resp.lock_wide').standing, SolutionStanding.partial);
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
    // Short build-up only: a third of STÄNG INSIDAN.
    final short = suggest({
      'q.build_up.type': ['short'],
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
    // Below the threshold: not shown (FÖRBI needs 2 of 4 points; one
    // requirement of two hit is 50 %, but none hit is 0).
    expect(
      ids(
        suggest({
          'q.press.height': ['high'],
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
}
