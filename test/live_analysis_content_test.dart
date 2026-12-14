import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// A small valid package to break in the tests.
Map<String, dynamic> _minimal() => {
  'schema_version': 1,
  'package': {
    'key': 'test.pack',
    'version': '1.0.0',
    'scope': 'club',
    'title': {'sv': 'Test', 'en': 'Test'},
  },
  'blocks': [
    {
      'id': 'b1',
      'label': {'sv': 'Block 1', 'en': 'Block 1'},
      'from_minute': 0,
      'to_minute': 5,
    },
  ],
  'areas': [
    {
      'id': 'press',
      'label': {'sv': 'Press', 'en': 'Press'},
      'flaggable': true,
    },
  ],
  'questions': [
    {
      'id': 'q.height',
      'block': 'b1',
      'area': 'press',
      'type': 'single',
      'label': {'sv': 'Presshöjd', 'en': 'Press height'},
      'answers': [
        {
          'id': 'high',
          'label': {'sv': 'Hög', 'en': 'High'},
        },
        {
          'id': 'low',
          'label': {'sv': 'Låg', 'en': 'Low'},
        },
      ],
    },
    {
      'id': 'q.six',
      'block': 'b1',
      'area': 'press',
      'type': 'yes_no_sometimes',
      'label': {'sv': 'Vår 6:a', 'en': 'Our 6'},
    },
  ],
  'rules': [
    {
      'id': 'r.high',
      'type': 'activate',
      'when': {
        'answer': {
          'question': 'q.height',
          'in': ['high'],
        },
      },
      'questions': ['q.six'],
    },
  ],
};

/// The issue codes for [json], by path.
Map<String, String> _issues(Object? json) => {
  for (final issue in validateContent(json).issues) issue.path: issue.code,
};

