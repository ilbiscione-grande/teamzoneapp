/// Validation of a live-analysis content package before it is used or
/// imported (Live Analysis 2.0, §7): the shape the JSON schema
/// `docs/content/live-analysis-content.schema.json` describes, and what a
/// schema cannot say – unique ids, every reference resolved, answers that
/// belong to their question, limits. Unknown keys are errors, so nothing
/// executable or unexpected passes.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_core.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

part 'content_validate_refs.dart';
part 'content_validate_core.dart';

/// One problem in a package, at a JSON path (`questions[3].answers[1].id`).
class ContentIssue {
  const ContentIssue(this.path, this.code, this.message);
  final String path, code, message;

  @override
  String toString() => '$path: $message ($code)';
}

class ContentValidation {
  const ContentValidation(this.issues, this.content);
  final List<ContentIssue> issues;

  /// The package, when it has no issues.
  final AnalysisContent? content;

  bool get ok => issues.isEmpty;
}

/// The largest package accepted, in characters of JSON.
const maxContentLength = 2 * 1024 * 1024;

/// How deep conditions may nest.
const maxConditionDepth = 8;

final _id = RegExp(r'^[a-z0-9][a-z0-9_.-]{0,79}$');
final _semver = RegExp(r'^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$');

/// Validates [json] (a decoded package). The content is built only when
/// nothing is wrong.
ContentValidation validateContent(Object? json, {int? length}) {
  final check = _Checker();
  if (length != null && length > maxContentLength) {
    check.issue('', 'too_large', 'The package is larger than 2 MB');
  }
  if (json is! Map) {
    check.issue('', 'type', 'A package is a JSON object');
    return ContentValidation(check.issues, null);
  }
  final root = Map<String, dynamic>.from(json);
  check.root(root);
  if (check.issues.isNotEmpty) return ContentValidation(check.issues, null);
  return ContentValidation(const [], AnalysisContent.fromJson(root));
}

/// Rules that ask for a time block (`context.block`), which no longer
/// exist (2026-12-14). Import stops a package that has one; a package
/// already stored is read, and only such a rule is off (it never holds,
/// see engine.dart) – never treated as met, so an older rule cannot fire
/// at the wrong moment.
List<ContentIssue> timeBlockConditions(Object? json) {
  final found = <ContentIssue>[];
  void walk(Object? value, String path) {
    if (value is Map) {
      for (final entry in value.entries) {
        final at = path.isEmpty ? '${entry.key}' : '$path.${entry.key}';
        if (entry.key == 'context' &&
            entry.value is Map &&
            (entry.value as Map).containsKey('block')) {
          found.add(
            ContentIssue(
              '$at.block',
              'time_block',
              'Time blocks are gone: the analysis follows what is known, '
                  'not the clock. Remove the block condition.',
            ),
          );
        }
        walk(entry.value, at);
      }
    } else if (value is List) {
      for (var i = 0; i < value.length; i++) {
        walk(value[i], '$path[$i]');
      }
    }
  }

  walk(json, '');
  return found;
}

class _Checker {
  final issues = <ContentIssue>[];

  // Ids seen, for references.
  final blocks = <String>{};
  final areas = <String>{};
  final factors = <String>{};
  final responses = <String>{};
  final insights = <String>{};

  /// Solution id → its variant ids (tactical core).
  final responseVariants = <String, Set<String>>{};

  /// The package's method is `core` (tactical core 1.0).
  var core = false;

  /// Question id → its answer ids (standard ones included).
  final questionAnswers = <String, Set<String>>{};

  void issue(String path, String code, String message) =>
      issues.add(ContentIssue(path, code, message));

  // Shape -------------------------------------------------------------------

  /// Checks [value] is an object with [required] keys and no keys outside
  /// [allowed]; returns it, or null.
  Map<String, dynamic>? object(
    Object? value,
    String path, {
    Set<String> required = const {},
    required Set<String> allowed,
  }) {
    if (value is! Map) {
      issue(path, 'type', 'Expected an object');
      return null;
    }
    final map = Map<String, dynamic>.from(value);
    for (final key in required) {
      if (!map.containsKey(key)) {
        issue(_at(path, key), 'required', 'Missing "$key"');
      }
    }
    for (final key in map.keys) {
      if (!allowed.contains(key)) {
        issue(_at(path, key), 'unknown_key', 'Unknown key "$key"');
      }
    }
    return map;
  }

