/// A live-analysis content package (Live Analysis 2.0, §7 in
/// docs/implementation/live-analysis-2.md): blocks, areas, questions with
/// their answers, rules and tactical responses. Everything football is
/// data; the app knows only the answer types. Built from JSON that
/// [validateContent] has accepted.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_core.dart';

/// The schema version this app reads.
const contentSchemaVersion = 1;

/// The package scopes, global first (later scopes add to earlier ones).
const contentScopes = ['global', 'club', 'team', 'match'];

/// The answer types (§9 in the specification).
const questionTypes = {
  'single',
  'multi',
  'yes_no_sometimes',
  'yes_partly_no',
  'number',
  'formation',
  'position',
  'shirt_number',
  'direction',
  'zone',
  'frequency',
  'outcome',
};

/// The types whose answers are standard (a package may still list its own).
const standardAnswerTypes = {'yes_no_sometimes', 'yes_partly_no', 'formation'};

/// Which of a question's answers can be given at once: multi only.
const multiAnswerTypes = {'multi'};

const answerMeanings = {'present', 'absent', 'unclear', 'varies', 'other'};
const ruleTypes = {'activate', 'deprioritize', 'focus'};
const responseKinds = {'change', 'keep'};
const effectSigns = {'positive', 'negative', 'neutral'};

/// The match mode's tracks (2026-12-13): Vi har bollen, De har bollen.
const questionTracks = {'us', 'them'};

/// One look is enough (`state`), or a behaviour seen again (`pattern`).
const questionObserves = {'state', 'pattern'};

/// What a tactical insight points at.
const insightTypes = {'threat', 'opportunity'};

/// Which situation of the game an area belongs to: shown over its questions
/// so the coach knows at a glance what is being asked about.
const areaSituations = {
  'shape',
  'their_ball',
  'our_ball',
  'they_win',
  'they_lose',
  'set_piece',
};

/// A text in both languages.
class ContentLabel {
  const ContentLabel(this.sv, this.en);

  factory ContentLabel.fromJson(Object? json) {
    final map = json as Map;
    return ContentLabel(map['sv'] as String, map['en'] as String);
  }

  final String sv, en;

  String of({required bool swedish}) => swedish ? sv : en;

  Map<String, dynamic> toJson() => {'sv': sv, 'en': en};
}

ContentLabel? _label(Object? json) =>
    json == null ? null : ContentLabel.fromJson(json);

List<String> _ids(Object? json) => [
  for (final id in json as List? ?? const []) id as String,
];

List<T> _list<T>(Object? json, T Function(Map<String, dynamic>) parse) => [
  for (final item in json as List? ?? const [])
    parse(Map<String, dynamic>.from(item as Map)),
];

class ContentPackageInfo {
  const ContentPackageInfo({
    required this.key,
    required this.version,
    required this.scope,
    required this.title,
    this.extendsKeys = const [],
  });
  final String key, version, scope;
  final ContentLabel title;
  final List<String> extendsKeys;
}

/// An analysis level (2026-12-14): Grundstruktur, Beteenden och mönster,
/// Taktiska samband och möjligheter, in the order they stand. The minutes
/// older packages carry are read but never used.
class ContentBlock {
  const ContentBlock(this.id, this.label, [this.fromMinute, this.toMinute]);
  final String id;
  final ContentLabel label;
  final int? fromMinute, toMinute;
}

class ContentArea {
  const ContentArea(
    this.id,
    this.label, {
    this.flaggable = false,
    this.situation,
  });
  final String id;
  final ContentLabel label;
  final bool flaggable;

  /// One of [areaSituations], or none.
  final String? situation;
}

/// A tactical factor answers point to: what makes two situations alike
/// (the experience bank, §8).
class ContentFactor {
  const ContentFactor(this.id, this.label, {this.weight = 1});
  final String id;
  final ContentLabel label;
  final double weight;
}

class ContentAnswer {
  const ContentAnswer(
    this.id,
    this.label, {
    this.meaning = 'present',
    this.exclusive = false,
    this.factors = const [],
  });

