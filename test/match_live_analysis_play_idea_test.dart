import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_play_idea.dart';

void main() {
  const profile = {
    'favorites': ['opp_press.man_oriented'],
    'pattern_thresholds': {'repeat': 3},
    'base_formation': '1-4-3-3',
    'formations': {
      'our_attack': {'formation': '3-2-5', 'note': 'Sexan faller ned'},
      'our_defence': {'formation': ''},
      'unknown_phase': {'formation': '4-4-2'},
    },
    'principles': [
      {'id': 'p1', 'text': 'Kontrollera tempot.'},
      {'id': 'p2', 'text': 'Gammal', 'team_principle_id': 'tp2'},
    ],
    'guiding_principle': 'Spela så långt framåt som möjligt, men kontrollerat.',
    'commands': [
      {'id': 'c1', 'text': 'Sex hög'},
      {'id': 'c2', 'text': 'Fälla kant', 'meaning': 'Styr mot kanten'},
    ],
    'prepared': [
      {
        'id': 'm1',
        'type': 'press_trap',
        'name': 'Kantfällan',
        'command': 'Fälla kant',
        'description': 'Styr deras mittback ut mot kanten och kliv',
        'phase': 'opp_press',
      },
      {'id': 'm2', 'type': 'odd', 'name': 'Djupledsväxling'},
    ],
  };

  test('the play idea is read from the team profile', () {
    final idea = PlayIdea.fromProfile(profile);
    expect(idea.baseFormation, '1-4-3-3');
    expect(idea.formations.keys, ['our_attack']);
    expect(idea.formations['our_attack']!.note, 'Sexan faller ned');
    expect(idea.principles.map((p) => p.text), [
      'Kontrollera tempot.',
      'Gammal',
    ]);
    expect(idea.commands.last.meaning, 'Styr mot kanten');
    expect(idea.preparedOf(PreparedType.pressTrap).single.name, 'Kantfällan');
    // An unknown type is an option, not lost.
    expect(idea.prepared.last.type, PreparedType.alternative);
    expect(idea.preparedFor('opp_attack').map((m) => m.id), ['m2']);
    expect(
      idea.prepared.first.instruction,
      'Fälla kant: Styr deras mittback ut mot kanten och kliv',
    );
    expect(idea.prepared.last.instruction, 'Djupledsväxling');
    expect(PlayIdea.fromProfile(const {}).isEmpty, isTrue);
  });

  test('saving keeps the rest of the profile and drops empty rows', () {
    final idea = PlayIdea.fromProfile(profile).copyWith(
      baseFormation: '1-4-2-3-1',
      commands: const [
        TeamCommand(id: 'c1', text: 'Sex hög'),
        TeamCommand(id: 'c3', text: ''),
      ],
    );
    final next = idea.into(Map<String, dynamic>.from(profile));
    expect(next['favorites'], ['opp_press.man_oriented']);
    expect(next['pattern_thresholds'], {'repeat': 3});
    expect(next['base_formation'], '1-4-2-3-1');
    expect(next['commands'], [
      {'id': 'c1', 'text': 'Sex hög'},
    ]);
    expect((next['formations'] as Map).keys, ['our_attack']);
    expect(PlayIdea.fromProfile(next).prepared, hasLength(2));
  });

  test("Säsongsplanering's principles are linked, not doubled", () {
    final idea = PlayIdea.fromProfile(profile).withSeasonPrinciples(const [
      (id: 'tp2', area: 'build_up', title: 'Spela framåt'),
      (id: 'tp3', area: 'defending', title: 'Kompakt försvar'),
      (id: 'tp4', area: 'counter', title: '  '),
    ]);
    expect(idea.principles.map((p) => (p.id, p.text, p.teamPrincipleId)), [
      ('p1', 'Kontrollera tempot.', null),
      ('p2', 'Spela framåt', 'tp2'),
      ('season-tp3', 'Kompakt försvar', 'tp3'),
    ]);
    expect(idea.principles[1].area, 'build_up');
    // Again: nothing more.
    expect(
      idea.withSeasonPrinciples(const [
        (id: 'tp3', area: 'defending', title: 'Kompakt försvar'),
      ]).principles,
      hasLength(3),
    );
  });
}