  List<Object?> list(Object? value, String path, {int max = 1000}) {
    if (value == null) return const [];
    if (value is! List) {
      issue(path, 'type', 'Expected a list');
      return const [];
    }
    if (value.length > max) {
      issue(path, 'too_many', 'At most $max items');
    }
    return value;
  }

  String? id(Object? value, String path) {
    if (value is! String || !_id.hasMatch(value)) {
      issue(path, 'id', 'Expected an id: a–z, 0–9, _ . - (at most 80)');
      return null;
    }
    return value;
  }

  List<String> ids(Object? value, String path, {int max = 60}) {
    final result = <String>[];
    final items = list(value, path, max: max);
    for (var i = 0; i < items.length; i++) {
      final item = id(items[i], '$path[$i]');
      if (item == null) continue;
      if (result.contains(item)) {
        issue('$path[$i]', 'duplicate', '"$item" twice');
      }
      result.add(item);
    }
    return result;
  }

  void label(Object? value, String path, {bool optional = false}) {
    if (value == null && optional) return;
    final map = object(
      value,
      path,
      required: const {'sv', 'en'},
      allowed: const {'sv', 'en'},
    );
    if (map == null) return;
    for (final language in const ['sv', 'en']) {
      final text = map[language];
      if (text == null) continue;
      if (text is! String || text.trim().isEmpty || text.length > 300) {
        issue(
          _at(path, language),
          'text',
          'Expected a text of 1–300 characters',
        );
      }
    }
  }

  void labels(Object? value, String path) {
    final items = list(value, path, max: 12);
    for (var i = 0; i < items.length; i++) {
      label(items[i], '$path[$i]');
    }
  }

  int? integer(
    Object? value,
    String path, {
    required int min,
    required int max,
    bool optional = true,
  }) {
    if (value == null && optional) return null;
    if (value is! int || value < min || value > max) {
      issue(path, 'range', 'Expected a whole number $min–$max');
      return null;
    }
    return value;
  }

  bool? boolean(Object? value, String path) {
    if (value == null) return null;
    if (value is! bool) {
      issue(path, 'type', 'Expected true or false');
      return null;
    }
    return value;
  }

  String? oneOf(
    Object? value,
    String path,
    Set<String> allowed, {
    bool optional = true,
  }) {
    if (value == null && optional) return null;
    if (value is! String || !allowed.contains(value)) {
      issue(path, 'enum', 'Expected one of ${allowed.join(', ')}');
      return null;
    }
    return value;
  }

  /// [id] is new among [seen]; reports a duplicate.
  void unique(String? id, Set<String> seen, String path) {
    if (id == null) return;
    if (!seen.add(id)) issue(path, 'duplicate', '"$id" is used twice');
  }

  // Package -----------------------------------------------------------------