  factory ContentAnswer.fromJson(Map<String, dynamic> json) => ContentAnswer(
    json['id'] as String,
    ContentLabel.fromJson(json['label']),
    meaning: json['meaning'] as String? ?? 'present',
    exclusive: json['exclusive'] as bool? ?? false,
    factors: _ids(json['factors']),
  );

  final String id;
  final ContentLabel label;

  /// present, absent (observed and judged not there), unclear (observed
  /// but unclear), varies or other. Not observed is no answer at all.
  final String meaning;
  final bool exclusive;
  final List<String> factors;

  /// Cannot be combined with other answers in a multi.
  bool get isExclusive =>
      exclusive || meaning == 'absent' || meaning == 'unclear';
}

/// The answer every question may have unless it opts out: Oklart.
const unclearAnswer = ContentAnswer(
  'unclear',
  ContentLabel('Oklart', 'Unclear'),
  meaning: 'unclear',
);

const otherAnswer = ContentAnswer(
  'other',
  ContentLabel('Annat', 'Other'),
  meaning: 'other',
);

/// Standard answers per type, used when the package lists none.
const standardAnswers = <String, List<ContentAnswer>>{
  'yes_no_sometimes': [
    ContentAnswer('yes', ContentLabel('Ja', 'Yes')),
    ContentAnswer('sometimes', ContentLabel('Ibland', 'Sometimes')),
    ContentAnswer('no', ContentLabel('Nej', 'No'), meaning: 'absent'),
  ],
  'yes_partly_no': [
    ContentAnswer('yes', ContentLabel('Ja', 'Yes')),
    ContentAnswer('partly', ContentLabel('Delvis', 'Partly')),
    ContentAnswer('no', ContentLabel('Nej', 'No'), meaning: 'absent'),
  ],
  'formation': [
    ContentAnswer('4-3-3', ContentLabel('4-3-3', '4-3-3')),
    ContentAnswer('4-4-2', ContentLabel('4-4-2', '4-4-2')),
    ContentAnswer('4-2-3-1', ContentLabel('4-2-3-1', '4-2-3-1')),
    ContentAnswer('4-1-4-1', ContentLabel('4-1-4-1', '4-1-4-1')),
    ContentAnswer('3-5-2', ContentLabel('3-5-2', '3-5-2')),
    ContentAnswer('3-4-3', ContentLabel('3-4-3', '3-4-3')),
    ContentAnswer('5-3-2', ContentLabel('5-3-2', '5-3-2')),
    ContentAnswer('5-4-1', ContentLabel('5-4-1', '5-4-1')),
    ContentAnswer('other', ContentLabel('Annan', 'Other'), meaning: 'other'),
  ],
};

class ContentQuestion {
  const ContentQuestion({
    required this.id,
    required this.block,
    required this.area,
    required this.type,
    required this.label,
    this.short,
    this.answers = const [],
    this.allowUnclear = true,
    this.allowOther = false,
    this.allowNote = false,
    this.priority = 50,
    this.suggested = false,
    this.track,
    this.observes,
    this.hint,
    this.group,
    this.links = const [],
    this.ifNo,
    this.topic,
  });

  factory ContentQuestion.fromJson(Map<String, dynamic> json) =>
      ContentQuestion(
        id: json['id'] as String,
        block: json['block'] as String,
        area: json['area'] as String,
        type: json['type'] as String,
        label: ContentLabel.fromJson(json['label']),
        short: _label(json['short']),
        answers: _list(json['answers'], ContentAnswer.fromJson),
        allowUnclear: json['allow_unclear'] as bool? ?? true,
        allowOther: json['allow_other'] as bool? ?? false,
        allowNote: json['allow_note'] as bool? ?? false,
        priority: json['priority'] as int? ?? 50,
        suggested: json['suggested'] as bool? ?? false,
        track: json['track'] as String?,
        observes: json['observes'] as String?,
        hint: _label(json['hint']),
        group: json['group'] as String?,
        links: parseLinks(json['links']),
        ifNo: _label(json['if_no']),
        topic: json['topic'] as String?,
      );

  final String id, block, area, type;
  final ContentLabel label;
  final ContentLabel? short;

