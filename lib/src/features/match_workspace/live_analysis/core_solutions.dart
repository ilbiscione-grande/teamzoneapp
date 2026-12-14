/// Which solutions the tactical core 1.0 offers, and in which order
/// (docs/implementation/live-analysis-tactical-core.md §6, spec §11, §16,
/// §18–19, approval 2026-12-14). Pure and deterministic; no percentages,
/// nothing the coach sees as a number.
///
/// Every solution is read from the links on the questions:
///
/// * **Relevant** – a ground observation activates it, or a deepening
///   answer supports it. One observation is enough (§4).
/// * **Supported** (Stöds av dina observationer) – a deepening Ja or
///   Ibland points at it, or two ground observations do.
/// * **Recommended** – a primary Ja supports it, its critical
///   prerequisite is confirmed by a question that observes it, and no risk
///   or obstacle holds. A Ja elsewhere never confirms the prerequisite.
/// * **Situational** – only Ibland supports it on its primary question:
///   still supported, never recommended (one answer, one level).
/// * **Conditional** – the prerequisite is not confirmed: shown with it.
/// * **Obstacle** – a `limits` link holds: the prerequisite is
///   contradicted. Never the first choice, whatever else supports it.
///
/// Nej on a primary link lowers the solution; Nej on a variant's link
/// leaves that variant out, not the solution (§16). Oklart does nothing.
/// Experience moves a solution at most [maxExperienceBonus] within its
/// level, never past an obstacle and never into relevance.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_core.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// A ground link's weight when the package gives none.
const groundWeight = 2;

/// Deepening answers: primary Ja, Ibland, Nej; secondary Ja, Ibland.
const primaryYes = 8, primarySometimes = 4, primaryNo = -4;
const secondaryYes = 3, secondarySometimes = 1;

/// Taken while a risk holds.
const riskPenalty = 2;

/// At most this much from earlier experiences, up or down.
const maxExperienceBonus = 2;

enum CoreLevel {
  /// Grundförslag: one observation makes it tactically interesting.
  suggestion,

  /// Stöds av dina observationer.
  supported,

  /// Rekommenderad: supported, prerequisite confirmed, nothing against.
  recommended,
}

/// One solution, or one variant of it, as the core offers it.
class CoreSolution {
  CoreSolution(this.solution, this.variant);

  final ContentResponse solution;
  final ContentVariant? variant;

  CoreLevel level = CoreLevel.suggestion;
  int score = 0;

  /// A primary link holds with Ja or Ibland (a concrete observation in
  /// block 2 about this solution, §18 point 2).
  bool primarySupported = false;
  bool primaryConfirmed = false;
  bool situational = false;
  bool prerequisiteConfirmed = false;
  bool obstacle = false;

  /// The questions whose answers made it relevant or supported, in the
  /// order they count (ground first): its explanation.
  final because = <String>[];

  /// Risks and obstacles that hold, and context notes.
  final risks = <ContentLabel>[];
  final obstacles = <ContentLabel>[];
  final notes = <ContentLabel>[];

  /// The team's instruction (§20–21), when the team has one.
  ContentLabel? teamInstruction;

  String get key =>
      variant == null ? solution.id : '${solution.id}/${variant!.id}';

  ContentLabel get command => variant?.command ?? solution.command;
  ContentLabel get instruction => variant?.instruction ?? solution.instruction;

  /// Needs the prerequisite checked on the pitch.
  bool get conditional => !prerequisiteConfirmed;

  @override
  String toString() =>
      '$key ${level.name} $score'
      '${obstacle ? ' obstacle' : ''}${situational ? ' situational' : ''}';
}

/// What the core offers for [track] (`us`, `them`, or null for both):
/// [CoreSolutions.top] the cards to show, [CoreSolutions.all] the rest in
/// order after them.
class CoreSolutions {
  const CoreSolutions(this.top, this.all);
  final List<CoreSolution> top;
  final List<CoreSolution> all;
}

/// The links per solution, built once per package.
final _index = Expando<Map<String, List<(ContentQuestion, ContentLink)>>>();

Map<String, List<(ContentQuestion, ContentLink)>> linksBySolution(
  AnalysisContent content,
) => _index[content] ??= () {
  final map = <String, List<(ContentQuestion, ContentLink)>>{};
  for (final question in content.questions) {
    for (final link in question.links) {
      (map[link.solution] ??= []).add((question, link));
    }
  }
  return map;
}();

/// Whether [question] is a ground observation (block 1).
bool isGround(ContentQuestion question) => question.suggested;

CoreSolutions coreSolutions(
  AnalysisContent content,
  EngineState state, {
  String? track,
  Map<String, int> experience = const {},
  Set<String> recheck = const {},
}) {
  final found = <CoreSolution>[];
  final index = linksBySolution(content);
  for (final solution in content.responses) {
    if (solution.hidden) continue;
    if (track != null && solution.track != track) continue;
    found.addAll(
      _read(content, solution, index[solution.id] ?? const [], state, recheck),
    );
  }
  for (final entry in found) {
    final bonus = experience[entry.key] ?? experience[entry.solution.id] ?? 0;
    entry.score += bonus.clamp(-maxExperienceBonus, maxExperienceBonus);
    final adaptation = content.adaptations[entry.solution.id];
    if (adaptation != null) {
      entry.teamInstruction =
          adaptation.variants[entry.variant?.id] ?? adaptation.instruction;
    }
  }
  found.sort(_compare);

  // Two variants of one solution only when each stands on its own Ja;
  // never the same thing twice.
  final top = <CoreSolution>[];
  final later = <CoreSolution>[];
  for (final entry in found) {
    final same = top.where((e) => e.solution.id == entry.solution.id).length;
    final allowed =
        same == 0 ||
        (same == 1 && entry.variant != null && entry.primaryConfirmed);
    if (top.length < content.maxSolutions && allowed && !entry.obstacle) {
      top.add(entry);
    } else {
      later.add(entry);
    }
  }
  return CoreSolutions(top, [...top, ...later]);
}

