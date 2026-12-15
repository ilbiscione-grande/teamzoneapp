part of 'content_validate.dart';

/// The tactical core 1.0's parts of a package (§29): typed links,
/// variants, evaluation questions and the team's adaptations, and – for a
/// package with `method: core` – that the bank is complete.
extension _Core on _Checker {
  /// A question's links: each names a solution (and variant) that exists
  /// and answers the question has.
  void links(Map<String, dynamic> map, String path) {
    final questionId = map['id'] as String?;
    final items = list(map['links'], '$path.links', max: 60);
    for (var i = 0; i < items.length; i++) {
      final at = '$path.links[$i]';
      final link = object(
        items[i],
        at,
        required: const {'solution', 'type', 'on'},
        allowed: const {
          'solution',
          'type',
          'on',
          'rank',
          'variant',
          'weight',
          'note',
          'function',
          'severity',
          'intent',
        },
      );
      if (link == null) continue;
      final solution = id(link['solution'], '$at.solution');
      if (solution != null && !responses.contains(solution)) {
        issue('$at.solution', 'reference', 'No solution "$solution"');
      }
      final type = oneOf(link['type'], '$at.type', linkTypes, optional: false);
      oneOf(link['rank'], '$at.rank', linkRanks);
      final on = ids(link['on'], '$at.on', max: 20);
      if (on.isEmpty) issue('$at.on', 'required', 'A link holds on an answer');
      if (questionId != null) answerRefs(questionId, on, '$at.on');
      final variant = link['variant'];
      if (type == 'variant' && variant == null) {
        issue('$at.variant', 'required', 'A variant link names its variant');
      }
      if (variant != null) {
        final known = responseVariants[solution] ?? const <String>{};
        if (variant is! String || !known.contains(variant)) {
          issue('$at.variant', 'reference', 'No variant "$variant"');
        }
      }
      integer(link['weight'], '$at.weight', min: -20, max: 20);
      label(link['note'], '$at.note', optional: true);
      oneOf(link['function'], '$at.function', linkFunctions);
      oneOf(link['severity'], '$at.severity', riskSeverities);
      oneOf(link['intent'], '$at.intent', linkIntents);
      if (link['severity'] != null && type != 'risk') {
        issue('$at.severity', 'value', 'Only a risk has a severity');
      }
    }
    final topic = map['topic'];
    if (topic != null && (topic is! String || !_topic.hasMatch(topic))) {
      issue('$path.topic', 'text', 'Expected a short lower-case topic');
    }
    label(map['if_no'], '$path.if_no', optional: true);
    final group = map['group'];
    if (group != null && (group is! String || group.length > 40)) {
      issue('$path.group', 'text', 'Expected a group of at most 40');
    }
  }

  /// A solution's variants, evaluation question and track.
  void solutionParts(Map<String, dynamic> map, String path) {
    oneOf(map['track'], '$path.track', questionTracks);
    label(map['evaluation'], '$path.evaluation', optional: true);
    label(map['check'], '$path.check', optional: true);
    ids(map['recommend_requires'], '$path.recommend_requires', max: 6);
    final dimensions = list(map['dimensions'], '$path.dimensions', max: 6);
    final seenDimensions = <String>{};
    for (var i = 0; i < dimensions.length; i++) {
      final at = '$path.dimensions[$i]';
      final dimension = object(
        dimensions[i],
        at,
        required: const {'question', 'weight'},
        allowed: const {'question', 'weight'},
      );
      if (dimension == null) continue;
      final question = id(dimension['question'], '$at.question');
      if (question != null && !seenDimensions.add(question)) {
        issue('$at.question', 'duplicate', 'Named twice');
      }
      final weight = dimension['weight'];
      if (weight is! int || !dimensionWeights.contains(weight)) {
        issue('$at.weight', 'value', 'A dimension weighs 1, 2 or 3');
      }
    }
    final fits = list(map['fits'], '$path.fits', max: 20);
    for (var i = 0; i < fits.length; i++) {
      final at = '$path.fits[$i]';
      final fit = object(
        fits[i],
        at,
        required: const {'question', 'on', 'fit'},
        allowed: const {'question', 'on', 'fit', 'variant'},
      );
      if (fit == null) continue;
      final question = id(fit['question'], '$at.question');
      final on = ids(fit['on'], '$at.on', max: 20);
      if (on.isEmpty) issue('$at.on', 'required', 'A fit holds on an answer');
      if (question != null) {
        if (!questionAnswers.containsKey(question)) {
          issue('$at.question', 'reference', 'No question "$question"');
        }
        answerRefs(question, on, '$at.on');
      }
      oneOf(fit['fit'], '$at.fit', fitKinds, optional: false);
      final variant = fit['variant'];
      final known = responseVariants[map['id']] ?? const <String>{};
      if (variant != null && (variant is! String || !known.contains(variant))) {
        issue('$at.variant', 'reference', 'No variant "$variant"');
      }
    }
    final items = list(map['variants'], '$path.variants', max: 12);
    final seen = <String>{};
    for (var i = 0; i < items.length; i++) {
      final at = '$path.variants[$i]';
      final variant = object(
        items[i],
        at,
        required: const {'id', 'command', 'instruction'},
        allowed: const {
          'id',
          'command',
          'instruction',
          'sometimes',
          'recommend_requires',
        },
      );
      if (variant == null) continue;
      ids(variant['recommend_requires'], '$at.recommend_requires');
      unique(id(variant['id'], '$at.id'), seen, '$at.id');
      label(variant['command'], '$at.command');
      label(variant['instruction'], '$at.instruction');
      label(variant['sometimes'], '$at.sometimes', optional: true);
    }
    if (!core) return;
    if (map['track'] == null) {
      issue('$path.track', 'required', 'A core solution has a track');
    }
    if (map['evaluation'] == null) {
      issue(
        '$path.evaluation',
        'required',
        'A core solution has an evaluation',
      );
    }
    for (final key in const ['prerequisites', 'risks']) {
      if ((map[key] as List? ?? const []).isEmpty) {
        issue('$path.$key', 'required', 'A core solution names its $key');
      }
    }
  }