  /// The package's own answers (empty: the type's standard ones).
  final List<ContentAnswer> answers;
  final bool allowUnclear, allowOther, allowNote;
  final int priority;

  /// Suggested without a rule (the ground picture, block 1).
  final bool suggested;

  /// The match mode's track, `us` (Vi har bollen) or `them` (De har
  /// bollen); null: from the area's situation (see engine_tracks.dart).
  final String? track;

  /// `state` (one look is enough: a formation) or `pattern` (a
  /// behaviour: confirmed when seen again); null: the ground picture and
  /// set pieces are states, the rest patterns (see engine.dart).
  final String? observes;

  /// A short line under the question when it needs one ("Det de brukar
  /// göra när de bygger kort"); none is shown otherwise (2026-12-14: no
  /// generic text on every behaviour).
  final ContentLabel? hint;

  /// The question group in the bank (tactical core: A–E, A–G).
  final String? group;

  /// What its answers do to solutions (tactical core, §15).
  final List<ContentLink> links;

  /// What to look into instead after Nej (§17): a hypothesis, no question.
  final ContentLabel? ifNo;

  /// What it looks into, shared with questions that in the main look into
  /// the same thing (T2.1 §9.3).
  final String? topic;

  bool get isMulti => multiAnswerTypes.contains(type);

  /// Every answer the coach can give, Oklart and Annat included.
  List<ContentAnswer> get allAnswers {
    final own = answers.isEmpty
        ? standardAnswers[type] ?? const <ContentAnswer>[]
        : answers;
    return [
      ...own,
      if (allowOther && !own.any((a) => a.id == otherAnswer.id)) otherAnswer,
      if (allowUnclear && !own.any((a) => a.id == unclearAnswer.id))
        unclearAnswer,
    ];
  }

  ContentAnswer? answer(String id) {
    for (final answer in allAnswers) {
      if (answer.id == id) return answer;
    }
    return null;
  }
}

class ContentFocus {
  const ContentFocus(this.id, this.label, this.questions);
  final String id;
  final ContentLabel label;
  final List<String> questions;
}

class ContentRule {
  const ContentRule({
    required this.id,
    required this.type,
    required this.when,
    this.questions = const [],
    this.focus,
    this.priority = 50,
    this.explain,
  });

  factory ContentRule.fromJson(Map<String, dynamic> json) {
    final focus = json['focus'] as Map?;
    return ContentRule(
      id: json['id'] as String,
      type: json['type'] as String,
      when: Condition.fromJson(Map<String, dynamic>.from(json['when'] as Map)),
      questions: _ids(json['questions']),
      focus: focus == null
          ? null
          : ContentFocus(
              focus['id'] as String,
              ContentLabel.fromJson(focus['label']),
              _ids(focus['questions']),
            ),
      priority: json['priority'] as int? ?? 50,
      explain: _label(json['explain']),
    );
  }

  final String id, type;
  final Condition when;
  final List<String> questions;
  final ContentFocus? focus;
  final int priority;
  final ContentLabel? explain;

  /// The questions the rule moves: its own and its focus area's.
  List<String> get targets => [...questions, ...?focus?.questions];
}

/// An answer a response needs checked before it counts as verified.
class ContentVerify {
  const ContentVerify(this.question, this.answers, {this.label});
  final String question;
  final Set<String> answers;
  final ContentLabel? label;
}

class ContentEffect {
  const ContentEffect(this.id, this.label, this.sign);
  final String id;
  final ContentLabel label;

  /// positive, negative or neutral: both kinds can be seen at once.
  final String sign;
}

class ContentResponse {
  const ContentResponse({
    required this.id,
    required this.version,
    required this.area,
    required this.name,
    required this.command,
    required this.instruction,
    required this.requires,
    this.kind = 'change',
    this.why,
    this.effect,
    this.situationalWhen,
    this.blocks,
    this.supports = const [],
    this.verify = const [],
    this.prerequisites = const [],
    this.risks = const [],
    this.abort,
    this.evaluate = const [],
    this.factors = const [],
    this.priority = 50,
    this.trainingNeeds = const [],
    this.tacticsboard,
    this.hidden = false,
    this.insights = const [],
    this.track,
    this.variants = const [],
    this.evaluation,
    this.fits = const [],
    this.dimensions = const {},
    this.recommendRequires = const [],
    this.check,
  });