int _compare(CoreSolution a, CoreSolution b) {
  if (a.obstacle != b.obstacle) return a.obstacle ? 1 : -1;
  final level = b.level.index.compareTo(a.level.index);
  if (level != 0) return level;
  if (a.primarySupported != b.primarySupported) {
    return a.primarySupported ? -1 : 1;
  }
  final score = b.score.compareTo(a.score);
  if (score != 0) return score;
  final priority = b.solution.priority.compareTo(a.solution.priority);
  if (priority != 0) return priority;
  return a.key.compareTo(b.key);
}

/// The answer to [question], or null; an answer to be checked again
/// counts as not confirmed ([recheck]).
Set<String>? _answer(EngineState state, String question) =>
    state.answers[question]?.values;

List<CoreSolution> _read(
  AnalysisContent content,
  ContentResponse solution,
  List<(ContentQuestion, ContentLink)> links,
  EngineState state,
  Set<String> recheck,
) {
  var ground = 0;
  var groundCount = 0;
  var activated = false;
  final groundBecause = <String>[];

  // Per variant (null: the solution itself) what the deepening says.
  final support = <String?, int>{};
  final primaryPositive = <String?, bool>{};
  final primaryYesBy = <String?, bool>{};
  final checkedYesBy = <String?, bool>{};
  final secondaryYesBy = <String?, bool>{};
  final excluded = <String>{};
  final confirmed = <String?>{};
  final because = <String?, List<String>>{};
  final risks = <String?, List<ContentLabel>>{};
  final obstacles = <String?, List<ContentLabel>>{};
  final notes = <ContentLabel>[];

  for (final (question, link) in links) {
    final values = _answer(state, question.id);
    if (values == null) continue;
    final holds = values.any(link.on.contains);
    if (isGround(question)) {
      if (!holds) continue;
      final weight = link.weight ?? groundWeight;
      if (link.type == 'activates') {
        activated = true;
        ground += weight;
        groundCount++;
      } else {
        ground += weight;
      }
      groundBecause.add(question.id);
      continue;
    }
    final checked = !recheck.contains(question.id);
    final yes = values.contains('yes');
    final sometimes = values.contains('sometimes');
    final no = values.contains('no');
    final variant = link.variant;
    switch (link.type) {
      case 'supports' || 'variant':
        if (link.type == 'variant' && no) {
          excluded.add(variant!);
          continue;
        }
        final points = link.primary
            ? (yes
                  ? primaryYes
                  : sometimes
                  ? primarySometimes
                  : no
                  ? primaryNo
                  : 0)
            : (yes
                  ? secondaryYes
                  : sometimes
                  ? secondarySometimes
                  : 0);
        if (points == 0) continue;
        final at = link.type == 'variant' ? variant : null;
        support[at] = (support[at] ?? 0) + (checked ? points : points ~/ 2);
        if (points > 0) {
          (because[at] ??= []).add(question.id);
          if (link.primary) {
            primaryPositive[at] = true;
            if (yes) primaryYesBy[at] = true;
            if (yes && checked) checkedYesBy[at] = true;
          } else if (yes) {
            secondaryYesBy[at] = true;
          }
        }
      case 'prerequisite':
        if (yes && checked) confirmed.add(variant);
      case 'limits':
        if (holds) {
          (obstacles[variant] ??= []).add(
            link.note ?? solution.prerequisites.first,
          );
        }
      case 'risk':
        if (holds) {
          (risks[variant] ??= []).add(link.note ?? solution.risks.first);
        }
      case 'context':
        if (holds) notes.addAll([?link.note]);
    }
  }

  final relevant =
      activated ||
      support.entries.any((e) => e.value > 0 && !excluded.contains(e.key));
  if (!relevant) return const [];

  final variants = [
    for (final variant in solution.variants)
      if (!excluded.contains(variant.id) && (support[variant.id] ?? 0) > 0)
        variant,
  ];
  final entries = [
    if (variants.isEmpty) CoreSolution(solution, null),
    for (final variant in variants) CoreSolution(solution, variant),
  ];
  for (final entry in entries) {
    final v = entry.variant?.id;
    final keys = [null, ?v];
    entry.score = ground + keys.fold(0, (sum, k) => sum + (support[k] ?? 0));
    entry.primarySupported = keys.any((k) => primaryPositive[k] ?? false);
    entry.primaryConfirmed = keys.any((k) => primaryYesBy[k] ?? false);
    final secondaryYes = keys.any((k) => secondaryYesBy[k] ?? false);
    entry.situational = entry.primarySupported && !entry.primaryConfirmed;
    final checkedYes = keys.any((k) => checkedYesBy[k] ?? false);
    entry.prerequisiteConfirmed = keys.any(confirmed.contains);
    for (final k in keys) {
      entry.risks.addAll(risks[k] ?? const []);
      entry.obstacles.addAll(obstacles[k] ?? const []);
    }
    entry.obstacle = entry.obstacles.isNotEmpty;
    if (entry.risks.isNotEmpty) entry.score -= riskPenalty;
    entry.notes.addAll(notes);
    entry.because
      ..addAll(groundBecause)
      ..addAll([for (final k in keys) ...?because[k]]);
    entry.level =
        checkedYes &&
            entry.prerequisiteConfirmed &&
            entry.risks.isEmpty &&
            !entry.obstacle
        ? CoreLevel.recommended
        : entry.primarySupported || secondaryYes || groundCount >= 2
        ? CoreLevel.supported
        : CoreLevel.suggestion;
  }
  return entries;
}
