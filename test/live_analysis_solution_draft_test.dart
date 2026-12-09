import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_layer.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';

/// Own solutions, step E1 (docs/implementation/live-analysis-solution-
/// editor.md): the draft, the team package and how the analysis uses it.
void main() {
  final base = Map<String, dynamic>.from(
    jsonDecode(
          File('assets/live_analysis/teamzone_example.json').readAsStringSync(),
        )
        as Map,
  );
  Map<String, dynamic> response(String id) => Map<String, dynamic>.from(
    (base['responses'] as List).firstWhere((r) => r['id'] == id) as Map,
  );
  final team = newOwnPackage(
    scope: 'team',
    key: 'team.t1',
    title: 'Lagets lösningar',
  );
  AnalysisContent layered(Map<String, dynamic> own) {
    final result = layerContent(base, [own]);
    expect(result.layers.last.issues, isEmpty);
    return result.content;
  }

  List<String> suggested(AnalysisContent content, Map<String, List<String>> a) {
    var order = 0;
    return [
      for (final s in suggestSolutions(
        content,
        EngineState(
          answers: {
            for (final e in a.entries)
              e.key: EngineAnswer(e.key, e.value.toSet(), order: ++order),
          },
        ),
      ))
        s.response.id,
    ];
  }

  SolutionDraft wideDraft() => SolutionDraft(
    area: 'build_up',
    command: 'Stäng kanten',
    name: 'Stäng kanten högt',
    instruction: 'Yttern pressar utifrån och in.',
    requires: {
      'q.build_up.type': {'short'},
      'q.bu.route': {'wide'},
    },
    blocks: {
      'q.wide.can_close': {'no'},
    },
  );

  test('a new solution: id from the command, version 1, default effects', () {
    final id = newSolutionId('team', 'Stäng kanten', random: Random(1));
    expect(id, matches(RegExp(r'^resp\.team\.stang_kanten-[a-z0-9]{4}$')));
    final json = wideDraft().toJson(id: id);
    expect(json['version'], 1);
    expect(json['command'], {'sv': 'STÄNG KANTEN', 'en': 'STÄNG KANTEN'});
    expect(json['requires'], hasLength(2));
    expect(json['blocks'], {
      'answer': {
        'question': 'q.wide.can_close',
        'in': ['no'],
      },
    });
    expect(json['evaluate'], defaultSolutionEffects);
  });

  test('it is suggested like TeamZone\'s, and versions go up', () {
    final id = newSolutionId('team', 'Stäng kanten', random: Random(2));
    final own = putSolution(team, wideDraft().toJson(id: id), raise: false);
    expect(own['package']['version'], '1.0.0');
    final content = layered(own);
    expect(
      suggested(content, {
        'q.build_up.type': ['short'],
        'q.bu.route': ['wide'],
      }),
      contains(id),
    );
    // Not when what it does not fit holds.
    expect(
      suggested(content, {
        'q.build_up.type': ['short'],
        'q.bu.route': ['wide'],
        'q.wide.can_close': ['no'],
      }),
      isNot(contains(id)),
    );
    final again = putSolution(own, wideDraft().toJson(id: id));
    expect(again['package']['version'], '1.0.1');
    expect(again['responses'], hasLength(1));
    // The one shown is never changed.
    expect(own['package']['version'], '1.0.0');
  });

  test('a rewrite keeps the id and what the form does not show', () {
    final original = response('resp.close_inside');
    final draft = SolutionDraft.fromJson(original);
    expect(draft.command, 'STÄNG INSIDAN');
    expect(draft.requires.keys, [
      'q.build_up.type',
      'q.bu.route',
      'q.wide.path',
    ]);
    expect(draft.blocks, {
      'q.wide.can_close': {'no'},
    });
    draft
      ..command = 'Stäng in'
      ..instruction = 'Lagets egna ord.';
    final json = draft.toJson(id: draft.id!);
    expect(json['id'], 'resp.close_inside');
    expect(json['version'], (original['version'] as int) + 1);
    expect(json['supports'], original['supports']);
    expect(json['evaluate'], original['evaluate']);
    expect(json['blocks'], original['blocks']);

    final content = layered(putSolution(team, json, raise: false));
    final used = content.responses.singleWhere(
      (r) => r.id == 'resp.close_inside',
    );
    expect(used.command.sv, 'STÄNG IN');
    expect(used.instruction.sv, 'Lagets egna ord.');
  });

  test('conditions the form cannot show are kept', () {
    final original = response('resp.play_past_counter_press');
    final draft = SolutionDraft.fromJson(original);
    expect(draft.kept, isNotEmpty);
    final json = draft.toJson(id: draft.id!);
    expect(
      (json['requires'] as List).where((c) => (c as Map).containsKey('any')),
      hasLength(1),
    );
  });

  test('hide, show again, take back', () {
    final below = response('resp.close_inside');
    final hidden = hideSolution(team, below, raise: false);
    final answers = {
      'q.build_up.type': ['short'],
      'q.bu.route': ['wide'],
      'q.wide.path': ['inside'],
    };
    expect(suggested(layered(hidden), answers), isNot(contains(below['id'])));
    final list = layeredSolutions([(scope: 'global', json: base)], hidden);
    expect(
      list.singleWhere((s) => s.id == 'resp.close_inside').origin,
      SolutionOrigin.hidden,
    );

    // A plain hide shown again is gone from the team's package.
    final shown = showSolution(hidden, 'resp.close_inside', below: below);
    expect(shown['responses'], isEmpty);
    expect(suggested(layered(shown), answers), contains(below['id']));

    // A rewrite hidden and shown again keeps its rewrite.
    final draft = SolutionDraft.fromJson(below)..command = 'Stäng in';
    final rewritten = putSolution(team, draft.toJson(id: draft.id!));
    final back = showSolution(
      hideSolution(rewritten, below),
      'resp.close_inside',
      below: below,
    );
    expect(back['responses'].single['command']['sv'], 'STÄNG IN');
    expect(
      layeredSolutions([
        (scope: 'global', json: base),
      ], back).singleWhere((s) => s.id == 'resp.close_inside').origin,
      SolutionOrigin.rewritten,
    );
    // Taken back: TeamZone's again.
    expect(removeSolution(back, 'resp.close_inside')['responses'], isEmpty);
  });

  test('the list tells TeamZone\'s, the club\'s and the team\'s apart', () {
    final club = putSolution(
      newOwnPackage(scope: 'club', key: 'club.c1', title: 'Klubben'),
      wideDraft().toJson(id: 'resp.club.kant-aaaa'),
      raise: false,
    );
    final own = putSolution(
      team,
      wideDraft().toJson(id: 'resp.team.kant-bbbb'),
      raise: false,
    );
    final list = layeredSolutions([
      (scope: 'global', json: base),
      (scope: 'club', json: club),
    ], own);
    SolutionOrigin origin(String id) =>
        list.singleWhere((s) => s.id == id).origin;
    expect(origin('resp.close_inside'), SolutionOrigin.teamzone);
    expect(origin('resp.club.kant-aaaa'), SolutionOrigin.club);
    expect(origin('resp.team.kant-bbbb'), SolutionOrigin.own);
  });

  group('checks before saving', () {
    late final content = layered(team);
    List<String> codes(SolutionDraft draft) => [
      for (final issue in checkDraft(draft, content)) issue.code,
    ];

    test('a full draft passes', () {
      expect(codes(wideDraft()), isEmpty);
    });

    test('missing fields and nothing to build on', () {
      expect(codes(SolutionDraft()), [
        'area',
        'command',
        'name',
        'instruction',
        'requires',
      ]);
    });

    test('texts longer than the package takes', () {
      expect(codes(wideDraft()..instruction = 'x' * 301), ['too_long']);
      expect(codes(wideDraft()..command = 'x' * 25), ['too_long']);
    });

    test('an answer both required and not fitting can never show', () {
      final draft = wideDraft()..blocks['q.bu.route'] = {'wide'};
      expect(codes(draft), contains('never'));
    });

    test('a command in use, and the same answers as another', () {
      final draft = wideDraft()..command = 'stäng insidan';
      expect(codes(draft), contains('command_taken'));
      final same = SolutionDraft.fromJson(response('resp.close_inside'))
        ..command = 'Ny';
      final copy = SolutionDraft(
        area: same.area,
        command: 'Kopia',
        name: 'Kopia',
        instruction: 'Text',
        requires: same.requires,
      );
      final issues = checkDraft(copy, content);
      expect(issues.map((i) => i.code), ['same_as']);
      expect(issues.single.blocking, isFalse);
      // Its own earlier version is not a conflict.
      expect(codes(same), isEmpty);
    });
  });

  // E5: an own instruction after the match, as a draft.
  test('a draft from an own instruction builds on the area answers', () {
    final content = layered(team);
    final draft = draftFromOwn(
      area: 'press',
      command: 'Ensam press',
      instruction: 'Nian pressar ensam.',
      answers: {
        'q.press.height': ['high', 'unclear'],
        'q.wide.path': ['inside'],
        'q.gone': ['x'],
      },
      content: content,
    );
    expect(draft.area, 'press');
    expect(draft.command, 'ENSAM PRESS');
    expect(draft.name, 'Ensam press');
    expect(draft.instruction, 'Nian pressar ensam.');
    // Oklart and other areas' questions are left out.
    expect(draft.requires, {
      'q.press.height': {'high'},
    });
    expect(draft.id, isNull);

    // None in the area: all that were given.
    final wide = draftFromOwn(
      area: 'press',
      command: 'X',
      instruction: '',
      answers: {
        'q.wide.path': ['inside'],
      },
      content: content,
    );
    expect(wide.requires, {
      'q.wide.path': {'inside'},
    });
  });

  test('nextPatchVersion', () {
    expect(nextPatchVersion('1.0.9'), '1.0.10');
    expect(nextPatchVersion('bad'), '1.0.0');
  });
}