  void root(Map<String, dynamic> root) {
    object(
      root,
      '',
      required: const {'schema_version', 'package'},
      allowed: const {
        r'$schema',
        'schema_version',
        'package',
        'settings',
        'blocks',
        'areas',
        'factors',
        'questions',
        'rules',
        'responses',
        'principles',
        'insights',
        'situations',
        'adaptations',
      },
    );
    core =
        (root['settings'] is Map) &&
        (root['settings'] as Map)['method'] == 'core';
    if (root['schema_version'] != contentSchemaVersion) {
      issue(
        'schema_version',
        'schema_version',
        'This app reads schema version $contentSchemaVersion',
      );
    }
    final schemaRef = root[r'$schema'];
    if (schemaRef != null && (schemaRef is! String || schemaRef.length > 300)) {
      issue(r'$schema', 'text', 'Expected the schema address');
    }
    package(root['package']);

    // Declarations first, so references can be checked in any order.
    final blockItems = list(root['blocks'], 'blocks', max: 10);
    for (var i = 0; i < blockItems.length; i++) {
      block(blockItems[i], 'blocks[$i]');
    }
    final areaItems = list(root['areas'], 'areas', max: 60);
    for (var i = 0; i < areaItems.length; i++) {
      final path = 'areas[$i]';
      final map = object(
        areaItems[i],
        path,
        required: const {'id', 'label'},
        allowed: const {'id', 'label', 'flaggable', 'situation'},
      );
      if (map == null) continue;
      unique(id(map['id'], '$path.id'), areas, '$path.id');
      label(map['label'], '$path.label');
      boolean(map['flaggable'], '$path.flaggable');
      oneOf(map['situation'], '$path.situation', areaSituations);
    }
    final factorItems = list(root['factors'], 'factors', max: 300);
    for (var i = 0; i < factorItems.length; i++) {
      final path = 'factors[$i]';
      final map = object(
        factorItems[i],
        path,
        required: const {'id', 'label'},
        allowed: const {'id', 'label', 'weight'},
      );
      if (map == null) continue;
      unique(id(map['id'], '$path.id'), factors, '$path.id');
      label(map['label'], '$path.label');
      final weight = map['weight'];
      if (weight != null && (weight is! num || weight < 0 || weight > 10)) {
        issue('$path.weight', 'range', 'Expected a number 0–10');
      }
    }
    final questionItems = list(root['questions'], 'questions', max: 600);
    final questionMaps = <(String, Map<String, dynamic>)>[];
    for (var i = 0; i < questionItems.length; i++) {
      final path = 'questions[$i]';
      final map = question(questionItems[i], path);
      if (map != null) questionMaps.add((path, map));
    }
    final responseItems = list(root['responses'], 'responses', max: 300);
    for (var i = 0; i < responseItems.length; i++) {
      final value = responseItems[i];
      if (value is Map) {
        unique(
          id(value['id'], 'responses[$i].id'),
          responses,
          'responses[$i].id',
        );
        responseVariants[value['id'] as String? ?? ''] = {
          for (final variant in value['variants'] as List? ?? const [])
            if (variant is Map && variant['id'] is String)
              variant['id'] as String,
        };
      }
    }

    final insightItems = list(root['insights'], 'insights', max: 300);
    for (var i = 0; i < insightItems.length; i++) {
      final value = insightItems[i];
      if (value is Map) {
        unique(id(value['id'], 'insights[$i].id'), insights, 'insights[$i].id');
      }
    }

    // Then what refers to them.
    for (final (path, map) in questionMaps) {
      questionReferences(map, path);
    }
    for (var i = 0; i < insightItems.length; i++) {
      insight(insightItems[i], 'insights[$i]');
    }
    settings(root['settings']);
    final ruleItems = list(root['rules'], 'rules', max: 1000);
    final ruleIds = <String>{};
    for (var i = 0; i < ruleItems.length; i++) {
      rule(ruleItems[i], 'rules[$i]', ruleIds);
    }
    for (var i = 0; i < responseItems.length; i++) {
      response(responseItems[i], 'responses[$i]');
    }
    adaptations(root['adaptations']);
    coreBank(questionMaps);
    coreSolutionRefs(responseItems, questionMaps);
    final situationItems = list(root['situations'], 'situations', max: 60);
    final situationIds = <String>{};
    for (var i = 0; i < situationItems.length; i++) {
      situation(situationItems[i], 'situations[$i]', situationIds);
    }
    final principleItems = list(root['principles'], 'principles', max: 60);
    final principleIds = <String>{};
    for (var i = 0; i < principleItems.length; i++) {
      final path = 'principles[$i]';
      final map = object(
        principleItems[i],
        path,
        required: const {'id', 'label'},
        allowed: const {'id', 'label', 'area'},
      );
      if (map == null) continue;
      unique(id(map['id'], '$path.id'), principleIds, '$path.id');
      label(map['label'], '$path.label');
      if (map['area'] != null) areaRef(map['area'], '$path.area');
    }
  }

  void package(Object? value) {
    final map = object(
      value,
      'package',
      required: const {'key', 'version', 'scope', 'title'},
      allowed: const {
        'key',
        'version',
        'scope',
        'title',
        'description',
        'extends',
      },
    );
    if (map == null) return;
    id(map['key'], 'package.key');
    final version = map['version'];
    if (version is! String || !_semver.hasMatch(version)) {
      issue('package.version', 'version', 'Expected a version like 1.0.0');
    }
    oneOf(
      map['scope'],
      'package.scope',
      contentScopes.toSet(),
      optional: false,
    );
    label(map['title'], 'package.title');
    label(map['description'], 'package.description', optional: true);
    ids(map['extends'], 'package.extends', max: 5);
  }

