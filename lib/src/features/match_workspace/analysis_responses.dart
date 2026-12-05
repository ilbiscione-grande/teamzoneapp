/// Tactical responses (step 2b): what we could do about what the opponent
/// does. A response names the observations that make it relevant (its
/// rule) and the action, effect, risks and how to evaluate it. They come
/// from four places: TeamZone's general bank (in the app), the club's
/// (core.club_analysis_responses), the team's (its analysis profile) and,
/// with 2c, the match's own adjustments.
///
/// [suggestResponses] matches the registrations against the bank, locally
/// and offline. A suggestion is always a suggestion, never a verified
/// fact; a leader's "not now" is saved as an `insight` registration
/// (`response:<key>`, dismissed) and silences it until the behaviour keeps
/// happening.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';

abstract final class ResponseSource {
  static const general = 'general';
  static const club = 'club';
  static const team = 'team';
}

/// What the response answers: a chance for us or a danger to us.
abstract final class ResponseInsight {
  static const opportunity = 'opportunity';
  static const threat = 'threat';
}

/// How the triggers combine: all must have been seen, or any of them.
abstract final class ResponseCombination {
  static const all = 'all';
  static const any = 'any';
}

class TacticalResponse {
  const TacticalResponse({
    required this.key,
    required this.source,
    required this.triggers,
    required this.name,
    required this.action,
    this.combination = ResponseCombination.all,
    this.minCount = 2,
    this.windowMinutes,
    this.phase,
    this.insight = ResponseInsight.opportunity,
    this.command,
    this.description,
    this.effect,
    this.risks,
    this.evaluate,
    this.positions,
    this.sourceKey,
    this.principle,
    this.id,
    this.revision = 0,
  });

  /// A club's or team's response, as saved (one text for both languages,
  /// since teams write in their own words).
  factory TacticalResponse.fromJson(
    Map<String, dynamic> json, {
    required String source,
  }) {
    AnalysisLabel? text(String field) {
      final value = '${json[field] ?? ''}'.trim();
      return value.isEmpty ? null : AnalysisLabel(value, value);
    }

    final id = json['id'] as String?;
    return TacticalResponse(
      // A club's row is known by its id; a team's by the key it was
      // given in the profile.
      key: source == ResponseSource.club && id != null
          ? 'club:$id'
          : json['key'] as String? ?? '$source:${id ?? 'unknown'}',
      source: source,
      id: id,
      revision: (json['revision'] as num?)?.toInt() ?? 0,
      triggers: (json['triggers'] as List? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      combination: json['combination'] == ResponseCombination.any
          ? ResponseCombination.any
          : ResponseCombination.all,
      minCount: ((json['min_count'] as num?)?.toInt() ?? 2).clamp(1, 30),
      windowMinutes: (json['window_minutes'] as num?)?.toInt(),
      phase: json['phase'] as String?,
      insight: json['insight'] == ResponseInsight.threat
          ? ResponseInsight.threat
          : ResponseInsight.opportunity,
      name: text('name') ?? const AnalysisLabel('–', '–'),
      action: text('action') ?? const AnalysisLabel('', ''),
      command: text('command'),
      description: text('description'),
      effect: text('effect'),
      risks: text('risks'),
      evaluate: text('evaluate'),
      positions: text('positions'),
      sourceKey: json['source_key'] as String?,
      principle: json['principle'] as String?,
    );
  }

  /// Stable: `resp.<name>` (general), `club:<id>`, `team:<id>`.
  final String key;
  final String source;

  /// The general response this one was copied from, if any: the copy is
  /// used in its place.
  final String? sourceKey;

  /// The club's row id and revision (to save a change); null otherwise.
  final String? id;
  final int revision;

  /// Observation keys, and how they must be seen: all or any of them, at
  /// least [minCount] times (all: each; any: together), within the last
  /// [windowMinutes] if set.
  final List<String> triggers;
  final String combination;
  final int minCount;
  final int? windowMinutes;
  final String? phase;
  final String insight;
  final AnalysisLabel name, action;
  final AnalysisLabel? command, description, effect, risks, evaluate;
  final AnalysisLabel? positions;

  /// A key of the team's game principles, once the profile has them.
  final String? principle;

  /// The registration key of a verdict on its suggestion.
  String get verdictKey => 'response:$key';

  /// As saved by a club or team, in [swedish] or English text.
  Map<String, dynamic> toJson({required bool swedish}) => {
    'key': key,
    'name': name.of(swedish: swedish),
    'action': action.of(swedish: swedish),
    if (command != null) 'command': command!.of(swedish: swedish),
    if (description != null) 'description': description!.of(swedish: swedish),
    if (effect != null) 'effect': effect!.of(swedish: swedish),
    if (risks != null) 'risks': risks!.of(swedish: swedish),
    if (evaluate != null) 'evaluate': evaluate!.of(swedish: swedish),
    if (positions != null) 'positions': positions!.of(swedish: swedish),
    'triggers': triggers,
    'combination': combination,
    'min_count': minCount,
    if (windowMinutes != null) 'window_minutes': windowMinutes,
    if (phase != null) 'phase': phase,
    'insight': insight,
    if (sourceKey != null) 'source_key': sourceKey,
    if (principle != null) 'principle': principle,
  };
}

/// The responses a team uses: the general bank, the club's and the team's
/// own. A copy (club or team) replaces what it was copied from, the team's
/// over the club's.
List<TacticalResponse> responseBank({
  required List<TacticalResponse> general,
  List<TacticalResponse> club = const [],
  List<TacticalResponse> team = const [],
}) {
  final replaced = <String>{
    for (final response in [...club, ...team])
      if (response.sourceKey != null) response.sourceKey!,
  };
  return [
    for (final response in [...general, ...club, ...team])
      if (!replaced.contains(response.key)) response,
  ];
}

/// A response the registrations make relevant now, and why.
class ResponseSuggestion {
  const ResponseSuggestion({
    required this.response,
    required this.counts,
    required this.observationIds,
    required this.minutes,
    required this.recentCount,
    required this.confirmedPatterns,
    required this.highPriority,
    this.verdict,
    this.verdictItem,
    this.newSinceVerdict = 0,
    this.adjustment,
    this.newSinceAdjustment = 0,
  });

