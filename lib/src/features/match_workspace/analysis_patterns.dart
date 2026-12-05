/// The pattern engine for tactical live analysis (step 2a): rule-based and
/// local, so it works offline. It finds repeated observations and related
/// ones seen together, says how often and when, and keeps the leaders'
/// verdicts (confirmed, dismissed, no longer current) as `pattern_review`
/// registrations. A pattern is an automatically found connection, never a
/// verified fact: only a leader's confirmation makes it one.
///
/// Counts and times only: selective observation (the default) has no
/// denominator, so no percentages are shown here.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';

/// How many registrations make a possible repetition and a possible
/// pattern. Initial heuristics, not statistics; the team may change them
/// in its profile (`pattern_thresholds`).
class PatternThresholds {
  const PatternThresholds({this.possible = 2, this.pattern = 3});

  factory PatternThresholds.fromProfile(Map<String, dynamic> profile) {
    final json = profile['pattern_thresholds'];
    if (json is! Map) return const PatternThresholds();
    final possible = (json['possible'] as num?)?.toInt() ?? 2;
    final pattern = (json['pattern'] as num?)?.toInt() ?? 3;
    final safePossible = possible.clamp(2, 20);
    return PatternThresholds(
      possible: safePossible,
      pattern: pattern.clamp(safePossible, 30),
    );
  }

  final int possible, pattern;
}

/// How strong a finding is.
enum PatternLevel {
  /// Seen once.
  single,

  /// Seen [PatternThresholds.possible] times: may be recurring.
  possible,

  /// Seen [PatternThresholds.pattern] times or more: worth verifying.
  pattern,
}

/// Related observations that together say more than each alone. The
/// general set; a team's own come with its profile later.
class PatternCombination {
  const PatternCombination(this.key, this.label, this.triggers);

  /// Stable, e.g. `combo:press_two_man`.
  final String key;
  final AnalysisLabel label;

  /// Observation keys that must all have been seen.
  final List<String> triggers;
}

const generalCombinations = [
  PatternCombination(
    'combo:press_two_man',
    AnalysisLabel(
      'Två i första presslinjen och manorienterad press',
      'Two in the first pressing line and a man-oriented press',
    ),
    ['opp_press.first_line_two', 'opp_press.man_oriented'],
  ),
  PatternCombination(
    'combo:press_gaps',
    AnalysisLabel(
      'Aggressiv press med stora avstånd mellan presslinjerna',
      'Aggressive press with big gaps between the lines',
    ),
    ['opp_press.aggressive', 'opp_press.gaps_between_lines'],
  ),
  PatternCombination(
    'combo:high_line_slow_shift',
    AnalysisLabel(
      'Hög backlinje och långsam överflyttning',
      'High line and a slow shift',
    ),
    ['opp_defence.high_line', 'opp_defence.slow_shift'],
  ),
  PatternCombination(
    'combo:over_shift_far_side',
    AnalysisLabel(
      'Överflyttar mot bollsidan och lämnar bortre ytan',
      'Over-shifts to the ball and leaves the far side',
    ),
    ['opp_defence.over_shift', 'opp_defence.weak_far_side'],
  ),
  PatternCombination(
    'combo:long_to_striker',
    AnalysisLabel(
      'Långt uppspel mot central anfallare',
      'Long build-up to the centre-forward',
    ),
    ['opp_attack.long_build_up', 'opp_attack.seeks_striker'],
  ),
  PatternCombination(
    'combo:high_backs_weak_rest',
    AnalysisLabel(
      'Höga ytterbackar och svagt restförsvar i ytterzonerna',
      'High full-backs and a weak rest defence out wide',
    ),
    ['after_our_win.high_full_backs', 'after_our_win.weak_wide_rest'],
  ),
  PatternCombination(
    'combo:counter_direct',
    AnalysisLabel(
      'Kontrar direkt framåt med ytterforwards i djupled',
      'Counters straight forward with wingers running in behind',
    ),
    [
      'after_our_loss.first_pass_forward',
      'after_our_loss.wingers_run_in_behind',
    ],
  ),
];

