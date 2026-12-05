/// Systematic observation windows (step 3c, requirement 15). Selective
/// observation has no denominator, so it shows only counts and times. In a
/// window the analyst registers *every* situation of a phase as one of a
/// few chosen alternatives (e.g. their build-up: short / long) for a set
/// number of minutes. Within a window that has ended, the share of each
/// alternative may be shown as a percentage. Windows before and after an
/// adjustment are compared, as a correlation, never as proof of cause.
///
/// A window is a `window` registration (status open → closed) with the
/// alternatives and their labels in its detail. The situations are ordinary
/// observations, counted by phase, key and match time, so nothing is
/// registered twice and the patterns still see them.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';

abstract final class WindowStatus {
  static const open = 'open';
  static const closed = 'closed';
}

/// How long a window may be, in minutes, and how many alternatives.
const windowMinuteChoices = [5, 10, 15];
const windowMinAlternatives = 2, windowMaxAlternatives = 4;

/// Fewer situations than this in a window: the share is uncertain.
const windowFewSituations = 6;

/// One window as the views read it.
class ObservationWindow {
  const ObservationWindow(this.item);
  final AnalysisItem item;

  String get id => item.id;
  String get phase => item.phase ?? '';
  int? get period => item.period;

  /// The alternatives (observation keys), in the order chosen.
  List<String> get keys => [
    for (final key in item.detail['keys'] as List? ?? const [])
      if (key is String) key,
  ];

  /// An alternative's label as it was when the window was opened.
  String label(String key, {required bool swedish}) {
    final labels = item.detail['labels'];
    final label = labels is Map ? labels[key] : null;
    if (label is Map) {
      return '${label[swedish ? 'sv' : 'en'] ?? label['sv'] ?? key}';
    }
    return key;
  }

  int get plannedMinutes =>
      (item.detail['minutes'] as num?)?.toInt() ?? windowMinuteChoices[1];

  /// Match time the window began.
  int get startSeconds => item.elapsedSeconds ?? 0;
  String? get startMinute => item.displayMinute;

  /// Where it ended: when closed by hand, else when its time ran out.
  int get endSeconds =>
      (item.detail['ended_seconds'] as num?)?.toInt() ??
      startSeconds + plannedMinutes * 60;
  String? get endMinute => item.detail['ended_minute'] as String?;

  /// The adjustment it was opened to follow up, if any.
  String? get adjustmentId => item.detail['adjustment_id'] as String?;

  bool get closedByHand => item.status == WindowStatus.closed;

  /// Ended: closed by hand, or its time has run out at [nowSeconds].
  bool closedAt(int? nowSeconds) =>
      closedByHand || (nowSeconds != null && nowSeconds >= endSeconds);

  /// Seconds left at [nowSeconds]; zero once it has ended.
  int secondsLeft(int? nowSeconds) => closedAt(nowSeconds)
      ? 0
      : (endSeconds - (nowSeconds ?? startSeconds)).clamp(0, 1 << 30);

  /// Whether [other] counts the same thing (same phase, an alternative in
  /// common), so that the two can be compared.
  bool comparableWith(ObservationWindow other) =>
      other.phase == phase && other.keys.any(keys.contains);
}

/// Every window not voided, in match order.
List<ObservationWindow> windowsOf(MatchAnalysis analysis) => [
  for (final item in analysis.timeline)
    if (item.isActive && item.kind == AnalysisKind.window)
      ObservationWindow(item),
];

/// The windows still running at [nowSeconds].
List<ObservationWindow> openWindows(MatchAnalysis analysis, int? nowSeconds) =>
    [
      for (final window in windowsOf(analysis))
        if (!window.closedAt(nowSeconds)) window,
    ];

/// What a window counted.
class WindowResult {
  const WindowResult({
    required this.window,
    required this.counts,
    required this.closed,
  });
  final ObservationWindow window;

  /// Situations per alternative, in the window's order.
  final Map<String, int> counts;

  /// The window has ended: only then is a share shown.
  final bool closed;

  /// Every situation registered: the denominator.
  int get total => counts.values.fold(0, (sum, count) => sum + count);

  /// The share of [key] in whole percent; null while the window runs or
  /// when nothing was registered.
  int? percent(String key) {
    if (!closed || total == 0) return null;
    return ((counts[key] ?? 0) * 100 / total).round();
  }

  bool get uncertain => total < windowFewSituations;
}

/// Counts the observations of [window]'s alternatives in its phase, from
/// its start up to its end (or [nowSeconds] while it runs).
WindowResult windowResult(
  MatchAnalysis analysis,
  ObservationWindow window, {
  int? nowSeconds,
}) {
  final closed = window.closedAt(nowSeconds);
  final keys = window.keys;
  final counts = {for (final key in keys) key: 0};
  final start = window.startSeconds;
  final end = window.endSeconds;
  for (final item in analysis.items.values) {
    if (!item.isActive || item.kind != AnalysisKind.observation) continue;
    if (item.phase != window.phase) continue;
    final key = item.definitionKey;
    final at = item.elapsedSeconds;
    if (key == null || at == null || !counts.containsKey(key)) continue;
    // Closed by hand: up to and including that second (the last tap may
    // share it); else up to the planned end.
    if (at < start || at > end || (at == end && !window.closedByHand)) {
      continue;
    }
    counts[key] = counts[key]! + 1;
  }
  return WindowResult(window: window, counts: counts, closed: closed);
}