  void settings(Object? value) {
    if (value == null) return;
    final map = object(
      value,
      'settings',
      allowed: const {
        'suggestions_per_block',
        'focus_areas',
        'max_solutions',
        'solution_threshold',
        'min_question_score',
        'method',
        'draft_languages',
        'engine',
      },
    );
    if (map == null) return;
    oneOf(map['method'], 'settings.method', contentMethods);
    final engine = map['engine'];
    if (engine != null && (engine is! int || engine < 1 || engine > 999)) {
      issue('settings.engine', 'value', 'An engine version is 1–999');
    }
    final drafts = ids(map['draft_languages'], 'settings.draft_languages');
    for (var i = 0; i < drafts.length; i++) {
      if (drafts[i] != 'en') {
        issue(
          'settings.draft_languages[$i]',
          'value',
          'Only en can be a draft',
        );
      }
    }
    final perBlock = map['suggestions_per_block'];
    if (perBlock != null) {
      if (perBlock is! Map) {
        issue('settings.suggestions_per_block', 'type', 'Expected an object');
      } else {
        for (final entry in perBlock.entries) {
          final path = 'settings.suggestions_per_block.${entry.key}';
          blockRef(entry.key, path);
          integer(entry.value, path, min: 1, max: 30, optional: false);
        }
      }
    }
    integer(map['focus_areas'], 'settings.focus_areas', min: 1, max: 6);
    integer(map['max_solutions'], 'settings.max_solutions', min: 1, max: 5);
    integer(
      map['solution_threshold'],
      'settings.solution_threshold',
      min: 1,
      max: 100,
    );
    integer(
      map['min_question_score'],
      'settings.min_question_score',
      min: 0,
      max: 200,
    );
  }

  /// A tactical insight: area, threat or opportunity, words, and when.
  void insight(Object? value, String path) {
    final map = object(
      value,
      path,
      required: const {'id', 'area', 'type', 'label', 'when'},
      allowed: const {'id', 'area', 'type', 'label', 'short', 'when'},
    );
    if (map == null) return;
    areaRef(map['area'], '$path.area');
    oneOf(map['type'], '$path.type', insightTypes, optional: false);
    label(map['label'], '$path.label');
    label(map['short'], '$path.short', optional: true);
    condition(map['when'], '$path.when');
  }

  void block(Object? value, String path) {
    final map = object(
      value,
      path,
      // A level (2026-12-14): the minutes are read, never used.
      required: const {'id', 'label'},
      allowed: const {'id', 'label', 'from_minute', 'to_minute'},
    );
    if (map == null) return;
    unique(id(map['id'], '$path.id'), blocks, '$path.id');
    label(map['label'], '$path.label');
    final from = integer(
      map['from_minute'],
      '$path.from_minute',
      min: 0,
      max: 130,
    );
    final to = integer(map['to_minute'], '$path.to_minute', min: 0, max: 130);
    if (from != null && to != null && to < from) {
      issue('$path.to_minute', 'range', 'Ends before it starts');
    }
  }

  /// The question's own shape and answers; references come later.
  Map<String, dynamic>? question(Object? value, String path) {
    final map = object(
      value,
      path,
      required: const {'id', 'block', 'area', 'type', 'label'},
      allowed: const {
        'id',
        'block',
        'area',
        'type',
        'label',
        'short',
        'answers',
        'allow_unclear',
        'allow_other',
        'allow_note',
        'priority',
        'suggested',
        'track',
        'observes',
        'hint',
        'group',
        'links',
        'if_no',
        'topic',
      },
    );
    if (map == null) return null;
    oneOf(map['track'], '$path.track', questionTracks);
    oneOf(map['observes'], '$path.observes', questionObserves);
    label(map['hint'], '$path.hint', optional: true);
    final questionId = id(map['id'], '$path.id');
    final type = oneOf(
      map['type'],
      '$path.type',
      questionTypes,
      optional: false,
    );
    label(map['label'], '$path.label');
    label(map['short'], '$path.short', optional: true);
    for (final key in const [
      'allow_unclear',
      'allow_other',
      'allow_note',
      'suggested',
    ]) {
      boolean(map[key], '$path.$key');
    }
    integer(map['priority'], '$path.priority', min: 0, max: 100);

    final answerIds = <String>{};
    final items = list(map['answers'], '$path.answers', max: 20);
    for (var i = 0; i < items.length; i++) {
      final answerPath = '$path.answers[$i]';
      final answer = object(
        items[i],
        answerPath,
        required: const {'id', 'label'},
        allowed: const {'id', 'label', 'meaning', 'exclusive', 'factors'},
      );
      if (answer == null) continue;
      unique(id(answer['id'], '$answerPath.id'), answerIds, '$answerPath.id');
      label(answer['label'], '$answerPath.label');
      oneOf(answer['meaning'], '$answerPath.meaning', answerMeanings);
      boolean(answer['exclusive'], '$answerPath.exclusive');
    }
    if (type != null && items.isEmpty && !standardAnswerTypes.contains(type)) {
      issue('$path.answers', 'answers', 'A "$type" question lists its answers');
    } else if (items.length == 1) {
      issue('$path.answers', 'answers', 'A question has at least two answers');
    }
    if (questionId != null) {
      if (questionAnswers.containsKey(questionId)) {
        issue('$path.id', 'duplicate', '"$questionId" is used twice');
      } else {
        final own = items.isEmpty
            ? {for (final a in standardAnswers[type] ?? const []) a.id}
            : answerIds;
        questionAnswers[questionId] = {
          ...own,
          if (map['allow_unclear'] != false) unclearAnswer.id,
          if (map['allow_other'] == true) otherAnswer.id,
        };
      }
    }
    return map;
  }

