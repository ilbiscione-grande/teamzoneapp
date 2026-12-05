/// The tactical review after the match (step 3b): what the live analysis
/// adds up to once the match is played. The periods side by side, the
/// opponent's structures over time, the half-time messages, the
/// adjustments with their evaluations, and the head coach's conclusions,
/// saved as a `summary` registration (which needs match.plan, as the
/// backend checks). Worked out locally from the registrations; the same
/// sections make the A4 PDF.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_summary.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_windows.dart';

/// One observation (or phase) counted per period.
class PeriodRow {
  const PeriodRow({
    required this.key,
    required this.label,
    required this.phase,
    required this.counts,
  });

  /// The observation's definition key, or the phase's key.
  final String key;
  final AnalysisLabel label;
  final String? phase;

  /// One count per period, first period first.
  final List<int> counts;

  int get total => counts.fold(0, (sum, count) => sum + count);

  /// Last period minus first: more (+) or fewer (−) as the match went on.
  int get change => counts.length < 2 ? 0 : counts.last - counts.first;
}

/// The periods side by side.
class PeriodComparison {
  const PeriodComparison({
    required this.periods,
    required this.observations,
    required this.adjustments,
    required this.phases,
    required this.rows,
    required this.withoutPeriod,
  });

  final int periods;

  /// Active observations and adjustments per period.
  final List<int> observations, adjustments;

  /// Observations per phase, phases in the bank's order.
  final List<PeriodRow> phases;

  /// The observations made most often, most first.
  final List<PeriodRow> rows;

  /// Observations without a period (filled in without one): counted in no
  /// column.
  final int withoutPeriod;

  bool get isEmpty =>
      observations.every((count) => count == 0) &&
      adjustments.every((count) => count == 0);
}

/// Counts [analysis]'s observations and adjustments per period. Periods past
/// [periods] (extra time) get columns of their own.
PeriodComparison comparePeriods(
  MatchAnalysis analysis, {
  required int periods,
  int limit = 8,
}) {
  var columns = periods < 1 ? 1 : periods;
  for (final item in analysis.items.values) {
    final period = item.period;
    if (item.isActive && period != null && period > columns) columns = period;
  }
  final observations = List.filled(columns, 0);
  final adjustments = List.filled(columns, 0);
  final byKey = <String, List<int>>{};
  final byPhase = <String, List<int>>{};
  final labels = <String, AnalysisLabel>{};
  final phaseOf = <String, String?>{};
  var withoutPeriod = 0;
  for (final item in analysis.timeline) {
    if (!item.isActive) continue;
    final period = item.period;
    final index = period == null || period < 1 ? null : period - 1;
    if (item.kind == AnalysisKind.adjustment) {
      if (index != null) adjustments[index]++;
      continue;
    }
    if (item.kind != AnalysisKind.observation) continue;
    if (index == null) {
      withoutPeriod++;
      continue;
    }
    observations[index]++;
    final key = item.definitionKey ?? item.id;
    byKey.putIfAbsent(key, () => List.filled(columns, 0))[index]++;
    labels[key] = AnalysisLabel(
      item.label(swedish: true),
      item.label(swedish: false),
    );
    phaseOf[key] = item.phase;
    if (item.phase case final phase?) {
      byPhase.putIfAbsent(phase, () => List.filled(columns, 0))[index]++;
    }
  }
  final rows = [
    for (final entry in byKey.entries)
      PeriodRow(
        key: entry.key,
        label: labels[entry.key]!,
        phase: phaseOf[entry.key],
        counts: entry.value,
      ),
  ]..sort((a, b) => b.total.compareTo(a.total));
  return PeriodComparison(
    periods: columns,
    observations: observations,
    adjustments: adjustments,
    phases: [
      for (final phase in analysisPhases)
        if (byPhase[phase.key] case final counts?)
          PeriodRow(
            key: phase.key,
            label: phase.label,
            phase: phase.key,
            counts: counts,
          ),
    ],
    rows: rows.take(limit).toList(),
    withoutPeriod: withoutPeriod,
  );
}

