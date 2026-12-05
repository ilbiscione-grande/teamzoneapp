/// The half-time picture (step 3a): what the registrations of a chosen
/// period say, short enough for the dressing room, and the head coach's
/// three messages (Fortsätt med / Korrigera / Utnyttja). The digest is
/// worked out locally, without waiting for anything; the messages are
/// suggested from it, and the head coach picks, edits and saves them as a
/// `summary` registration (which needs match.plan, as the backend checks).
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';

/// Which part of the match a summary covers: one period (the half-time
/// picture uses the period just ended), or everything so far.
class SummaryScope {
  const SummaryScope.period(int this.period) : soFar = false;
  const SummaryScope.soFar() : period = null, soFar = true;

  final int? period;
  final bool soFar;

  /// The registration key: one summary per period, and one "so far".
  String get key => soFar ? 'summary:so_far' : 'summary:period_$period';

  /// Whether an observation made in [itemPeriod] belongs to it.
  bool covers(int? itemPeriod) => soFar || itemPeriod == period;

  @override
  bool operator ==(Object other) =>
      other is SummaryScope && other.period == period && other.soFar == soFar;

  @override
  int get hashCode => Object.hash(period, soFar);
}

/// The three messages, in the order the head coach gives them.
abstract final class SummaryMessage {
  static const keep = 'keep';
  static const fix = 'fix';
  static const exploit = 'exploit';
  static const all = [keep, fix, exploit];

  static const labels = {
    keep: AnalysisLabel('Fortsätt med', 'Keep doing'),
    fix: AnalysisLabel('Korrigera', 'Correct'),
    exploit: AnalysisLabel('Utnyttja', 'Exploit'),
  };
}

/// What the registrations of a scope say, in the order the specification
/// gives: structures, recurring behaviour, opportunities, threats,
/// adjustments with their evaluation, and the instructions in force.
class MatchDigest {
  const MatchDigest({
    required this.scope,
    required this.observationCount,
    required this.structures,
    required this.behaviours,
    required this.opportunities,
    required this.threats,
    required this.adjustments,
    required this.activeInstructions,
  });

  final SummaryScope scope;
  final int observationCount;

  /// Phase → the structures in force, newest last.
  final Map<String, List<AnalysisItem>> structures;

  /// Repeated observations and combinations, most important first.
  final List<DetectedPattern> behaviours;
  final List<ResponseSuggestion> opportunities, threats;

  /// Adjustments made in the scope, with their evaluations.
  final List<AdjustmentView> adjustments;

  /// Every instruction that applies now, whenever it was given.
  final List<AdjustmentView> activeInstructions;

  bool get isEmpty =>
      observationCount == 0 && structures.isEmpty && adjustments.isEmpty;
}

/// Works out the digest for [scope]: observations, structures and
/// adjustments from the scope only; leaders' verdicts from any time.
MatchDigest buildDigest(
  MatchAnalysis analysis,
  List<TacticalResponse> bank,
  SummaryScope scope, {
  int? nowSeconds,
  int limit = 5,
}) {
  bool inScope(AnalysisItem item) =>
      const {
        AnalysisKind.observation,
        AnalysisKind.structure,
        AnalysisKind.adjustment,
      }.contains(item.kind)
      ? scope.covers(item.period)
      : true;
  final scoped = MatchAnalysis(
    eventId: analysis.eventId,
    teamId: analysis.teamId,
    canEdit: analysis.canEdit,
    canDecide: analysis.canDecide,
    items: {
      for (final item in analysis.items.values)
        if (inScope(item)) item.id: item,
    },
    profile: analysis.profile,
  );
  // The end of the scope: the recent window is its last minutes.
  final end = scope.soFar
      ? nowSeconds
      : scoped.items.values
            .where((item) => item.kind == AnalysisKind.observation)
            .fold<int?>(null, (latest, item) {
              final at = item.elapsedSeconds ?? 0;
              return latest == null || at > latest ? at : latest;
            });
  final patterns = detectPatterns(scoped, nowSeconds: end);
  final suggestions = suggestResponses(
    scoped,
    bank,
    nowSeconds: end,
    patterns: patterns,
  );
  // Set aside by a leader ("not now" or a dismissed pattern) stays out;
  // made into an adjustment, it shows under adjustments instead.
  final relevant = suggestions
      .where((s) => s.open || s.adjustment != null)
      .where((s) => s.verdict != 'dismissed' || s.newSinceVerdict > 0)
      .toList();
  return MatchDigest(
    scope: scope,
    observationCount: scoped.items.values
        .where((item) => item.isActive && item.kind == AnalysisKind.observation)
        .length,
    structures: scoped.currentStructures,
    behaviours: patterns
        .where(
          (p) =>
              p.open &&
              (p.level != PatternLevel.single || p.highPriority) &&
              p.verdict != PatternVerdict.outdated,
        )
        .take(limit)
        .toList(),
    opportunities: relevant
        .where((s) => s.response.insight == ResponseInsight.opportunity)
        .take(3)
        .toList(),
    threats: relevant
        .where((s) => s.response.insight == ResponseInsight.threat)
        .take(3)
        .toList(),
    adjustments: adjustmentsOf(scoped),
    activeInstructions: adjustmentsOf(
      analysis,
    ).where((view) => AdjustmentStatus.isCurrent(view.status)).toList(),
  );
}

