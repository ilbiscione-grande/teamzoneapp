/// Tactical adjustments and their evaluation (step 2c): a decision by the
/// staff to change how we play, made from an observation, a pattern, a
/// suggestion, the response bank or by hand. It is proposed by anyone who
/// analyses; deciding, communicating and closing it needs match.plan (the
/// backend checks). An evaluation is its own registration linked to the
/// adjustment, so every verdict stays in the history.
///
/// The before/after comparison only counts registrations: it shows the
/// periods and the numbers and never says the adjustment caused a change.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';

/// core.match_analysis_items.status for an adjustment, in order.
abstract final class AdjustmentStatus {
  static const proposed = 'proposed';
  static const decided = 'decided';
  static const communicated = 'communicated';
  static const active = 'active';
  static const evaluated = 'evaluated';
  static const closed = 'closed';
  static const replaced = 'replaced';

  static const all = [
    proposed,
    decided,
    communicated,
    active,
    evaluated,
    closed,
    replaced,
  ];

  /// Instructions the players have been given and that still apply
  /// (an evaluated one too, until it is closed or replaced).
  static bool isCurrent(String? status) =>
      status == communicated || status == active || status == evaluated;

  /// Not yet given to the players.
  static bool isPending(String? status) =>
      status == null || status == proposed || status == decided;

  static const labels = {
    proposed: AnalysisLabel('Föreslagen', 'Proposed'),
    decided: AnalysisLabel('Beslutad', 'Decided'),
    communicated: AnalysisLabel('Kommunicerad', 'Communicated'),
    active: AnalysisLabel('Aktiv', 'Active'),
    evaluated: AnalysisLabel('Utvärderad', 'Evaluated'),
    closed: AnalysisLabel('Avslutad', 'Closed'),
    replaced: AnalysisLabel('Ersatt', 'Replaced'),
  };
}

/// core.match_analysis_items.status for an evaluation.
abstract final class EvaluationResult {
  static const notEvaluated = 'not_evaluated';
  static const working = 'working';
  static const partly = 'partly';
  static const notWorking = 'not_working';
  static const tooEarly = 'too_early';

  /// The quick choices, in the order shown.
  static const quick = [working, partly, notWorking, tooEarly];

  static const labels = {
    notEvaluated: AnalysisLabel('Ej utvärderad', 'Not evaluated'),
    working: AnalysisLabel('Fungerar', 'Working'),
    partly: AnalysisLabel('Fungerar delvis', 'Partly working'),
    notWorking: AnalysisLabel('Fungerar inte', 'Not working'),
    tooEarly: AnalysisLabel('För tidigt att bedöma', 'Too early to say'),
  };
}

/// What the leaders decide after an evaluation.
abstract final class EvaluationDecision {
  static const keep = 'keep';
  static const change = 'change';
  static const stop = 'stop';

  static const labels = {
    keep: AnalysisLabel('Fortsätt', 'Keep it'),
    change: AnalysisLabel('Ändra instruktionen', 'Change the instruction'),
    stop: AnalysisLabel('Avsluta', 'Stop it'),
  };
}

/// Where an adjustment was made from.
abstract final class AdjustmentOrigin {
  static const observation = 'observation';
  static const pattern = 'pattern';
  static const suggestion = 'suggestion';
  static const bank = 'bank';
  static const manual = 'manual';
}