  final TacticalResponse response;

  /// Each trigger seen → how many times: the basis, shown with it.
  final Map<String, int> counts;
  final List<String> observationIds;
  final List<String> minutes;
  final int recentCount;

  /// Triggers a leader confirmed as patterns.
  final List<String> confirmedPatterns;
  final bool highPriority;

  /// The latest leader verdict (`dismissed` for "not now").
  final String? verdict;
  final AnalysisItem? verdictItem;
  final int newSinceVerdict;

  /// The latest adjustment made from this response (step 2c), and the
  /// observations after it started.
  final AnalysisItem? adjustment;
  final int newSinceAdjustment;

  int get count => observationIds.length;

  /// Shown among the suggestions: not set aside, unless it kept happening,
  /// and not already an adjustment, unless that was closed or replaced and
  /// it kept happening.
  bool get open =>
      (verdict != 'dismissed' || newSinceVerdict > 0) &&
      (adjustment == null ||
          (const {'closed', 'replaced'}.contains(adjustment!.status) &&
              newSinceAdjustment > 0));

  /// How it is ranked: confirmed patterns first, then priority, own
  /// responses before general ones, then how recent and how often.
  int get weight =>
      confirmedPatterns.length * 500 +
      (highPriority ? 300 : 0) +
      switch (response.source) {
        ResponseSource.team => 60,
        ResponseSource.club => 40,
        _ => 0,
      } +
      recentCount * 10 +
      count;