/// One structure the opponent was seen in, and until when.
class StructureStep {
  const StructureStep({
    required this.item,
    required this.formation,
    required this.current,
  });
  final AnalysisItem item;
  final String formation;

  /// Still in force at the end (not replaced by a later one).
  final bool current;

  int? get period => item.period;
  String? get minute => item.displayMinute;
}

/// The opponent's structures over the match, per structure phase in the
/// bank's order, oldest first.
Map<String, List<StructureStep>> structureTimeline(MatchAnalysis analysis) {
  final byPhase = <String, List<StructureStep>>{};
  for (final item in analysis.timeline) {
    if (!item.isActive || item.kind != AnalysisKind.structure) continue;
    byPhase
        .putIfAbsent(item.phase ?? '', () => [])
        .add(
          StructureStep(
            item: item,
            formation:
                '${item.detail['formation'] ?? item.label(swedish: true)}',
            current: item.status != 'replaced',
          ),
        );
  }
  final order = [
    for (final phase in [...analysisStructurePhases, ...analysisPhases])
      phase.key,
  ];
  int rank(String key) {
    final at = order.indexOf(key);
    return at < 0 ? order.length : at;
  }

  return Map.fromEntries(
    byPhase.entries.toList()
      ..sort((a, b) => rank(a.key).compareTo(rank(b.key))),
  );
}

/// The head coach's conclusions after the match.
abstract final class ReviewConclusion {
  static const worked = 'worked';
  static const develop = 'develop';
  static const train = 'train';
  static const all = [worked, develop, train];

  static const labels = {
    worked: AnalysisLabel('Det här fungerade', 'What worked'),
    develop: AnalysisLabel('Det här utvecklar vi', 'What we develop'),
    train: AnalysisLabel('Till träningen', 'For training'),
  };

  /// The registration key: one review per match.
  static const key = 'summary:match';
  static const title = AnalysisLabel('Efteranalys', 'Post-match review');
  static const maxLength = 500;
}

/// The latest active summary saved under [key].
AnalysisItem? savedSummaryByKey(MatchAnalysis analysis, String key) {
  AnalysisItem? found;
  for (final item in analysis.items.values) {
    if (!item.isActive ||
        item.kind != AnalysisKind.summary ||
        item.definitionKey != key) {
      continue;
    }
    if (found == null || item.recordedAt.isAfter(found.recordedAt)) {
      found = item;
    }
  }
  return found;
}

/// The saved conclusions, if any.
AnalysisItem? savedReview(MatchAnalysis analysis) =>
    savedSummaryByKey(analysis, ReviewConclusion.key);

/// The messages saved during the match (half-time, after a period), in
/// period order; the review itself is not one of them.
List<AnalysisItem> periodSummaries(MatchAnalysis analysis) {
  final found = <String, AnalysisItem>{};
  for (final item in analysis.items.values) {
    final key = item.definitionKey;
    if (!item.isActive ||
        item.kind != AnalysisKind.summary ||
        key == null ||
        key == ReviewConclusion.key) {
      continue;
    }
    final old = found[key];
    if (old == null || item.recordedAt.isAfter(old.recordedAt)) {
      found[key] = item;
    }
  }
  int order(AnalysisItem item) => item.definitionKey == 'summary:so_far'
      ? 1000
      : int.tryParse(item.definitionKey!.split('_').last) ?? 999;
  return found.values.toList()..sort((a, b) => order(a).compareTo(order(b)));
}

/// The detail the conclusions are saved with.
Map<String, dynamic> reviewDetail(
  Map<String, String> conclusions, {
  int? observationCount,
}) => {
  for (final key in ReviewConclusion.all)
    if ((conclusions[key] ?? '').trim() case final text when text.isNotEmpty)
      key: text.length > ReviewConclusion.maxLength
          ? text.substring(0, ReviewConclusion.maxLength)
          : text,
  'match': true,
  'observations': ?observationCount,
};