/// A leader's verdict on a pattern.
abstract final class PatternVerdict {
  static const confirmed = 'confirmed';
  static const dismissed = 'dismissed';
  static const outdated = 'outdated';
}

/// What the engine found: one repeated observation, or one combination.
class DetectedPattern {
  const DetectedPattern({
    required this.key,
    required this.label,
    required this.phase,
    required this.level,
    required this.count,
    required this.recentCount,
    required this.minutes,
    required this.byPeriod,
    required this.observationIds,
    required this.highPriority,
    required this.combination,
    this.verdict,
    this.verdictItem,
    this.newSinceVerdict = 0,
  });

  /// `repeat:<observation key>` or a combination's key: what a
  /// `pattern_review` refers to.
  final String key;
  final AnalysisLabel label;
  final String? phase;
  final PatternLevel level;

  /// Observations behind it, and how many in the recent window.
  final int count, recentCount;

  /// "12'", "45+1'" … in match order: when it was seen.
  final List<String> minutes;

  /// Period → count, to see a change between periods.
  final Map<int, int> byPeriod;
  final List<String> observationIds;

  /// One of them was marked high priority: shown at once, whatever the
  /// count.
  final bool highPriority;
  final bool combination;

  /// The latest leader verdict, and the registration holding it.
  final String? verdict;
  final AnalysisItem? verdictItem;

  /// Observations made after the verdict: a dismissed pattern that keeps
  /// happening comes back.
  final int newSinceVerdict;

  /// Shown among the current patterns: not dismissed or outdated, unless
  /// it has happened again since.
  bool get open =>
      verdict == null ||
      verdict == PatternVerdict.confirmed ||
      newSinceVerdict > 0;

  /// Worth a leader's look now: a pattern or a priority not yet judged.
  bool get needsReview =>
      (level == PatternLevel.pattern || highPriority) &&
      (verdict == null || newSinceVerdict > 0);
}

