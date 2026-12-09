/// A solution as the coach writes it (own solutions, step E1,
/// docs/implementation/live-analysis-solution-editor.md): the fields of
/// the form, read from a package solution and turned back into one. Pure:
/// no I/O, no widgets.
library;

import 'dart:math';

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

/// The effects a new solution is evaluated by, when it names none.
const defaultSolutionEffects = [
  {
    'id': 'better',
    'label': {'sv': 'Det blev bättre', 'en': 'It got better'},
    'sign': 'positive',
  },
  {
    'id': 'no_change',
    'label': {'sv': 'Ingen tydlig förändring', 'en': 'No clear change'},
    'sign': 'neutral',
  },
  {
    'id': 'worse',
    'label': {'sv': 'Det blev sämre', 'en': 'It got worse'},
    'sign': 'negative',
  },
];

/// The answers a solution can build on: not Oklart or Annat.
List<ContentAnswer> pickableAnswers(ContentQuestion question) => [
  for (final answer in question.allAnswers)
    if (answer.id != unclearAnswer.id && answer.id != otherAnswer.id) answer,
];

/// The longest text the package takes (the validator's 300).
const maxSolutionText = 300;

/// Question id → the answers picked for it, in the order picked.
typedef AnswerPicks = Map<String, Set<String>>;

class SolutionDraft {
  SolutionDraft({
    this.id,
    this.version = 0,
    this.area = '',
    this.command = '',
    this.name = '',
    this.instruction = '',
    this.why = '',
    this.risk = '',
    AnswerPicks? requires,
    AnswerPicks? verify,
    AnswerPicks? blocks,
    this.kept = const [],
    this.base,
  }) : requires = requires ?? {},
       verify = verify ?? {},
       blocks = blocks ?? {};

  /// A package solution, to rewrite. Conditions the form cannot show
  /// (any/all/not, flags, …) are [kept] as they are.
  factory SolutionDraft.fromJson(Map<String, dynamic> json) {
    final requires = <String, Set<String>>{};
    final kept = <Map<String, dynamic>>[];
    for (final item in json['requires'] as List? ?? const []) {
      final condition = Map<String, dynamic>.from(item as Map);
      final parsed = Condition.fromJson(condition);
      if (parsed is AnswerCondition) {
        requires
            .putIfAbsent(parsed.question, () => <String>{})
            .addAll(parsed.answers);
      } else {
        kept.add(condition);
      }
    }
    final verify = <String, Set<String>>{
      for (final item in json['verify'] as List? ?? const [])
        '${item['question']}': {
          for (final id in item['in'] as List? ?? const []) '$id',
        },
    };
    final blocks = <String, Set<String>>{};
    final blocking = json['blocks'];
    if (blocking is Map) {
      final parsed = Condition.fromJson(Map<String, dynamic>.from(blocking));
      // The form shows one answer condition, or any of several.
      final parts = switch (parsed) {
        AnswerCondition() => [parsed],
        AnyCondition(:final items)
            when items.every((item) => item is AnswerCondition) =>
          items.cast<AnswerCondition>(),
        _ => null,
      };
      for (final part in parts ?? const <AnswerCondition>[]) {
        blocks
            .putIfAbsent(part.question, () => <String>{})
            .addAll(part.answers);
      }
    }
    String text(Object? label) => label is Map ? '${label['sv'] ?? ''}' : '';
    final risks = json['risks'] as List? ?? const [];
    return SolutionDraft(
      id: json['id'] as String?,
      version: json['version'] as int? ?? 0,
      area: '${json['area'] ?? ''}',
      command: text(json['command']),
      name: text(json['name']),
      instruction: text(json['instruction']),
      why: text(json['why']),
      risk: risks.isEmpty ? '' : text(risks.first),
      requires: requires,
      verify: verify,
      blocks: blocks,
      kept: kept,
      base: Map<String, dynamic>.from(json),
    );
  }

  /// Null for a new solution.
  final String? id;
  final int version;
  String area, command, name, instruction, why, risk;
  final AnswerPicks requires, verify, blocks;

  /// Required conditions the form does not show, kept as they are.
  final List<Map<String, dynamic>> kept;