/// A new adjustment. [definitionKey] is what it answers (a response's,
/// pattern's or observation's key), null when made by hand; [relatedIds]
/// are the observations behind it.
AnalysisItem adjustmentItem({
  required String id,
  required String instruction,
  required String origin,
  required AnalysisTime time,
  required DateTime now,
  String status = AdjustmentStatus.proposed,
  String? phase,
  String? definitionKey,
  TacticalResponse? response,
  List<String> relatedIds = const [],
  String? positions,
  String? effect,
  String? responsible,
  bool highPriority = false,
  String? insight,
  bool swedish = true,
}) {
  final text = instruction.trim();
  String? clean(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
  return AnalysisItem(
    id: id,
    kind: AnalysisKind.adjustment,
    phase: phase,
    definitionKey: definitionKey,
    definitionSnapshot: {
      'sv': text,
      'en': text,
      'source': origin,
      if (response != null) 'response': response.name.of(swedish: swedish),
      if (response != null) 'response_source': response.source,
    },
    period: time.period,
    elapsedSeconds: time.elapsedSeconds,
    displayMinute: time.displayMinute,
    clockSource: time.clockSource,
    recordedAt: now.toUtc(),
    detail: {
      'instruction': text,
      'positions': ?clean(positions),
      'effect': ?clean(effect),
      'responsible': ?clean(responsible),
      if (highPriority) 'priority': 'high',
      'insight': ?insight,
      if (AdjustmentStatus.isCurrent(status)) ...startedDetail(time),
    },
    relatedIds: relatedIds.length > 20
        ? relatedIds.sublist(relatedIds.length - 20)
        : relatedIds,
    status: status,
    pending: true,
  );
}

/// When the players were given the instruction: kept in the detail, so
/// the adjustment's own time stays when it was proposed.
Map<String, dynamic> startedDetail(AnalysisTime time) => {
  if (time.elapsedSeconds != null) 'started_seconds': time.elapsedSeconds,
  if (time.displayMinute != null) 'started_minute': time.displayMinute,
};

/// The changes that move [adjustment] to [status] (and note when it
/// started applying, the first time it does).
Map<String, dynamic> statusChange(
  AnalysisItem adjustment,
  String status,
  AnalysisTime time,
) => {
  'status': status,
  if (AdjustmentStatus.isCurrent(status) &&
      adjustment.detail['started_seconds'] == null)
    'detail': {...adjustment.detail, ...startedDetail(time)},
};

/// An evaluation of [adjustment]: one of [EvaluationResult], with a note
/// and a decision if given.
AnalysisItem evaluationItem({
  required String id,
  required AnalysisItem adjustment,
  required String result,
  required AnalysisTime time,
  required DateTime now,
  String? note,
  String? decision,
  bool unwanted = false,
}) => AnalysisItem(
  id: id,
  kind: AnalysisKind.evaluation,
  phase: adjustment.phase,
  definitionKey: adjustment.definitionKey,
  definitionSnapshot: {
    'sv': adjustment.definitionSnapshot['sv'] ?? '',
    'en': adjustment.definitionSnapshot['en'] ?? '',
  },
  period: time.period,
  elapsedSeconds: time.elapsedSeconds,
  displayMinute: time.displayMinute,
  clockSource: time.clockSource,
  recordedAt: now.toUtc(),
  detail: {
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    'decision': ?decision,
    if (unwanted) 'unwanted': true,
  },
  relatedIds: [adjustment.id],
  status: result,
  pending: true,
);

/// An adjustment with its evaluations, newest last.
class AdjustmentView {
  const AdjustmentView(this.item, this.evaluations);
  final AnalysisItem item;
  final List<AnalysisItem> evaluations;

  String get status => item.status ?? AdjustmentStatus.proposed;
  String get instruction =>
      '${item.detail['instruction'] ?? item.definitionSnapshot['sv'] ?? ''}';
  AnalysisItem? get latest => evaluations.isEmpty ? null : evaluations.last;

  /// Match time from which it applied (else when it was made).
  int? get startedSeconds =>
      (item.detail['started_seconds'] as num?)?.toInt() ?? item.elapsedSeconds;
  String? get startedMinute =>
      item.detail['started_minute'] as String? ?? item.displayMinute;
}

/// Every adjustment not undone, in match order, with its evaluations.
List<AdjustmentView> adjustmentsOf(MatchAnalysis analysis) {
  final timeline = analysis.timeline;
  final evaluations = <String, List<AnalysisItem>>{};
  for (final item in timeline) {
    if (!item.isActive || item.kind != AnalysisKind.evaluation) continue;
    for (final id in item.relatedIds) {
      evaluations.putIfAbsent(id, () => []).add(item);
    }
  }
  return [
    for (final item in timeline)
      if (item.isActive && item.kind == AnalysisKind.adjustment)
        AdjustmentView(item, evaluations[item.id] ?? const []),
  ];
}

/// Registrations of the same observations before and after an
/// adjustment, over equally long periods where the match allows.
class AdjustmentComparison {
  const AdjustmentComparison({
    required this.keys,
    required this.before,
    required this.after,
    required this.beforeMinutes,
    required this.afterMinutes,
  });
  final List<String> keys;
  final int before, after;
  final int beforeMinutes, afterMinutes;

  /// Too little to say anything: a short period or few registrations.
  bool get uncertain => afterMinutes < 10 || before + after < 4;
}

/// Compares the observations behind [adjustment] (its related ones, or
/// [triggers]) in the [window] minutes before it started and as long after
/// as the match has gone (at most [window]). Null when there is nothing to
/// compare.
AdjustmentComparison? compareAround(
  MatchAnalysis analysis,
  AdjustmentView adjustment, {
  required int nowSeconds,
  List<String> triggers = const [],
  int window = 15,
}) {
  final start = adjustment.startedSeconds;
  if (start == null || nowSeconds <= start) return null;
  final keys = <String>{
    ...triggers,
    for (final id in adjustment.item.relatedIds)
      if (analysis.items[id] case final item?)
        if (item.kind == AnalysisKind.observation && item.definitionKey != null)
          item.definitionKey!,
  }.toList();
  if (keys.isEmpty) return null;
  final afterSeconds = (nowSeconds - start).clamp(0, window * 60);
  final beforeSeconds = start.clamp(0, window * 60);
  var before = 0, after = 0;
  for (final item in analysis.items.values) {
    if (!item.isActive || item.kind != AnalysisKind.observation) continue;
    if (!keys.contains(item.definitionKey)) continue;
    final at = item.elapsedSeconds;
    if (at == null) continue;
    if (at < start && at >= start - beforeSeconds) before++;
    if (at >= start && at < start + afterSeconds) after++;
  }
  return AdjustmentComparison(
    keys: keys,
    before: before,
    after: after,
    beforeMinutes: (beforeSeconds / 60).round(),
    afterMinutes: (afterSeconds / 60).round(),
  );
}