  factory ContentResponse.fromJson(Map<String, dynamic> json) {
    Condition? condition(Object? value) => value == null
        ? null
        : Condition.fromJson(Map<String, dynamic>.from(value as Map));
    List<Condition> conditions(Object? value) => [
      for (final item in value as List? ?? const []) condition(item)!,
    ];
    return ContentResponse(
      id: json['id'] as String,
      version: json['version'] as int,
      area: json['area'] as String,
      kind: json['kind'] as String? ?? 'change',
      name: ContentLabel.fromJson(json['name']),
      command: ContentLabel.fromJson(json['command']),
      instruction: ContentLabel.fromJson(json['instruction']),
      why: _label(json['why']),
      effect: _label(json['effect']),
      requires: conditions(json['requires']),
      situationalWhen: condition(json['situational_when']),
      blocks: condition(json['blocks']),
      supports: conditions(json['supports']),
      verify: _list(
        json['verify'],
        (item) => ContentVerify(item['question'] as String, {
          for (final id in item['in'] as List) id as String,
        }, label: _label(item['label'])),
      ),
      prerequisites: [
        for (final item in json['prerequisites'] as List? ?? const [])
          ContentLabel.fromJson(item),
      ],
      risks: [
        for (final item in json['risks'] as List? ?? const [])
          ContentLabel.fromJson(item),
      ],
      abort: _label(json['abort']),
      evaluate: _list(
        json['evaluate'],
        (item) => ContentEffect(
          item['id'] as String,
          ContentLabel.fromJson(item['label']),
          item['sign'] as String,
        ),
      ),
      factors: _ids(json['factors']),
      priority: json['priority'] as int? ?? 50,
      trainingNeeds: _ids(json['training_needs']),
      tacticsboard: json['tacticsboard'] as String?,
      hidden: json['hidden'] == true,
      insights: _ids(json['insights']),
      track: json['track'] as String?,
      variants: parseVariants(json['variants']),
      evaluation: _label(json['evaluation']),
      fits: parseFits(json['fits']),
      dimensions: parseDimensions(json['dimensions']),
      recommendRequires: _ids(json['recommend_requires']),
      check: _label(json['check']),
    );
  }

  final String id;
  final int version;
  final String area, kind;
  final ContentLabel name, command, instruction;
  final ContentLabel? why, effect, abort;

  /// All must hold for the response to be suggested at all.
  final List<Condition> requires;

  /// Holds: suggested as situational, not as the first choice.
  final Condition? situationalWhen;

  /// Holds: not suggested.
  final Condition? blocks;

  /// Each that holds ranks it higher.
  final List<Condition> supports;

  /// Answers still to be checked: until then "needs verifying".
  final List<ContentVerify> verify;
  final List<ContentLabel> prerequisites, risks;
  final List<ContentEffect> evaluate;
  final List<String> factors, trainingNeeds;
  final int priority;
  final String? tacticsboard;

  /// Hidden by a club or team layer (2026-12-09, own solutions): kept in
  /// the package, never suggested.
  final bool hidden;

  /// The tactical insights (`insights` ids) that give its reason when they
  /// hold (2026-12-13, Matchläge §4).
  final List<String> insights;

  /// The track it belongs to (tactical core): `us` or `them`.
  final String? track;

  /// Its variants (tactical core, §11).
  final List<ContentVariant> variants;

  /// The live evaluation question (§25: "Skapar vi fria spelare centralt?").
  final ContentLabel? evaluation;

  /// The match pictures it is for, weak in or contradicted by (T2.1 §5).
  final List<ContentFit> fits;

  /// How much each ground observation matters to it (T2.2): 1 when not
  /// named.
  final Map<String, int> dimensions;

  /// Questions that must be Ja before it is recommended (T2.1 §6.3).
  final List<String> recommendRequires;

  /// What to check while its critical prerequisite is unknown (T2.1 §7).
  final ContentLabel? check;

  ContentVariant? variant(String id) {
    for (final variant in variants) {
      if (variant.id == id) return variant;
    }
    return null;
  }
}