void main() {
  group('the example package', () {
    final json = _readJson('assets/live_analysis/teamzone_example.json');
    final validation = validateContent(json);

    test('is valid', () {
      expect(validation.issues, isEmpty, reason: validation.issues.join('\n'));
      expect(validation.content, isNotNull);
    });

    test('has the ground picture in block 1 and branches after it', () {
      final content = validation.content!;
      expect(content.versionKey, 'teamzone.example@0.7.0');
      expect(content.blocks.map((b) => b.id), ['b1', 'b2', 'b3']);
      final ground = content.questions.where((q) => q.suggested).toList();
      // The eight ground observations (Matchläge, 2026-12-13); the
      // rest of the ground picture is in Övrigt.
      expect(ground, hasLength(8));
      expect(ground.every((q) => q.block == 'b1'), isTrue);
      // Every other question is reached by a rule (and always via Övrigt),
      // except the ground picture's details, which only Övrigt offers.
      const onlyInOther = {
        'q.shape.with_ball',
        'q.shape.without_ball',
        'q.press.character',
      };
      final targets = {for (final rule in content.rules) ...rule.targets};
      for (final question in content.questions.where(
        (q) => !q.suggested && !onlyInOther.contains(q.id),
      )) {
        expect(targets, contains(question.id), reason: question.id);
      }
      expect(content.rules.where((r) => r.type == 'focus'), hasLength(4));
      // Levels, not time (2026-12-14): no minutes, no quota.
      expect(content.suggestionsPerBlock, isEmpty);
      expect(content.blocks.map((b) => b.fromMinute), everyElement(isNull));
      expect(content.blocks.map((b) => b.label.sv), [
        'Grundstruktur',
        'Beteenden och mönster',
        'Taktiska samband och möjligheter',
      ]);
      expect(content.situations, hasLength(6));
    });

    test('carries the reference solutions of §13', () {
      final content = validation.content!;
      final close = content.response('resp.close_inside')!;
      expect(close.command.sv, 'STÄNG INSIDAN');
      expect(close.requires, hasLength(3));
      expect(close.evaluate.map((e) => e.sign).toSet(), {
        'positive',
        'negative',
        'neutral',
      });
      final lock = content.response('resp.lock_wide')!;
      expect(lock.situationalWhen, isNotNull);
      expect(lock.risks.single.sv, contains('Ytan bakom'));
      final trap = content.response('resp.trap_middle')!;
      expect(trap.verify.single.question, 'q.wide.cm_sensitive');
      expect(content.response('resp.keep')!.kind, 'keep');
    });

    test('answers: standard sets, Oklart, exclusive absent', () {
      final content = validation.content!;
      final six = content.question('q.six.follow')!;
      expect(six.allAnswers.map((a) => a.id), [
        'yes',
        'sometimes',
        'no',
        'unclear',
      ]);
      expect(six.answer('no')!.meaning, 'absent');
      final who = content.question('q.six.who')!;
      expect(who.isMulti, isTrue);
      expect(who.allAnswers.map((a) => a.id), contains('other'));
      expect(who.answer('varies')!.isExclusive, isTrue);
      expect(who.answer('unclear')!.isExclusive, isTrue);
      expect(who.answer('cf')!.isExclusive, isFalse);
      final formation = content.question('q.shape.formation')!;
      expect(formation.allAnswers.first.id, '4-3-3');
      expect(formation.answer('other')!.meaning, 'other');
    });

    test('conditions name their questions and answers', () {
      final rule = validation.content!.rules.firstWhere(
        (r) => r.id == 'r.focus.our_six',
      );
      expect(rule.when, isA<AllCondition>());
      expect(rule.when.questions, {'q.press.height', 'q.press.our_six'});
      expect(rule.when.namedAnswers['q.press.our_six'], {'yes', 'sometimes'});
    });
  });

  test('the JSON schema and the app agree on every enumeration', () {
    final schema = _readJson('docs/content/live-analysis-content.schema.json');
    final defs = schema[r'$defs'] as Map<String, dynamic>;
    Set<String> enumOf(Map<String, dynamic> node) => {
      for (final item in node['enum'] as List) item as String,
    };
    Map<String, dynamic> props(String def) =>
        (defs[def] as Map<String, dynamic>)['properties']
            as Map<String, dynamic>;

    expect(enumOf(props('question')['type']), questionTypes);
    expect(enumOf(props('answer')['meaning']), answerMeanings);
    expect(enumOf(props('rule')['type']), ruleTypes);
    expect(enumOf(props('response')['kind']), responseKinds);
    expect(enumOf(props('effect')['sign']), effectSigns);
    expect(enumOf(props('area')['situation']), areaSituations);
    expect(enumOf(props('package')['scope']), contentScopes.toSet());
    expect(props('condition').keys.toSet(), conditionKeys);
    expect(
      enumOf(
        ((props('condition')['flag'] as Map)['properties'] as Map)['type']
            as Map<String, dynamic>,
      ),
      flagTypes,
    );
    final setPiece =
        (props('condition')['set_piece'] as Map)['properties'] as Map;
    expect(
      enumOf((setPiece['type'] as Map)['items'] as Map<String, dynamic>),
      setPieceTypeIds,
    );
    expect(enumOf(setPiece['side'] as Map<String, dynamic>), setPieceSideIds);
    expect(
      enumOf(
        ((((props('condition')['decision'] as Map)['properties']
                    as Map)['status']
                as Map)['items'])
            as Map<String, dynamic>,
      ),
      decisionStatuses,
    );
    expect((schema['properties'] as Map)['schema_version'], {
      'const': contentSchemaVersion,
    });
  });

  group('a broken package is refused with the place named', () {
    test('the minimal package is valid', () {
      expect(validateContent(_minimal()).issues, isEmpty);
    });

    test('not an object, wrong schema version, too large', () {
      expect(_issues([]), {'': 'type'});
      expect(_issues(_minimal()..['schema_version'] = 2), {
        'schema_version': 'schema_version',
      });
      expect(
        validateContent(_minimal(), length: maxContentLength + 1).ok,
        isFalse,
      );
    });

    test('unknown keys anywhere, executable or not, are errors', () {
      final json = _minimal()..['script'] = 'alert(1)';
      ((json['questions'] as List).first as Map)['onAnswer'] = 'x';
      expect(_issues(json), {
        'script': 'unknown_key',
        'questions[0].onAnswer': 'unknown_key',
      });
      final rule = (json['rules'] as List).first as Map;
      rule['when'] = {'eval': 'q.height == high'};
      expect(
        _issues(json),
        containsPair('rules[0].when.eval', 'unknown_condition'),
      );
    });

    test('duplicate ids and bad ids', () {
      final json = _minimal();
      final questions = json['questions'] as List;
      (questions[1] as Map)['id'] = 'q.height';
      ((questions[0] as Map)['answers'] as List).add({
        'id': 'High Press',
        'label': {'sv': 'x', 'en': 'x'},
      });
      expect(_issues(json), {
        'questions[1].id': 'duplicate',
        'questions[0].answers[2].id': 'id',
        // The rule's target is now the duplicate's first holder's id only.
        'rules[0].questions[0]': 'reference',
      });
    });

    test('references to missing blocks, areas, questions and answers', () {
      final json = _minimal();
      final question = (json['questions'] as List).first as Map;
      question['block'] = 'b9';
      question['area'] = 'nowhere';
      final rule = (json['rules'] as List).first as Map;
      rule['when'] = {
        'all': [
          {
            'answer': {
              'question': 'q.height',
              'in': ['medium'],
            },
          },
          {'answered': 'q.missing'},
          {
            'flag': {'type': 'problem', 'area': 'nowhere'},
          },
          {
            'decision': {'response': 'resp.none'},
          },
        ],
      };
      expect(_issues(json), {
        'questions[0].block': 'reference',
        'questions[0].area': 'reference',
        'rules[0].when.all[0].answer.in[0]': 'reference',
        'rules[0].when.all[1].answered': 'reference',
        'rules[0].when.all[2].flag.area': 'reference',
        'rules[0].when.all[3].decision.response': 'reference',
      });
    });

    test('a set piece condition names known types and sides', () {
      final json = _minimal();
      (json['rules'] as List).first['when'] = {
        'set_piece': {
          'type': ['corner', 'goal_kick'],
          'side': 'neutral',
        },
      };
      expect(_issues(json), {
        'rules[0].when.set_piece.type[1]': 'enum',
        'rules[0].when.set_piece.side': 'enum',
      });
      (json['rules'] as List).first['when'] = {
        'set_piece': {
          'type': ['corner'],
          'side': 'them',
        },
      };
      expect(validateContent(json).issues, isEmpty);
    });

    test('standard answers count as the question\'s own', () {
      final json = _minimal();
      (json['rules'] as List).add({
        'id': 'r.six',
        'type': 'deprioritize',
        'when': {
          'answer': {
            'question': 'q.six',
            'in': ['no', 'unclear'],
          },
        },
        'questions': ['q.height'],
      });
      expect(_issues(json), isEmpty);
      ((json['questions'] as List)[1] as Map)['allow_unclear'] = false;
      expect(_issues(json), {'rules[1].when.answer.in[1]': 'reference'});
    });

    test('labels need both languages; versions are semver', () {
      final json = _minimal();
      (json['package'] as Map)['version'] = '1.0';
      ((json['questions'] as List).first as Map)['label'] = {'sv': 'Höjd'};
      expect(_issues(json), {
        'package.version': 'version',
        'questions[0].label.en': 'required',
      });
    });

    test("an area's situation is one of the five", () {
      final json = _minimal();
      ((json['areas'] as List).first as Map)['situation'] = 'midfield';
      expect(_issues(json), {'areas[0].situation': 'enum'});
    });

    test('a list type lists its answers; a focus rule names its area', () {
      final json = _minimal();
      ((json['questions'] as List).first as Map).remove('answers');
      final rule = (json['rules'] as List).first as Map;
      rule['type'] = 'focus';
      expect(_issues(json), {
        'questions[0].answers': 'answers',
        'rules[0].focus': 'required',
        'rules[0].when.answer.in[0]': 'reference',
      });
    });

    test('conditions nest at most eight deep', () {
      Map<String, dynamic> nest(int depth) =>
          depth == 0 ? {'answered': 'q.height'} : {'not': nest(depth - 1)};
      final json = _minimal();
      final rule = (json['rules'] as List).first as Map;
      rule['when'] = nest(7);
      expect(_issues(json), isEmpty);
      rule['when'] = nest(8);
      expect(_issues(json).values, contains('depth'));
    });

    test('a response is checked like the rest', () {
      final json = _minimal()
        ..['responses'] = [
          {
            'id': 'resp.a',
            'version': 1,
            'area': 'press',
            'name': {'sv': 'A', 'en': 'A'},
            'command': {'sv': 'A', 'en': 'A'},
            'instruction': {'sv': 'A', 'en': 'A'},
            'requires': <Object>[],
            'verify': [
              {
                'question': 'q.six',
                'in': ['maybe'],
              },
            ],
            'evaluate': [
              {
                'id': 'e',
                'label': {'sv': 'E', 'en': 'E'},
                'sign': 'great',
              },
            ],
          },
        ];
      expect(_issues(json), {
        'responses[0].requires': 'required',
        'responses[0].verify[0].in[0]': 'reference',
        'responses[0].evaluate[0].sign': 'enum',
      });
    });
  });

  // 2026-12-14: time blocks are gone. Import stops a rule that asks for
  // one; a stored package is still read, and that rule never holds.
  test('a time-block condition is named at import, never met', () {
    final json = {
      'rules': [
        {
          'id': 'r.old',
          'when': {
            'context': {
              'block': ['b2'],
            },
          },
        },
      ],
    };
    final found = timeBlockConditions(json);
    expect(found.single.code, 'time_block');
    expect(found.single.path, 'rules[0].when.context.block');
    expect(timeBlockConditions({'rules': []}), isEmpty);
  });
}