/// Runs the rules over [analysis] at match time [nowSeconds] (for the
/// recent window; null = the last registration's time).
List<DetectedPattern> detectPatterns(
  MatchAnalysis analysis, {
  int? nowSeconds,
  int recentMinutes = 15,
  PatternThresholds? thresholds,
  List<PatternCombination> combinations = generalCombinations,
}) {
  final limits = thresholds ?? PatternThresholds.fromProfile(analysis.profile);
  final observations = [
    for (final item in analysis.timeline)
      if (item.isActive &&
          item.kind == AnalysisKind.observation &&
          item.definitionKey != null)
        item,
  ];
  final reviews = <String, AnalysisItem>{};
  for (final item in analysis.timeline) {
    if (!item.isActive || item.kind != AnalysisKind.patternReview) continue;
    final key = item.definitionKey;
    if (key == null) continue;
    final previous = reviews[key];
    if (previous == null || item.recordedAt.isAfter(previous.recordedAt)) {
      reviews[key] = item;
    }
  }
  final now =
      nowSeconds ??
      observations.fold<int>(
        0,
        (latest, item) => (item.elapsedSeconds ?? 0) > latest
            ? item.elapsedSeconds ?? 0
            : latest,
      );
  final recentFrom = now - recentMinutes * 60;

  PatternLevel levelOf(int count) => count >= limits.pattern
      ? PatternLevel.pattern
      : count >= limits.possible
      ? PatternLevel.possible
      : PatternLevel.single;

  DetectedPattern build({
    required String key,
    required AnalysisLabel label,
    required String? phase,
    required List<AnalysisItem> items,
    required bool combination,
    PatternLevel? level,
  }) {
    final review = reviews[key];
    final reviewedCount = (review?.detail['count'] as num?)?.toInt();
    final byPeriod = <int, int>{};
    for (final item in items) {
      final period = item.period ?? 0;
      byPeriod[period] = (byPeriod[period] ?? 0) + 1;
    }
    return DetectedPattern(
      key: key,
      label: label,
      phase: phase,
      level: level ?? levelOf(items.length),
      count: items.length,
      recentCount: items
          .where((item) => (item.elapsedSeconds ?? -1) >= recentFrom)
          .length,
      minutes: [
        for (final item in items)
          if (item.displayMinute != null) "${item.displayMinute}'",
      ],
      byPeriod: byPeriod,
      observationIds: [for (final item in items) item.id],
      highPriority: items.any((item) => item.detail['priority'] == 'high'),
      combination: combination,
      verdict: review?.status,
      verdictItem: review,
      newSinceVerdict: review == null
          ? 0
          : reviewedCount != null
          ? (items.length - reviewedCount).clamp(0, items.length)
          : items
                .where((item) => item.recordedAt.isAfter(review.recordedAt))
                .length,
    );
  }

  final byKey = <String, List<AnalysisItem>>{};
  for (final item in observations) {
    byKey.putIfAbsent(item.definitionKey!, () => []).add(item);
  }
  final found = <DetectedPattern>[
    for (final entry in byKey.entries)
      build(
        key: 'repeat:${entry.key}',
        label: _labelOf(entry.value.last),
        phase: entry.value.last.phase,
        items: entry.value,
        combination: false,
      ),
  ];
  for (final combination in combinations) {
    if (!combination.triggers.every(byKey.containsKey)) continue;
    final items = [
      for (final trigger in combination.triggers) ...byKey[trigger]!,
    ]..sort((a, b) => (a.elapsedSeconds ?? 0).compareTo(b.elapsedSeconds ?? 0));
    final weakest = combination.triggers
        .map((trigger) => byKey[trigger]!.length)
        .reduce((a, b) => a < b ? a : b);
    found.add(
      build(
        key: combination.key,
        label: combination.label,
        phase: items.last.phase,
        items: items,
        combination: true,
        // As strong as its least seen part.
        level: levelOf(weakest),
      ),
    );
  }
  found.sort(_byWeight);
  return found;
}

AnalysisLabel _labelOf(AnalysisItem item) =>
    AnalysisLabel(item.label(swedish: true), item.label(swedish: false));

/// Needing a look first, then priority, level, how recent, count.
int _byWeight(DetectedPattern a, DetectedPattern b) {
  int score(DetectedPattern p) =>
      (p.needsReview ? 1000 : 0) +
      (p.highPriority ? 500 : 0) +
      p.level.index * 100 +
      p.recentCount * 10 +
      p.count;
  return score(b).compareTo(score(a));
}

/// The registration a verdict is saved as: the pattern's key, the verdict
/// and the count it was given at, so new observations can reopen it.
AnalysisItem patternReviewItem({
  required String id,
  required DetectedPattern pattern,
  required String verdict,
  required AnalysisTime time,
  required DateTime now,
}) => AnalysisItem(
  id: id,
  kind: AnalysisKind.patternReview,
  phase: pattern.phase,
  definitionKey: pattern.key,
  definitionSnapshot: {
    'sv': pattern.label.sv,
    'en': pattern.label.en,
    'source': pattern.combination ? 'combination' : 'repeat',
  },
  period: time.period,
  elapsedSeconds: time.elapsedSeconds,
  displayMinute: time.displayMinute,
  clockSource: time.clockSource,
  recordedAt: now.toUtc(),
  detail: {'count': pattern.count},
  relatedIds: pattern.observationIds.length > 20
      ? pattern.observationIds.sublist(pattern.observationIds.length - 20)
      : pattern.observationIds,
  status: verdict,
  pending: true,
);

/// The phase label of a pattern, for grouping.
AnalysisLabel? patternPhaseLabel(String? phase) {
  for (final item in analysisPhases) {
    if (item.key == phase) return item.label;
  }
  return null;
}