  void questionReferences(Map<String, dynamic> map, String path) {
    links(map, path);
    blockRef(map['block'], '$path.block');
    areaRef(map['area'], '$path.area');
    final items = map['answers'] as List? ?? const [];
    for (var i = 0; i < items.length; i++) {
      final answer = items[i];
      if (answer is! Map) continue;
      final refs = ids(answer['factors'], '$path.answers[$i].factors');
      for (var j = 0; j < refs.length; j++) {
        factorRef(refs[j], '$path.answers[$i].factors[$j]');
      }
    }
  }

  /// A concrete situation for Problem or Möjlighet (2026-12-14).
  void situation(Object? value, String path, Set<String> seen) {
    final map = object(
      value,
      path,
      required: const {'id', 'type', 'label'},
      allowed: const {
        'id',
        'type',
        'label',
        'area',
        'questions',
        'insights',
        'responses',
      },
    );
    if (map == null) return;
    unique(id(map['id'], '$path.id'), seen, '$path.id');
    oneOf(map['type'], '$path.type', const {
      'problem',
      'opportunity',
    }, optional: false);
    label(map['label'], '$path.label');
    if (map['area'] != null) areaRef(map['area'], '$path.area');
    final questionIds = ids(map['questions'], '$path.questions');
    for (var i = 0; i < questionIds.length; i++) {
      questionRef(questionIds[i], '$path.questions[$i]');
    }
    final insightIds = ids(map['insights'], '$path.insights');
    for (var i = 0; i < insightIds.length; i++) {
      if (!insights.contains(insightIds[i])) {
        issue(
          '$path.insights[$i]',
          'reference',
          'No insight "${insightIds[i]}"',
        );
      }
    }
    final responseIds = ids(map['responses'], '$path.responses');
    for (var i = 0; i < responseIds.length; i++) {
      if (!responses.contains(responseIds[i])) {
        issue(
          '$path.responses[$i]',
          'reference',
          'No response "${responseIds[i]}"',
        );
      }
    }
  }

  void blockRef(Object? value, String path) {
    final ref = id(value, path);
    if (ref != null && !blocks.contains(ref)) {
      issue(path, 'reference', 'No block "$ref"');
    }
  }

  void areaRef(Object? value, String path) {
    final ref = id(value, path);
    if (ref != null && !areas.contains(ref)) {
      issue(path, 'reference', 'No area "$ref"');
    }
  }

  void factorRef(String ref, String path) {
    if (!factors.contains(ref)) issue(path, 'reference', 'No factor "$ref"');
  }

  void questionRef(Object? value, String path) {
    final ref = id(value, path);
    if (ref != null && !questionAnswers.containsKey(ref)) {
      issue(path, 'reference', 'No question "$ref"');
    }
  }

  /// [answers] all belong to [question].
  void answerRefs(Object? question, List<String> answers, String path) {
    final known = questionAnswers[question];
    if (known == null) return;
    for (var i = 0; i < answers.length; i++) {
      if (!known.contains(answers[i])) {
        issue(
          '$path[$i]',
          'reference',
          'Question "$question" has no answer "${answers[i]}"',
        );
      }
    }
  }
}

String _at(String path, String key) => path.isEmpty ? key : '$path.$key';
