/// The workspace's registrations (Live Analysis 2.0, step 1d): answers,
/// Problem/Möjlighet and set pieces as `core.match_analysis_items`, and the
/// engine state read back from them. Pure: no I/O.
///
/// The current answer to a question is its latest active answer item. The
/// server marks an answer it replaces as `replaced`, but the device does
/// not rely on that: an undone (voided) answer brings the one before it
/// back on every device, with nothing to rewrite.
library;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// The kinds the new workspace makes.
abstract final class LiveKind {
  static const answer = 'answer';
  static const flag = 'flag';
  static const decision = 'decision';
  static const setPiece = 'set_piece';
  static const evaluation = 'evaluation';
}

/// A set piece's type, with its name.
class SetPieceType {
  const SetPieceType(this.id, this.label);
  final String id;
  final ContentLabel label;
}

const setPieceTypes = [
  SetPieceType('corner', ContentLabel('Hörna', 'Corner')),
  SetPieceType('free_kick', ContentLabel('Frispark', 'Free kick')),
  SetPieceType('throw_in', ContentLabel('Inkast', 'Throw-in')),
  SetPieceType('penalty', ContentLabel('Straff', 'Penalty')),
];

/// Whose set piece: ours or theirs.
const setPieceSides = {
  'us': ContentLabel('Vår', 'Ours'),
  'them': ContentLabel('Deras', 'Theirs'),
};

/// The active answer items of [analysis], oldest first (when they were
/// made: a corrected minute does not reorder what was answered after
/// what).
List<AnalysisItem> answerItems(MatchAnalysis analysis) {
  final items = [
    for (final item in analysis.items.values)
      if (item.isActive &&
          item.kind == LiveKind.answer &&
          item.definitionKey != null)
        item,
  ]..sort(_byMade);
  return items;
}