/// A new review.
AnalysisItem reviewItem({
  required String id,
  required Map<String, String> conclusions,
  required AnalysisTime time,
  required DateTime now,
  int? observationCount,
}) => AnalysisItem(
  id: id,
  kind: AnalysisKind.summary,
  definitionKey: ReviewConclusion.key,
  definitionSnapshot: const {'sv': 'Efteranalys', 'en': 'Post-match review'},
  period: time.period,
  elapsedSeconds: time.elapsedSeconds,
  displayMinute: time.displayMinute,
  clockSource: time.clockSource,
  recordedAt: now.toUtc(),
  detail: reviewDetail(conclusions, observationCount: observationCount),
  pending: true,
);

/// Texts the head coach may pick for each conclusion, best first: from the
/// whole match's digest and the messages given during it. Only
/// suggestions; nothing is chosen until the head coach does.
Map<String, List<String>> suggestConclusions(
  MatchDigest digest,
  List<AnalysisItem> periodMessages, {
  required bool swedish,
}) {
  final worked = <String>[], develop = <String>[], train = <String>[];
  for (final view in digest.adjustments) {
    switch (view.latest?.status) {
      case EvaluationResult.working:
        worked.add(view.instruction);
      case EvaluationResult.partly || EvaluationResult.notWorking:
        develop.add(view.instruction);
    }
  }
  for (final item in periodMessages) {
    worked.add('${item.detail[SummaryMessage.keep] ?? ''}');
    develop.add('${item.detail[SummaryMessage.fix] ?? ''}');
  }
  for (final s in digest.threats) {
    develop.add(s.response.action.of(swedish: swedish));
  }
  for (final p in digest.behaviours) {
    if (p.verdict == PatternVerdict.dismissed) continue;
    train.add(
      swedish
          ? '${p.label.sv} (${p.count} ggr)'
          : '${p.label.en} (${p.count} times)',
    );
  }
  for (final s in digest.opportunities) {
    train.add(s.response.name.of(swedish: swedish));
  }
  List<String> unique(List<String> list) {
    final seen = <String>{};
    return [
      for (final text in list.map((text) => text.trim()))
        if (text.isNotEmpty && seen.add(text.toLowerCase())) text,
    ].take(4).toList();
  }

  return {
    ReviewConclusion.worked: unique(worked),
    ReviewConclusion.develop: unique(develop),
    ReviewConclusion.train: unique(train),
  };
}

/// One part of the printed review: a heading, maybe a table, and lines.
class ReviewSection {
  const ReviewSection(
    this.title, {
    this.headers = const [],
    this.rows = const [],
    this.lines = const [],
  });
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> lines;
}

/// "1:a halvlek", "Period 3" …: a period's column heading.
String periodHeading(int period, int periods, {required bool swedish}) {
  if (periods == 2 && period <= 2) {
    return swedish
        ? '${period == 1 ? '1:a' : '2:a'} halvlek'
        : '${period == 1 ? '1st' : '2nd'} half';
  }
  return 'Period $period';
}

String _phaseLabel(String key, {required bool swedish}) {
  for (final phase in [...analysisStructurePhases, ...analysisPhases]) {
    if (phase.key == key) return phase.label.of(swedish: swedish);
  }
  return key.isEmpty ? (swedish ? 'Utan skede' : 'No phase') : key;
}