/// A new window over [keys] in [phase], from [time], for [minutes].
AnalysisItem windowItem({
  required String id,
  required String phase,
  required AnalysisLabel phaseLabel,
  required Map<String, AnalysisLabel> alternatives,
  required int minutes,
  required AnalysisTime time,
  required DateTime now,
  String? adjustmentId,
}) => AnalysisItem(
  id: id,
  kind: AnalysisKind.window,
  phase: phase,
  definitionKey: 'window:$phase',
  definitionSnapshot: {
    'sv': 'Systematiskt fönster: ${phaseLabel.sv}',
    'en': 'Systematic window: ${phaseLabel.en}',
  },
  period: time.period,
  elapsedSeconds: time.elapsedSeconds,
  displayMinute: time.displayMinute,
  clockSource: time.clockSource,
  recordedAt: now.toUtc(),
  detail: {
    'keys': alternatives.keys.toList(),
    'labels': {
      for (final entry in alternatives.entries)
        entry.key: {'sv': entry.value.sv, 'en': entry.value.en},
    },
    'minutes': minutes,
    'adjustment_id': ?adjustmentId,
  },
  relatedIds: [?adjustmentId],
  status: WindowStatus.open,
  pending: true,
);

/// The change that ends [window] by hand at [time] (never later than its
/// planned end).
Map<String, dynamic> closeWindowChanges(
  ObservationWindow window,
  AnalysisTime time,
) {
  final planned = window.startSeconds + window.plannedMinutes * 60;
  final at = (time.elapsedSeconds ?? planned).clamp(
    window.startSeconds,
    planned,
  );
  return {
    'status': WindowStatus.closed,
    'detail': {
      ...window.item.detail,
      'ended_seconds': at,
      if (at < planned && time.displayMinute != null)
        'ended_minute': time.displayMinute,
    },
  };
}

/// The window before an adjustment and the one after it, counting the same
/// thing. Both have ended; the shares are a correlation, not a cause.
class WindowComparison {
  const WindowComparison({required this.before, required this.after});
  final WindowResult before, after;

  /// The alternatives both counted.
  List<String> get keys => [
    for (final key in after.window.keys)
      if (before.window.keys.contains(key)) key,
  ];

  /// After minus before, in percentage points.
  int? change(String key) {
    final a = before.percent(key), b = after.percent(key);
    return a == null || b == null ? null : b - a;
  }

  bool get uncertain => before.uncertain || after.uncertain;
}

/// Compares the last ended window before [adjustment] began with the first
/// ended window after it that counts the same (one opened for it first).
/// Null without such a pair.
WindowComparison? compareWindows(
  MatchAnalysis analysis,
  AdjustmentView adjustment, {
  int? nowSeconds,
}) {
  final start = adjustment.startedSeconds;
  if (start == null) return null;
  final windows = windowsOf(analysis);
  final after = [
    ...windows.where((w) => w.adjustmentId == adjustment.item.id),
    ...windows.where(
      (w) => w.adjustmentId != adjustment.item.id && w.startSeconds >= start,
    ),
  ].where((w) => w.closedAt(nowSeconds) && w.startSeconds >= start);
  for (final later in after) {
    final earlier = windows.reversed
        .where(
          (w) =>
              w.id != later.id &&
              w.endSeconds <= start &&
              w.closedAt(nowSeconds) &&
              w.comparableWith(later),
        )
        .firstOrNull;
    if (earlier == null) continue;
    return WindowComparison(
      before: windowResult(analysis, earlier, nowSeconds: nowSeconds),
      after: windowResult(analysis, later, nowSeconds: nowSeconds),
    );
  }
  return null;
}

/// "12'–21'": the match minutes a window covers (to its planned end while
/// it runs).
String windowSpan(ObservationWindow window, {required bool swedish}) {
  final from = window.startMinute ?? '${window.startSeconds ~/ 60 + 1}';
  final to =
      window.endMinute ??
      '${(window.endSeconds - 1).clamp(0, 1 << 30) ~/ 60 + 1}';
  return "$from'–$to'";
}

/// "Kort 4 (67 %) · Lång 2 (33 %) · 6 situationer": a window's result in
/// one line.
String windowResultLine(WindowResult result, {required bool swedish}) {
  final parts = [
    for (final key in result.window.keys)
      [
        result.window.label(key, swedish: swedish),
        '${result.counts[key] ?? 0}',
        if (result.percent(key) case final percent?) '($percent %)',
      ].join(' '),
  ];
  final n = result.total;
  parts.add(
    swedish
        ? '$n ${n == 1 ? 'situation' : 'situationer'}'
        : '$n ${n == 1 ? 'situation' : 'situations'}',
  );
  if (result.closed && result.uncertain && n > 0) {
    parts.add(
      swedish ? 'få situationer, osäkert' : 'few situations, uncertain',
    );
  }
  return parts.join(' · ');
}

/// The comparison in one line, with what it does not show.
String windowComparisonLine(
  WindowComparison comparison, {
  required bool swedish,
}) {
  final parts = [
    for (final key in comparison.keys)
      '${comparison.after.window.label(key, swedish: swedish)}: '
          '${comparison.before.percent(key) ?? 0} % → '
          '${comparison.after.percent(key) ?? 0} %',
  ];
  parts.add(
    swedish
        ? '${comparison.before.total} mot ${comparison.after.total} situationer'
        : '${comparison.before.total} vs ${comparison.after.total} situations',
  );
  if (comparison.uncertain) parts.add(swedish ? 'osäkert' : 'uncertain');
  parts.add(
    swedish ? 'samband, inte bevisad orsak' : 'correlation, not proven cause',
  );
  return parts.join(' · ');
}