  /// The package solution rewritten, if any: fields the form does not
  /// show (effect, abort, factors, …) stay as they were.
  final Map<String, dynamic>? base;

  bool get isNew => id == null;

  /// Whether the blocking condition could not be shown and is kept.
  bool get keepsBlocks =>
      base?['blocks'] != null && blocks.isEmpty && !_blocksTouched;
  var _blocksTouched = false;

  /// Call when the coach changes [blocks] (a kept condition is replaced).
  void touchBlocks() => _blocksTouched = true;

  /// The solution as a package item, with [id] (a new one's) and the
  /// version raised.
  Map<String, dynamic> toJson({required String id}) {
    Map<String, String> label(String text) => {
      'sv': text.trim(),
      'en': text.trim(),
    };
    Map<String, dynamic> answer(String question, Set<String> answers) => {
      'answer': {'question': question, 'in': answers.toList()},
    };
    final json = <String, dynamic>{...?base};
    json
      ..['id'] = id
      ..['version'] = version + 1
      ..['area'] = area
      ..['kind'] = 'change'
      ..['name'] = label(name)
      ..['command'] = label(command.toUpperCase())
      ..['instruction'] = label(instruction)
      ..['requires'] = [
        for (final entry in requires.entries)
          if (entry.value.isNotEmpty) answer(entry.key, entry.value),
        ...kept,
      ]
      ..remove('hidden');
    if (why.trim().isEmpty) {
      json.remove('why');
    } else {
      json['why'] = label(why);
    }
    final verifying = [
      for (final entry in verify.entries)
        if (entry.value.isNotEmpty)
          {'question': entry.key, 'in': entry.value.toList()},
    ];
    if (verifying.isEmpty) {
      json.remove('verify');
    } else {
      json['verify'] = verifying;
    }
    if (!keepsBlocks) {
      final blocking = [
        for (final entry in blocks.entries)
          if (entry.value.isNotEmpty) answer(entry.key, entry.value),
      ];
      if (blocking.isEmpty) {
        json.remove('blocks');
      } else {
        json['blocks'] = blocking.length == 1
            ? blocking.single
            : {'any': blocking};
      }
    }
    final otherRisks = [...?(base?['risks'] as List?)?.skip(1)];
    json['risks'] = [if (risk.trim().isNotEmpty) label(risk), ...otherRisks];
    if ((json['risks'] as List).isEmpty) json.remove('risks');
    if ((json['evaluate'] as List?)?.isNotEmpty != true) {
      json['evaluate'] = defaultSolutionEffects;
    }
    json.putIfAbsent('priority', () => 60);
    return json;
  }
}

