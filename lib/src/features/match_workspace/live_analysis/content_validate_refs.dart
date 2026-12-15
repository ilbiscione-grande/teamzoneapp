part of 'content_validate.dart';

/// What refers to other parts of a package: conditions, rules and
/// responses (the declarations are checked first, in [_Checker.root]).
extension _References on _Checker {
  // Conditions --------------------------------------------------------------

  void condition(Object? value, String path, [int depth = 1]) {
    if (depth > maxConditionDepth) {
      issue(path, 'depth', 'Conditions nest at most $maxConditionDepth deep');
      return;
    }
    if (value is! Map || value.length != 1) {
      issue(path, 'condition', 'A condition is an object with one key');
      return;
    }
    final key = value.keys.single;
    final inner = value[key];
    final at = _at(path, '$key');
    if (!conditionKeys.contains(key)) {
      issue(at, 'unknown_condition', 'Unknown condition "$key"');
      return;
    }
    switch (key) {
      case 'all' || 'any':
        final items = list(inner, at, max: 12);
        if (items.isEmpty) issue(at, 'condition', 'Expected 1–12 conditions');
        for (var i = 0; i < items.length; i++) {
          condition(items[i], '$at[$i]', depth + 1);
        }
      case 'not':
        condition(inner, at, depth + 1);
      case 'answer':
        final map = object(
          inner,
          at,
          required: const {'question', 'in'},
          allowed: const {'question', 'in'},
        );
        if (map == null) return;
        questionRef(map['question'], '$at.question');
        final answers = ids(map['in'], '$at.in');
        if (answers.isEmpty) issue('$at.in', 'condition', 'Name an answer');
        answerRefs(map['question'], answers, '$at.in');
      case 'answered' || 'unanswered' || 'unclear':
        questionRef(inner, at);
      case 'flag':
        final map = object(
          inner,
          at,
          required: const {'type'},
          allowed: const {'type', 'area'},
        );
        if (map == null) return;
        oneOf(map['type'], '$at.type', flagTypes, optional: false);
        if (map['area'] != null) areaRef(map['area'], '$at.area');
      case 'set_piece':
        final map = object(inner, at, allowed: const {'type', 'side', 'min'});
        if (map == null) return;
        final types = ids(map['type'], '$at.type');
        for (var i = 0; i < types.length; i++) {
          oneOf(types[i], '$at.type[$i]', setPieceTypeIds, optional: false);
        }
        oneOf(map['side'], '$at.side', setPieceSideIds);
        final min = map['min'];
        if (min != null && (min is! int || min < 1 || min > 20)) {
          issue('$at.min', 'range', 'A whole number 1–20');
        }
      case 'context':
        final map = object(
          inner,
          at,
          allowed: const {
            'block',
            'period',
            'from_minute',
            'to_minute',
            'score',
          },
        );
        if (map == null) return;
        final refs = ids(map['block'], '$at.block');
        for (var i = 0; i < refs.length; i++) {
          blockRef(refs[i], '$at.block[$i]');
        }
        final periods = list(map['period'], '$at.period', max: 6);
        for (var i = 0; i < periods.length; i++) {
          integer(
            periods[i],
            '$at.period[$i]',
            min: 1,
            max: 6,
            optional: false,
          );
        }
        integer(map['from_minute'], '$at.from_minute', min: 0, max: 130);
        integer(map['to_minute'], '$at.to_minute', min: 0, max: 130);
        final scores = list(map['score'], '$at.score', max: 3);
        for (var i = 0; i < scores.length; i++) {
          oneOf(scores[i], '$at.score[$i]', scoreStates, optional: false);
        }
      case 'count':
        final map = object(
          inner,
          at,
          required: const {'area', 'min'},
          allowed: const {'area', 'min'},
        );
        if (map == null) return;
        areaRef(map['area'], '$at.area');
        integer(map['min'], '$at.min', min: 1, max: 100, optional: false);
      case 'decision':
        final map = object(
          inner,
          at,
          required: const {'response'},
          allowed: const {'response', 'status'},
        );
        if (map == null) return;
        final ref = id(map['response'], '$at.response');
        if (ref != null && !responses.contains(ref)) {
          issue('$at.response', 'reference', 'No response "$ref"');
        }
        final statuses = list(map['status'], '$at.status', max: 7);
        for (var i = 0; i < statuses.length; i++) {
          oneOf(
            statuses[i],
            '$at.status[$i]',
            decisionStatuses,
            optional: false,
          );
        }
    }
  }

  // Rules and responses -----------------------------------------------------