  /// Identifies what was seen, so a suggestion seen once is not "new"
  /// again until something more happens.
  String get seenKey => '${response.key}#$count';
}

/// Matches the active observations in [analysis] against [bank]. [nowSeconds]
/// is the match time (for windows and the recent count; null = the latest
/// registration). A response whose triggers a leader dismissed as patterns
/// is left out until they happen again.
List<ResponseSuggestion> suggestResponses(
  MatchAnalysis analysis,
  List<TacticalResponse> bank, {
  int? nowSeconds,
  int recentMinutes = 15,
  List<DetectedPattern>? patterns,
}) {
  final found = patterns ?? detectPatterns(analysis, nowSeconds: nowSeconds);
  final byPattern = {for (final pattern in found) pattern.key: pattern};
  final observations = <String, List<AnalysisItem>>{};
  var latest = 0;
  for (final item in analysis.timeline) {
    if (!item.isActive || item.kind != AnalysisKind.observation) continue;
    final key = item.definitionKey;
    if (key == null) continue;
    observations.putIfAbsent(key, () => []).add(item);
    if ((item.elapsedSeconds ?? 0) > latest) latest = item.elapsedSeconds ?? 0;
  }
  final now = nowSeconds ?? latest;
  final verdicts = <String, AnalysisItem>{};
  for (final item in analysis.timeline) {
    if (!item.isActive || item.kind != AnalysisKind.insight) continue;
    final key = item.definitionKey;
    if (key == null || !key.startsWith('response:')) continue;
    final previous = verdicts[key];
    if (previous == null || item.recordedAt.isAfter(previous.recordedAt)) {
      verdicts[key] = item;
    }
  }

  // Adjustments made from a response, the latest per response.
  final adjustments = <String, AnalysisItem>{};
  for (final item in analysis.timeline) {
    if (!item.isActive || item.kind != AnalysisKind.adjustment) continue;
    final key = item.definitionKey;
    if (key == null) continue;
    final previous = adjustments[key];
    if (previous == null || item.recordedAt.isAfter(previous.recordedAt)) {
      adjustments[key] = item;
    }
  }

  final suggestions = <ResponseSuggestion>[];
  for (final response in bank) {
    if (response.triggers.isEmpty) continue;
    final from = response.windowMinutes == null
        ? null
        : now - response.windowMinutes! * 60;
    final seen = <String, List<AnalysisItem>>{
      for (final trigger in response.triggers)
        trigger: [
          for (final item in observations[trigger] ?? const <AnalysisItem>[])
            if (from == null || (item.elapsedSeconds ?? 0) >= from) item,
        ],
    };
    final items = [for (final list in seen.values) ...list];
    final highPriority = items.any((item) => item.detail['priority'] == 'high');
    // A high-priority observation makes it relevant at once.
    final relevant = response.combination == ResponseCombination.any
        ? items.length >= response.minCount || highPriority
        : seen.values.every((list) => list.isNotEmpty) &&
              (seen.values.every((list) => list.length >= response.minCount) ||
                  highPriority);
    if (!relevant) continue;
    // A leader said these are not patterns: leave it until they happen
    // again.
    final triggerPatterns = [
      for (final trigger in response.triggers) ?byPattern['repeat:$trigger'],
    ];
    if (triggerPatterns.isNotEmpty &&
        triggerPatterns.every((pattern) => !pattern.open)) {
      continue;
    }
    items.sort(
      (a, b) => (a.elapsedSeconds ?? 0).compareTo(b.elapsedSeconds ?? 0),
    );
    final verdict = verdicts[response.verdictKey];
    final judgedAt = (verdict?.detail['count'] as num?)?.toInt();
    final adjustment = adjustments[response.key];
    final adjustedFrom =
        (adjustment?.detail['started_seconds'] as num?)?.toInt() ??
        adjustment?.elapsedSeconds ??
        0;
    suggestions.add(
      ResponseSuggestion(
        response: response,
        counts: {
          for (final entry in seen.entries)
            if (entry.value.isNotEmpty) entry.key: entry.value.length,
        },
        observationIds: [for (final item in items) item.id],
        minutes: [
          for (final item in items)
            if (item.displayMinute != null) "${item.displayMinute}'",
        ],
        recentCount: items
            .where(
              (item) => (item.elapsedSeconds ?? -1) >= now - recentMinutes * 60,
            )
            .length,
        confirmedPatterns: [
          for (final pattern in triggerPatterns)
            if (pattern.verdict == PatternVerdict.confirmed)
              pattern.key.substring('repeat:'.length),
        ],
        highPriority: highPriority,
        verdict: verdict?.status,
        verdictItem: verdict,
        newSinceVerdict: verdict == null
            ? 0
            : judgedAt != null
            ? (items.length - judgedAt).clamp(0, items.length)
            : items
                  .where((item) => item.recordedAt.isAfter(verdict.recordedAt))
                  .length,
        adjustment: adjustment,
        newSinceAdjustment: adjustment == null
            ? 0
            : items
                  .where((item) => (item.elapsedSeconds ?? 0) > adjustedFrom)
                  .length,
      ),
    );
  }
  suggestions.sort((a, b) => b.weight.compareTo(a.weight));
  return suggestions;
}

/// The registration a "not now" is saved as: the response, the count it
/// was set aside at (more reopens it) and the observations behind it.
AnalysisItem responseVerdictItem({
  required String id,
  required ResponseSuggestion suggestion,
  required String status,
  required AnalysisTime time,
  required DateTime now,
  required bool swedish,
}) {
  final response = suggestion.response;
  final ids = suggestion.observationIds;
  return AnalysisItem(
    id: id,
    kind: AnalysisKind.insight,
    phase: response.phase,
    definitionKey: response.verdictKey,
    definitionSnapshot: {
      'sv': response.name.sv,
      'en': response.name.en,
      'source': response.source,
      'insight': response.insight,
      'action': response.action.of(swedish: swedish),
    },
    period: time.period,
    elapsedSeconds: time.elapsedSeconds,
    displayMinute: time.displayMinute,
    clockSource: time.clockSource,
    recordedAt: now.toUtc(),
    detail: {'count': suggestion.count},
    relatedIds: ids.length > 20 ? ids.sublist(ids.length - 20) : ids,
    status: status,
    pending: true,
  );
}