/// An id for a new solution at [scope] (`team` or `club`), from its
/// command: `resp.team.stang_kanten-k3x9`.
String newSolutionId(String scope, String command, {Random? random}) {
  final slug = command
      .toLowerCase()
      .replaceAll(RegExp('[åä]'), 'a')
      .replaceAll('ö', 'o')
      .replaceAll(RegExp('[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final short = slug.length > 24 ? slug.substring(0, 24) : slug;
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final rng = random ?? Random.secure();
  final tail = String.fromCharCodes([
    for (var i = 0; i < 4; i++) chars.codeUnitAt(rng.nextInt(chars.length)),
  ]);
  return 'resp.$scope.${short.isEmpty ? 'losning' : short}-$tail';
}

/// What stops a draft, or should make the coach look again.
class DraftIssue {
  const DraftIssue(this.code, this.sv, this.en, {this.blocking = true});
  final String code, sv, en;

  /// False for a warning: it can be saved anyway.
  final bool blocking;

  String of({required bool swedish}) => swedish ? sv : en;
}

/// Checks [draft] against [content], the content it will be used with
/// (its own earlier version included, which is skipped).
List<DraftIssue> checkDraft(SolutionDraft draft, AnalysisContent content) {
  final issues = <DraftIssue>[];
  if (draft.area.isEmpty || content.areas.every((a) => a.id != draft.area)) {
    issues.add(const DraftIssue('area', 'Välj område.', 'Pick an area.'));
  }
  if (draft.command.trim().isEmpty) {
    issues.add(
      const DraftIssue('command', 'Skriv ett kommando.', 'Write a command.'),
    );
  }
  if (draft.name.trim().isEmpty) {
    issues.add(const DraftIssue('name', 'Skriv ett namn.', 'Write a name.'));
  }
  if (draft.instruction.trim().isEmpty) {
    issues.add(
      const DraftIssue(
        'instruction',
        'Skriv instruktionen.',
        'Write the instruction.',
      ),
    );
  }
  final texts = [draft.name, draft.instruction, draft.why, draft.risk];
  if (draft.command.trim().length > 24 ||
      texts.any((text) => text.trim().length > maxSolutionText)) {
    issues.add(
      const DraftIssue(
        'too_long',
        'En text är för lång (kommando högst 24 tecken, övriga 300).',
        'A text is too long (command 24 characters, others 300).',
      ),
    );
  }
  final requires = {
    for (final entry in draft.requires.entries)
      if (entry.value.isNotEmpty) entry.key: entry.value,
  };
  if (requires.isEmpty && draft.kept.isEmpty) {
    issues.add(
      const DraftIssue(
        'requires',
        'Välj minst ett svar under Bygger på – annars visas den aldrig.',
        'Pick at least one answer under Builds on – or it never shows.',
      ),
    );
  }
  final overlap = [
    for (final entry in requires.entries)
      if (draft.blocks[entry.key]?.any(entry.value.contains) ?? false)
        entry.key,
  ];
  if (overlap.isNotEmpty) {
    issues.add(
      const DraftIssue(
        'never',
        'Samma svar finns under Bygger på och Passar inte om – den kan '
            'aldrig visas.',
        'The same answer is under Builds on and Does not fit – it can never '
            'show.',
      ),
    );
  }
  final others = [
    for (final response in content.responses)
      if (response.id != draft.id && !response.hidden) response,
  ];
  final command = draft.command.trim().toUpperCase();
  if (command.isNotEmpty &&
      others.any((r) => r.command.sv.trim().toUpperCase() == command)) {
    issues.add(
      const DraftIssue(
        'command_taken',
        'Kommandot används redan av en annan lösning.',
        'Another solution already uses the command.',
      ),
    );
  }
  String key(Map<String, Set<String>> picks) =>
      (picks.entries
              .map((e) => '${e.key}=${(e.value.toList()..sort())}')
              .toList()
            ..sort())
          .join('&');
  if (requires.isNotEmpty) {
    final mine = key(requires);
    for (final response in others) {
      final theirs = <String, Set<String>>{};
      for (final condition in response.requires) {
        if (condition is AnswerCondition) {
          theirs[condition.question] = condition.answers;
        }
      }
      if (theirs.length == response.requires.length && key(theirs) == mine) {
        issues.add(
          DraftIssue(
            'same_as',
            'Bygger på samma svar som ${response.command.sv}.',
            'Builds on the same answers as ${response.command.en}.',
            blocking: false,
          ),
        );
        break;
      }
    }
  }
  return issues;
}

/// A draft from the coach's own instruction in a match (E5): its area,
/// command and text, and as "Bygger på" the answers then given to the
/// area's questions (all the answers, when none of them were the area's).
/// Unclear and other answers are left out: a solution cannot build on them.
SolutionDraft draftFromOwn({
  required String area,
  required String command,
  required String instruction,
  required Map<String, dynamic> answers,
  required AnalysisContent content,
}) {
  final given = <String, Set<String>>{};
  for (final MapEntry(:key, :value) in answers.entries) {
    final question = content.question(key);
    if (question == null || value is! List) continue;
    final pickable = {
      for (final answer in pickableAnswers(question)) answer.id,
    };
    final picked = {
      for (final answer in value)
        if (pickable.contains(answer)) '$answer',
    };
    if (picked.isNotEmpty) given[key] = picked;
  }
  final inArea = {
    for (final MapEntry(:key, :value) in given.entries)
      if (content.question(key)?.area == area) key: value,
  };
  return SolutionDraft(
    area: area,
    command: command.toUpperCase(),
    name: command,
    instruction: instruction,
    requires: inArea.isNotEmpty ? inArea : given,
  );
}