/// A tactical insight: what the observations add up to, as a threat or
/// an opportunity (2026-12-13: observations → insight → threat or
/// opportunity → solution).
class ContentInsight {
  const ContentInsight({
    required this.id,
    required this.area,
    required this.type,
    required this.label,
    required this.when,
    this.short,
  });

  factory ContentInsight.fromJson(Map<String, dynamic> json) => ContentInsight(
    id: json['id'] as String,
    area: json['area'] as String,
    type: json['type'] as String,
    label: ContentLabel.fromJson(json['label']),
    short: _label(json['short']),
    when: Condition.fromJson(Map<String, dynamic>.from(json['when'] as Map)),
  );

  final String id, area;

  /// `threat` or `opportunity`.
  final String type;

  /// The whole insight; [short] is the one line the match mode shows.
  final ContentLabel label;
  final ContentLabel? short;
  final Condition when;
}

/// A concrete situation the coach can point at with Problem or Möjlighet
/// (2026-12-14): "Vi fastnar i uppspelet". Choosing it puts its questions
/// first in their tracks and its solutions first in their category – a
/// priority, not a lock.
class ContentSituation {
  const ContentSituation({
    required this.id,
    required this.type,
    required this.label,
    this.area,
    this.questions = const [],
    this.insights = const [],
    this.responses = const [],
  });

  factory ContentSituation.fromJson(Map<String, dynamic> json) =>
      ContentSituation(
        id: json['id'] as String,
        type: json['type'] as String,
        label: ContentLabel.fromJson(json['label']),
        area: json['area'] as String?,
        questions: _ids(json['questions']),
        insights: _ids(json['insights']),
        responses: _ids(json['responses']),
      );

  final String id;

  /// `problem` or `opportunity`.
  final String type;
  final ContentLabel label;

  /// The area a flag for it is filed under (older readers see the area).
  final String? area;
  final List<String> questions, insights, responses;
}

class ContentPrinciple {
  const ContentPrinciple(this.id, this.label, {this.area});
  final String id;
  final ContentLabel label;
  final String? area;
}

/// Below this score a question is not suggested, unless the package says.
const defaultMinQuestionScore = 40;

/// One validated package.
class AnalysisContent {
  const AnalysisContent({
    required this.info,
    this.blocks = const [],
    this.areas = const [],
    this.factors = const [],
    this.questions = const [],
    this.rules = const [],
    this.responses = const [],
    this.principles = const [],
    this.insights = const [],
    this.situations = const [],
    this.suggestionsPerBlock = const {},
    this.focusAreas = 3,
    this.maxSolutions = 3,
    this.solutionThreshold = 30,
    this.minQuestionScore = defaultMinQuestionScore,
    this.method = 'levels',
    this.adaptations = const {},
    this.draftLanguages = const {},
    this.checksum,
  });

  /// Builds the model from JSON that [validateContent] accepted.
  factory AnalysisContent.fromJson(Map<String, dynamic> json) {
    final package = json['package'] as Map;
    final settings = json['settings'] as Map? ?? const {};
    return AnalysisContent(
      info: ContentPackageInfo(
        key: package['key'] as String,
        version: package['version'] as String,
        scope: package['scope'] as String,
        title: ContentLabel.fromJson(package['title']),
        extendsKeys: _ids(package['extends']),
      ),
      blocks: _list(
        json['blocks'],
        (item) => ContentBlock(
          item['id'] as String,
          ContentLabel.fromJson(item['label']),
          item['from_minute'] as int?,
          item['to_minute'] as int?,
        ),
      ),
      areas: _list(
        json['areas'],
        (item) => ContentArea(
          item['id'] as String,
          ContentLabel.fromJson(item['label']),
          flaggable: item['flaggable'] as bool? ?? false,
          situation: item['situation'] as String?,
        ),
      ),
      factors: _list(
        json['factors'],
        (item) => ContentFactor(
          item['id'] as String,
          ContentLabel.fromJson(item['label']),
          weight: (item['weight'] as num? ?? 1).toDouble(),
        ),
      ),
      questions: _list(json['questions'], ContentQuestion.fromJson),
      rules: _list(json['rules'], ContentRule.fromJson),
      responses: _list(json['responses'], ContentResponse.fromJson),
      principles: _list(
        json['principles'],
        (item) => ContentPrinciple(
          item['id'] as String,
          ContentLabel.fromJson(item['label']),
          area: item['area'] as String?,
        ),
      ),
      insights: _list(json['insights'], ContentInsight.fromJson),
      situations: _list(json['situations'], ContentSituation.fromJson),
      suggestionsPerBlock: {
        for (final entry
            in (settings['suggestions_per_block'] as Map? ?? const {}).entries)
          entry.key as String: entry.value as int,
      },
      focusAreas: settings['focus_areas'] as int? ?? 3,
      maxSolutions: settings['max_solutions'] as int? ?? 3,
      solutionThreshold: settings['solution_threshold'] as int? ?? 30,
      minQuestionScore:
          settings['min_question_score'] as int? ?? defaultMinQuestionScore,
      method: settings['method'] as String? ?? 'levels',
      adaptations: parseAdaptations(json['adaptations']),
      draftLanguages: {..._ids(settings['draft_languages'])},
      checksum: settings['method'] == 'core' ? contentChecksum(json) : null,
    );
  }