/// Texts the head coach may pick for each message, best first. Only
/// suggestions: nothing is chosen until the head coach does.
Map<String, List<String>> suggestMessages(
  MatchDigest digest, {
  required bool swedish,
}) {
  final keep = <String>[], fix = <String>[], exploit = <String>[];
  for (final view in digest.adjustments.reversed) {
    switch (view.latest?.status) {
      case EvaluationResult.working:
        keep.add(view.instruction);
      case EvaluationResult.partly || EvaluationResult.notWorking:
        fix.add(view.instruction);
    }
  }
  for (final view in digest.activeInstructions.reversed) {
    if (view.latest?.status == null ||
        view.latest?.status == EvaluationResult.tooEarly) {
      keep.add(view.instruction);
    }
  }
  for (final s in digest.threats) {
    fix.add(s.response.action.of(swedish: swedish));
  }
  for (final s in digest.opportunities) {
    exploit.add(s.response.action.of(swedish: swedish));
  }
  List<String> unique(List<String> list) => [
    for (final (index, text) in list.indexed)
      if (text.trim().isNotEmpty && list.indexOf(text) == index) text.trim(),
  ].take(4).toList();
  return {
    SummaryMessage.keep: unique(keep),
    SummaryMessage.fix: unique(fix),
    SummaryMessage.exploit: unique(exploit),
  };
}

/// The saved summary of [scope], the latest if several.
AnalysisItem? savedSummary(MatchAnalysis analysis, SummaryScope scope) {
  AnalysisItem? found;
  for (final item in analysis.items.values) {
    if (!item.isActive ||
        item.kind != AnalysisKind.summary ||
        item.definitionKey != scope.key) {
      continue;
    }
    if (found == null || item.recordedAt.isAfter(found.recordedAt)) {
      found = item;
    }
  }
  return found;
}

/// The detail a summary is saved with: the three messages and what it
/// covers (so the history says which period it was).
Map<String, dynamic> summaryDetail(
  SummaryScope scope,
  Map<String, String> messages, {
  int? observationCount,
}) => {
  for (final key in SummaryMessage.all)
    if ((messages[key] ?? '').trim().isNotEmpty)
      key: messages[key]!.trim().length > 300
          ? messages[key]!.trim().substring(0, 300)
          : messages[key]!.trim(),
  if (scope.period != null) 'period': scope.period,
  if (scope.soFar) 'so_far': true,
  'observations': ?observationCount,
};

/// A new summary of [scope].
AnalysisItem summaryItem({
  required String id,
  required SummaryScope scope,
  required Map<String, String> messages,
  required AnalysisTime time,
  required DateTime now,
  required AnalysisLabel title,
  int? observationCount,
}) => AnalysisItem(
  id: id,
  kind: AnalysisKind.summary,
  definitionKey: scope.key,
  definitionSnapshot: {'sv': title.sv, 'en': title.en},
  period: time.period,
  elapsedSeconds: time.elapsedSeconds,
  displayMinute: time.displayMinute,
  clockSource: time.clockSource,
  recordedAt: now.toUtc(),
  detail: summaryDetail(scope, messages, observationCount: observationCount),
  pending: true,
);
