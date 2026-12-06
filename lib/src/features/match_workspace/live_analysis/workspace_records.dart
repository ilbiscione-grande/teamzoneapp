/// The workspace's registrations (Live Analysis 2.0, step 1d): answers,
/// Problem/Möjlighet and set pieces as `core.match_analysis_items`, and the
/// engine state read back from them. Pure: no I/O.
///
/// The current answer to a question is its latest active answer item. The
/// server marks an answer it replaces as `replaced`, but the device does
/// not rely on that: an undone (voided) answer brings the one before it
/// back on every device, with nothing to rewrite.
library;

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

/// The open Problem/Möjlighet flags, oldest first.
List<AnalysisItem> openFlags(MatchAnalysis analysis) => [
  for (final item in analysis.items.values)
    if (item.isActive && item.kind == LiveKind.flag && item.status == 'open')
      item,
]..sort(_byMade);

/// What the engine reads, from the registrations. [skipped] and the
/// context are the device's.
EngineState engineStateFrom(
  MatchAnalysis analysis, {
  Set<String> skipped = const {},
  EngineContext context = const EngineContext(),
}) {
  final answers = <String, EngineAnswer>{};
  var order = 0;
  for (final item in answerItems(analysis)) {
    order++;
    final question = item.definitionKey!;
    final before = answers[question];
    answers[question] = EngineAnswer(
      question,
      answerValues(item),
      order: order,
      firstOrder: before?.firstOrder,
    );
  }
  return EngineState(
    answers: answers,
    skipped: skipped,
    flags: [
      for (final item in openFlags(analysis))
        EngineFlag('${item.detail['type']}', '${item.detail['area']}'),
    ],
    decisions: [
      for (final item in decisionItems(analysis))
        EngineDecision('${item.detail['response']}', item.status ?? ''),
    ],
    context: context,
  );
}

/// The active decisions (step 2b makes them), oldest first.
List<AnalysisItem> decisionItems(MatchAnalysis analysis) => [
  for (final item in analysis.items.values)
    if (item.isActive && item.kind == LiveKind.decision) item,
]..sort(_byMade);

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
      },
      relatedIds: [?previous?.id],
      status: 'current',
    );
  }

  /// A Problem (`problem`) or Möjlighet (`opportunity`) in [area].
  AnalysisItem flag(
    String type,
    ContentArea area, {
    required AnalysisTime time,
  }) => _item(
    kind: LiveKind.flag,
    time: time,
    snapshot: area.label.toJson(),
    detail: {'type': type, 'area': area.id, 'content': content.versionKey},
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
}