  final ContentPackageInfo info;
  final List<ContentBlock> blocks;
  final List<ContentArea> areas;
  final List<ContentFactor> factors;
  final List<ContentQuestion> questions;
  final List<ContentRule> rules;
  final List<ContentResponse> responses;
  final List<ContentPrinciple> principles;
  final List<ContentInsight> insights;

  /// What Problem and Möjlighet offer (2026-12-14).
  final List<ContentSituation> situations;

  /// Kept for older packages; no longer a cap (2026-12-13, Matchläge §7:
  /// no hard quotas). [minQuestionScore] decides instead.
  final Map<String, int> suggestionsPerBlock;
  final int focusAreas, maxSolutions;

  /// From how many per cent a solution is suggested.
  final int solutionThreshold;

  /// Below this score a question is not suggested by itself: what it
  /// would add is not worth the coach's attention now.
  final int minQuestionScore;

  /// `levels` or `core` ([contentMethods]): which engine reads it.
  final String method;

  /// The team's own instructions per solution id (tactical core, §21).
  final Map<String, ContentAdaptation> adaptations;

  /// Languages whose texts are not finished (T2.1 §22): the app shows
  /// them as a draft, never as a finished translation.
  final Set<String> draftLanguages;

  /// The content's own fingerprint (tactical core): two app builds with
  /// different content under the same version never share a lock.
  final String? checksum;

  bool get isCore => method == 'core';

  /// `key@version`, stored with every registration made from it; for the
  /// tactical core `key@version#checksum` (T2.1 §20), so the match's lock
  /// is on the content itself, not only its name.
  String get versionKey => checksum == null
      ? '${info.key}@${info.version}'
      : '${info.key}@${info.version}#$checksum';

  ContentQuestion? question(String id) {
    for (final question in questions) {
      if (question.id == id) return question;
    }
    return null;
  }

  ContentInsight? insight(String id) {
    for (final insight in insights) {
      if (insight.id == id) return insight;
    }
    return null;
  }

  ContentResponse? response(String id) {
    for (final response in responses) {
      if (response.id == id) return response;
    }
    return null;
  }

  ContentSituation? situation(String id) {
    for (final situation in situations) {
      if (situation.id == id) return situation;
    }
    return null;
  }
}

/// The first 12 hex digits of the SHA-256 of [json] as JSON with its keys
/// sorted: the same content gives the same checksum whether it came from
/// the app or from the server (whose JSON keeps no key order).
String contentChecksum(Map<String, dynamic> json) => sha256
    .convert(utf8.encode(jsonEncode(_canonical(json))))
    .toString()
    .substring(0, 12);

Object? _canonical(Object? value) => switch (value) {
  final Map<dynamic, dynamic> map => {
    for (final key in (map.keys.map((k) => k as String).toList()..sort()))
      key: _canonical(map[key]),
  },
  final List<dynamic> list => [for (final item in list) _canonical(item)],
  _ => value,
};