  void rule(Object? value, String path, Set<String> seen) {
    final map = object(
      value,
      path,
      required: const {'id', 'type', 'when'},
      allowed: const {
        'id',
        'type',
        'when',
        'questions',
        'focus',
        'priority',
        'explain',
      },
    );
    if (map == null) return;
    unique(id(map['id'], '$path.id'), seen, '$path.id');
    final type = oneOf(map['type'], '$path.type', ruleTypes, optional: false);
    condition(map['when'], '$path.when');
    integer(map['priority'], '$path.priority', min: 0, max: 100);
    label(map['explain'], '$path.explain', optional: true);
    final targets = ids(map['questions'], '$path.questions');
    for (var i = 0; i < targets.length; i++) {
      questionRef(targets[i], '$path.questions[$i]');
    }
    final focus = map['focus'];
    if (focus != null) {
      final focusMap = object(
        focus,
        '$path.focus',
        required: const {'id', 'label'},
        allowed: const {'id', 'label', 'questions'},
      );
      if (focusMap != null) {
        id(focusMap['id'], '$path.focus.id');
        label(focusMap['label'], '$path.focus.label');
        final refs = ids(focusMap['questions'], '$path.focus.questions');
        for (var i = 0; i < refs.length; i++) {
          questionRef(refs[i], '$path.focus.questions[$i]');
        }
        targets.addAll(refs);
      }
    }
    if (type == 'focus' && focus == null) {
      issue('$path.focus', 'required', 'A focus rule names its focus area');
    }
    if (type != null && type != 'focus' && targets.isEmpty) {
      issue('$path.questions', 'required', 'Name the questions it moves');
    }
  }

  void response(Object? value, String path) {
    final map = object(
      value,
      path,
      required: const {
        'id',
        'version',
        'area',
        'name',
        'command',
        'instruction',
        'requires',
      },
      allowed: const {
        'id',
        'version',
        'area',
        'kind',
        'name',
        'command',
        'instruction',
        'why',
        'effect',
        'requires',
        'situational_when',
        'blocks',
        'supports',
        'verify',
        'prerequisites',
        'risks',
        'abort',
        'evaluate',
        'factors',
        'priority',
        'training_needs',
        'tacticsboard',
        'hidden',
        'insights',
        'track',
        'variants',
        'evaluation',
        'fits',
        'dimensions',
        'recommend_requires',
        'check',
      },
    );
    if (map == null) return;
    solutionParts(map, path);
    final insightRefs = ids(map['insights'], '$path.insights');
    for (var i = 0; i < insightRefs.length; i++) {
      if (!insights.contains(insightRefs[i])) {
        issue(
          '$path.insights[$i]',
          'reference',
          'No insight "${insightRefs[i]}"',
        );
      }
    }
    if (map['hidden'] != null && map['hidden'] is! bool) {
      issue('$path.hidden', 'type', 'Expected true or false');
    }
    integer(
      map['version'],
      '$path.version',
      min: 1,
      max: 100000,
      optional: false,
    );
    areaRef(map['area'], '$path.area');
    oneOf(map['kind'], '$path.kind', responseKinds);
    for (final key in const ['name', 'command', 'instruction']) {
      label(map[key], '$path.$key');
    }
    for (final key in const ['why', 'effect', 'abort']) {
      label(map[key], '$path.$key', optional: true);
    }
    for (final key in const ['requires', 'supports']) {
      final items = list(map[key], '$path.$key', max: 12);
      for (var i = 0; i < items.length; i++) {
        condition(items[i], '$path.$key[$i]');
      }
    }
    if (map['requires'] is List &&
        (map['requires'] as List).isEmpty &&
        map['kind'] != 'keep' &&
        !core) {
      issue('$path.requires', 'required', 'A change requires something');
    }
    for (final key in const ['situational_when', 'blocks']) {
      if (map[key] != null) condition(map[key], '$path.$key');
    }
    final verify = list(map['verify'], '$path.verify', max: 12);
    for (var i = 0; i < verify.length; i++) {
      final at = '$path.verify[$i]';
      final item = object(
        verify[i],
        at,
        required: const {'question', 'in'},
        allowed: const {'question', 'in', 'label'},
      );
      if (item == null) continue;
      questionRef(item['question'], '$at.question');
      answerRefs(item['question'], ids(item['in'], '$at.in'), '$at.in');
      label(item['label'], '$at.label', optional: true);
    }
    labels(map['prerequisites'], '$path.prerequisites');
    labels(map['risks'], '$path.risks');
    final effects = list(map['evaluate'], '$path.evaluate', max: 12);
    final effectIds = <String>{};
    for (var i = 0; i < effects.length; i++) {
      final at = '$path.evaluate[$i]';
      final item = object(
        effects[i],
        at,
        required: const {'id', 'label', 'sign'},
        allowed: const {'id', 'label', 'sign'},
      );
      if (item == null) continue;
      unique(id(item['id'], '$at.id'), effectIds, '$at.id');
      label(item['label'], '$at.label');
      oneOf(item['sign'], '$at.sign', effectSigns, optional: false);
    }
    final refs = ids(map['factors'], '$path.factors');
    for (var i = 0; i < refs.length; i++) {
      factorRef(refs[i], '$path.factors[$i]');
    }
    ids(map['training_needs'], '$path.training_needs');
    integer(map['priority'], '$path.priority', min: 0, max: 100);
    final board = map['tacticsboard'];
    if (board != null && (board is! String || board.length > 120)) {
      issue(
        '$path.tacticsboard',
        'text',
        'Expected a reference of at most 120',
      );
    }
  }
}