  /// The team's adaptations: each to a solution (and variants) that exist.
  void adaptations(Object? value) {
    final items = list(value, 'adaptations', max: 300);
    final seen = <String>{};
    for (var i = 0; i < items.length; i++) {
      final at = 'adaptations[$i]';
      final item = object(
        items[i],
        at,
        required: const {'id', 'instruction'},
        allowed: const {'id', 'instruction', 'variants'},
      );
      if (item == null) continue;
      final solution = id(item['id'], '$at.id');
      unique(solution, seen, '$at.id');
      if (solution != null && !responses.contains(solution)) {
        issue('$at.id', 'reference', 'No solution "$solution"');
      }
      label(item['instruction'], '$at.instruction');
      final variants = item['variants'];
      if (variants == null) continue;
      if (variants is! Map) {
        issue('$at.variants', 'type', 'Expected an object');
        continue;
      }
      for (final entry in variants.entries) {
        if (!(responseVariants[solution] ?? const {}).contains(entry.key)) {
          issue('$at.variants.${entry.key}', 'reference', 'No such variant');
        }
        label(entry.value, '$at.variants.${entry.key}');
      }
    }
  }

  /// In a core package every deepening question (beyond the ground
  /// structure) has at least one tactical link (§29).
  void coreBank(List<(String, Map<String, dynamic>)> questions) {
    if (!core) return;
    for (final (path, map) in questions) {
      final suggested = map['suggested'] == true;
      final linked = (map['links'] as List? ?? const []).isNotEmpty;
      if (!suggested && !linked && map['track'] != null) {
        issue('$path.links', 'required', 'A deepening question has a link');
      }
    }
  }

  /// T2.1: a fit is read from a ground observation, and a question a
  /// solution requires before it is recommended has a link to it.
  void coreSolutionRefs(
    List<Object?> responses,
    List<(String, Map<String, dynamic>)> questions,
  ) {
    final ground = {
      for (final (_, map) in questions)
        if (map['suggested'] == true) map['id'],
    };
    final linked = <String, Set<String>>{};
    for (final (_, map) in questions) {
      for (final link in map['links'] as List? ?? const []) {
        if (link is Map && link['solution'] is String) {
          (linked[link['solution'] as String] ??= {}).add(map['id'] as String);
        }
      }
    }
    for (var i = 0; i < responses.length; i++) {
      final map = responses[i];
      if (map is! Map) continue;
      final path = 'responses[$i]';
      final dimensions = map['dimensions'] as List? ?? const [];
      for (var j = 0; j < dimensions.length; j++) {
        final question = (dimensions[j] as Map?)?['question'];
        if (question is String && !ground.contains(question)) {
          issue(
            '$path.dimensions[$j].question',
            'reference',
            'A dimension is a ground observation',
          );
        }
      }
      final fits = map['fits'] as List? ?? const [];
      for (var j = 0; j < fits.length; j++) {
        final question = (fits[j] as Map?)?['question'];
        if (question is String && !ground.contains(question)) {
          issue(
            '$path.fits[$j].question',
            'reference',
            'A fit is read from a ground observation',
          );
        }
      }
      void requires(Object? value, String at) {
        final list = value as List? ?? const [];
        for (var j = 0; j < list.length; j++) {
          final question = list[j];
          if (!(linked[map['id']] ?? const {}).contains(question)) {
            issue(
              '$at[$j]',
              'reference',
              'Question "$question" has no link to this solution',
            );
          }
        }
      }

      requires(map['recommend_requires'], '$path.recommend_requires');
      final variants = map['variants'] as List? ?? const [];
      for (var j = 0; j < variants.length; j++) {
        if (variants[j] is Map) {
          requires(
            (variants[j] as Map)['recommend_requires'],
            '$path.variants[$j].recommend_requires',
          );
        }
      }
    }
  }
}

final _topic = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