int _byMade(AnalysisItem a, AnalysisItem b) {
  final byTime = a.recordedAt.compareTo(b.recordedAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

/// The values an answer item gives.
Set<String> answerValues(AnalysisItem item) => {
  for (final value in item.detail['values'] as List? ?? const [])
    if (value is String) value,
};

/// Question id → its current answer item.
Map<String, AnalysisItem> currentAnswerItems(MatchAnalysis analysis) => {
  for (final item in answerItems(analysis)) item.definitionKey!: item,
};

/// The flag type for "De har ändrat sig" (2026-12-13): shared, so every
/// leader's device asks the area again.
const changeFlag = 'change';

/// The open Problem/Möjlighet flags, oldest first.
List<AnalysisItem> openFlags(MatchAnalysis analysis) => [
  for (final item in analysis.items.values)
    if (item.isActive &&
        item.kind == LiveKind.flag &&
        item.status == 'open' &&
        item.detail['type'] != changeFlag)
      item,
]..sort(_byMade);

/// Area → the last time the coach said the opponent changed there.
Map<String, DateTime> changedAreas(MatchAnalysis analysis) {
  final found = <String, DateTime>{};
  for (final item in analysis.items.values) {
    if (!item.isActive ||
        item.kind != LiveKind.flag ||
        item.detail['type'] != changeFlag) {
      continue;
    }
    final area = '${item.detail['area']}';
    final before = found[area];
    if (before == null || item.recordedAt.isAfter(before)) {
      found[area] = item.recordedAt;
    }
  }
  return found;
}

/// What the engine reads, from the registrations. [skipped] and the
/// context are the device's.
EngineState engineStateFrom(
  MatchAnalysis analysis, {
  Set<String> skipped = const {},
  EngineContext context = const EngineContext(),
  Set<String> reopened = const {},
}) {
  final answers = <String, EngineAnswer>{};
  final evaluations = evaluationsByDecision(analysis);
  var order = 0;
  for (final item in answerItems(analysis)) {
    order++;
    final question = item.definitionKey!;
    final before = answers[question];
    final values = answerValues(item);
    final same = before != null && setEquals(before.values, values);
    // Only an answer given when asked again counts as a second sighting
    // (2026-12-14). Registrations from before the mark do not: a repeat
    // then may have been a second tap in the same moment.
    final again = item.detail['again'] == true;
    answers[question] = EngineAnswer(
      question,
      values,
      order: order,
      firstOrder: before?.firstOrder,
      changedOrder: same ? before.changedOrder : order,
      seen: same ? before.seen + (again ? 1 : 0) : 1,
      period: item.period,
      minute: switch (item.elapsedSeconds) {
        final seconds? => seconds ~/ 60,
        null => null,
      },
    );
  }
  return EngineState(
    answers: answers,
    skipped: skipped,
    flags: [
      for (final item in openFlags(analysis))
        EngineFlag(
          '${item.detail['type']}',
          '${item.detail['area']}',
          situation: item.detail['situation'] as String?,
        ),
    ],
    setPieces: [
      for (final item in analysis.items.values)
        if (item.isActive && item.kind == LiveKind.setPiece)
          EngineSetPiece('${item.detail['type']}', '${item.detail['side']}'),
    ],
    decisions: [
      for (final item in decisionItems(analysis))
        EngineDecision(
          '${item.detail['response']}',
          item.status ?? '',
          evaluation: evaluations[item.id]?.last.status,
        ),
    ],
    context: context,
    reopened: reopened,
  );
}

/// The active decisions (step 2b makes them), oldest first.
List<AnalysisItem> decisionItems(MatchAnalysis analysis) => [
  for (final item in analysis.items.values)
    if (item.isActive && item.kind == LiveKind.decision) item,
]..sort(_byMade);

/// Decision id → its active evaluations, oldest first (step 2c).
Map<String, List<AnalysisItem>> evaluationsByDecision(MatchAnalysis analysis) {
  final found = <String, List<AnalysisItem>>{};
  final items = [
    for (final item in analysis.items.values)
      if (item.isActive && item.kind == LiveKind.evaluation) item,
  ]..sort(_byMade);
  for (final item in items) {
    for (final id in item.relatedIds) {
      found.putIfAbsent(id, () => []).add(item);
    }
  }
  return found;
}

/// The results a quick evaluation gives, in the order shown (the existing
/// `evaluation` statuses).
const evaluationResults = ['working', 'partly', 'not_working', 'too_early'];

/// What follows an evaluation (as the old flow's `detail.decision`).
const evaluationNext = ['keep', 'change', 'stop'];

/// How it was carried out – apart from what it gave.
const evaluationExecution = ['good', 'partly', 'poor'];

/// How many situations it was tested in.
const evaluationSituations = ['0', '1-2', '3-5', '6+'];

/// Builds the device's new registrations at [time].
class LiveRecords {
  LiveRecords(
    this.content, {
    String Function()? newId,
    DateTime Function()? now,
  }) : _newId = newId ?? newAnalysisId,
       _now = now ?? DateTime.now;

  final AnalysisContent content;
  final String Function() _newId;
  final DateTime Function() _now;

  AnalysisItem _item({
    required String kind,
    required AnalysisTime time,
    String? definitionKey,
    Map<String, dynamic> snapshot = const {},
    Map<String, dynamic> detail = const {},
    List<String> relatedIds = const [],
    String? status,
  }) => AnalysisItem(
    id: _newId(),
    kind: kind,
    definitionKey: definitionKey,
    definitionSnapshot: snapshot,
    period: time.period,
    elapsedSeconds: time.elapsedSeconds,
    displayMinute: time.displayMinute,
    clockSource: time.clockSource,
    recordedAt: _now().toUtc(),
    detail: detail,
    relatedIds: relatedIds,
    status: status,
    pending: true,
  );

  /// [values] as the answer to [question]; it replaces [previous] (kept in
  /// the history). The question and answers are stored as they read now,
  /// so the history never changes with the package.
  AnalysisItem answer(
    ContentQuestion question,
    Set<String> values, {
    required AnalysisTime time,
    AnalysisItem? previous,
    bool again = false,
    String? revision,
  }) {
    final ordered = [
      for (final answer in question.allAnswers)
        if (values.contains(answer.id)) answer,
    ];
    return _item(
      kind: LiveKind.answer,
      time: time,
      definitionKey: question.id,
      snapshot: {
        ...question.label.toJson(),
        'answers': [
          for (final answer in ordered)
            {'id': answer.id, ...answer.label.toJson()},
        ],
      },
      detail: {
        'values': [for (final answer in ordered) answer.id],
        'content': content.versionKey,
        // Asked again (to confirm, verify, after a change): counts as
        // another sighting. Revision: `correction` (it was wrong) or
        // `change` (the opponent changed), 2026-12-14.
        if (again) 'again': true,
        'revision': ?revision,
      },
      relatedIds: [?previous?.id],
      status: 'current',
    );
  }

  /// A Problem (`problem`), Möjlighet (`opportunity`) or "De har
  /// ändrat sig" (`change`) in [area]; for a concrete [situation]
  /// (2026-12-14), its name is what the history shows.
  AnalysisItem flag(
    String type,
    ContentArea area, {
    required AnalysisTime time,
    ContentSituation? situation,
  }) => _item(
    kind: LiveKind.flag,
    time: time,
    snapshot: (situation?.label ?? area.label).toJson(),
    detail: {
      'type': type,
      'area': area.id,
      'situation': ?situation?.id,
      'content': content.versionKey,
    },
    status: 'open',
  );

  AnalysisItem setPiece(
    SetPieceType type,
    String side, {
    required AnalysisTime time,
  }) => _item(
    kind: LiveKind.setPiece,
    time: time,
    snapshot: type.label.toJson(),
    detail: {'type': type.id, 'side': side},
  );

  /// A solution decided on ([status] `chosen`) or saved for later
  /// (`suggested`), with the match as it was then ([context]). [own] is the
  /// coach's own instruction (response [ownResponse]); [adapted] marks a
  /// package instruction the coach changed. A decision that takes over from
  /// others names them in [replaces].
  AnalysisItem decision({
    required String response,
    required String area,
    required ContentLabel name,
    required ContentLabel command,
    required String instruction,
    required String status,
    required AnalysisTime time,
    required Map<String, dynamic> context,
    int? version,
    bool adapted = false,
    bool own = false,
    List<String> replaces = const [],
    Map<String, dynamic> extra = const {},
  }) => _item(
    kind: LiveKind.decision,
    time: time,
    definitionKey: response,
    snapshot: {...name.toJson(), 'command': command.toJson()},
    detail: {
      'response': response,
      'version': ?version,
      'area': area,
      'instruction': instruction.length > maxInstructionLength
          ? instruction.substring(0, maxInstructionLength)
          : instruction,
      if (adapted) 'adapted': true,
      if (own) 'own': true,
      'content': content.versionKey,
      'context': context,
      ...extra,
    },
    relatedIds: replaces,
    status: status,
  );

  /// A half-time or after-match picture's messages (step 4a), saved as the
  /// existing `summary` kind (the server lets only match.plan save it).
  AnalysisItem summary(
    String key,
    ContentLabel title,
    Map<String, dynamic> detail, {
    required AnalysisTime time,
  }) => _item(
    kind: AnalysisKind.summary,
    time: time,
    definitionKey: key,
    snapshot: title.toJson(),
    detail: {...detail, 'content': content.versionKey},
  );

  /// An evaluation of [decision]: [result] (what it gave) and, when deep,
  /// how it was carried out, in how many situations, the package's effects
  /// seen, a note, and what follows ([next]).
  AnalysisItem evaluation(
    AnalysisItem decision,
    String result, {
    required AnalysisTime time,
    bool deep = false,
    String? execution,
    String? situations,
    List<String> effects = const [],
    String? note,
    String? next,
  }) {
    final text = note?.trim() ?? '';
    return _item(
      kind: LiveKind.evaluation,
      time: time,
      definitionKey: decision.definitionKey,
      snapshot: decision.definitionSnapshot,
      detail: {
        'type': deep ? 'deep' : 'quick',
        'execution': ?execution,
        'situations': ?situations,
        if (effects.isNotEmpty) 'effects': effects,
        if (text.isNotEmpty)
          'note': text.length > maxInstructionLength
              ? text.substring(0, maxInstructionLength)
              : text,
        'decision': ?next,
        'content': content.versionKey,
      },
      relatedIds: [decision.id],
      status: result,
    );
  }
}

/// The response id of the coach's own instruction.
const ownResponse = 'own';

/// How long an instruction may be (the registration's detail is small).
const maxInstructionLength = 500;

/// The statuses a decision moves through, in order, while in force.
const decisionSteps = ['chosen', 'communicated', 'active'];

/// The command a decision item shows.
String decisionCommand(AnalysisItem item, {required bool swedish}) {
  final command = item.definitionSnapshot['command'];
  if (command is Map) {
    final text = command[swedish ? 'sv' : 'en'] ?? command['sv'];
    if (text is String && text.isNotEmpty) return text;
  }
  return item.label(swedish: swedish);
}