/// The review as sections, in the order the page and the PDF show them.
List<ReviewSection> reviewSections(
  MatchAnalysis analysis, {
  required int periods,
  required bool swedish,
  int? nowSeconds,
}) {
  String t(String sv, String en) => swedish ? sv : en;
  final comparison = comparePeriods(analysis, periods: periods);
  final headings = [
    for (var p = 1; p <= comparison.periods; p++)
      periodHeading(p, comparison.periods, swedish: swedish),
  ];
  final sections = <ReviewSection>[];
  if (!comparison.isEmpty) {
    sections.add(
      ReviewSection(
        t('Perioderna jämförda', 'The periods compared'),
        headers: [t('Registrerat', 'Registered'), ...headings],
        rows: [
          [
            t('Observationer', 'Observations'),
            for (final count in comparison.observations) '$count',
          ],
          [
            t('Justeringar', 'Adjustments'),
            for (final count in comparison.adjustments) '$count',
          ],
          for (final row in comparison.phases)
            [row.label.of(swedish: swedish), for (final c in row.counts) '$c'],
          for (final row in comparison.rows)
            [
              '  ${row.label.of(swedish: swedish)}',
              for (final c in row.counts) '$c',
            ],
        ],
        lines: [
          if (comparison.withoutPeriod > 0)
            t(
              '${comparison.withoutPeriod} observationer saknar period och '
                  'räknas inte här.',
              '${comparison.withoutPeriod} observations have no period and '
                  'are not counted here.',
            ),
        ],
      ),
    );
  }
  final windows = windowsOf(analysis);
  if (windows.isNotEmpty) {
    sections.add(
      ReviewSection(
        t('Systematiska fönster', 'Systematic windows'),
        lines: [
          for (final window in windows)
            '${_phaseLabel(window.phase, swedish: swedish)} '
                '${windowSpan(window, swedish: swedish)}: '
                '${windowResultLine(windowResult(analysis, window, nowSeconds: nowSeconds), swedish: swedish)}',
          for (final view in adjustmentsOf(analysis))
            if (compareWindows(analysis, view, nowSeconds: nowSeconds)
                case final comparison?)
              '${view.instruction} – '
                  '${windowComparisonLine(comparison, swedish: swedish)}',
        ],
      ),
    );
  }
  final timeline = structureTimeline(analysis);
  if (timeline.isNotEmpty) {
    sections.add(
      ReviewSection(
        t('Motståndarens struktur över matchen', "The opponent's structure"),
        lines: [
          for (final entry in timeline.entries)
            '${_phaseLabel(entry.key, swedish: swedish)}: ${[
              for (final step in entry.value) [step.formation, if (step.minute != null) "${t('från', 'from')} ${step.minute}'"].join(' '),
            ].join(' → ')}',
        ],
      ),
    );
  }
  final messages = periodSummaries(analysis);
  if (messages.isNotEmpty) {
    sections.add(
      ReviewSection(
        t('Budskap under matchen', 'Messages during the match'),
        lines: [
          for (final item in messages)
            for (final key in SummaryMessage.all)
              if ('${item.detail[key] ?? ''}'.trim() case final text
                  when text.isNotEmpty)
                '${item.label(swedish: swedish)} – '
                    '${SummaryMessage.labels[key]!.of(swedish: swedish)}: $text',
        ],
      ),
    );
  }
  final adjustments = adjustmentsOf(analysis);
  if (adjustments.isNotEmpty) {
    sections.add(
      ReviewSection(
        t('Justeringar och utvärdering', 'Adjustments and evaluation'),
        headers: [
          t('Minut', 'Minute'),
          t('Instruktion', 'Instruction'),
          t('Status', 'Status'),
          t('Utvärdering', 'Evaluation'),
        ],
        rows: [
          for (final view in adjustments)
            [
              view.startedMinute == null ? '' : "${view.startedMinute}'",
              view.instruction,
              AdjustmentStatus.labels[view.status]?.of(swedish: swedish) ??
                  view.status,
              if (view.latest case final latest?)
                EvaluationResult.labels[latest.status]?.of(swedish: swedish) ??
                    ''
              else
                '',
            ],
        ],
      ),
    );
  }
  final review = savedReview(analysis);
  if (review != null) {
    sections.add(
      ReviewSection(
        t('Slutsatser', 'Conclusions'),
        lines: [
          for (final key in ReviewConclusion.all)
            if ('${review.detail[key] ?? ''}'.trim() case final text
                when text.isNotEmpty)
              '${ReviewConclusion.labels[key]!.of(swedish: swedish)}: $text',
        ],
      ),
    );
  }
  return sections;
}
