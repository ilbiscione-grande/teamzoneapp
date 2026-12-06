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
    expect(ids(found), ['resp.close_inside', 'resp.trap_middle']);
    expect(
      of(found, 'resp.close_inside').standing,
      SolutionStanding.firstChoice,
    );
    final trap = of(found, 'resp.trap_middle');
    expect(trap.standing, SolutionStanding.toCheck);
    expect(trap.checks.single.state, CheckState.unknown);
    expect(trap.checks.single.question, 'q.wide.cm_sensitive');
  });

  test('a requirement missing: not suggested', () {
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
