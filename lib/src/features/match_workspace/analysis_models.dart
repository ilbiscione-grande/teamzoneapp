/// Tactical live analysis (docs/implementation/live-analysis.md), step 1b:
/// what one registration is, what the match's analysis is, and the match
/// time a registration gets. Kept apart from the match facts: players can
/// read those, they never see this.
library;

import 'package:teamzone_app/src/features/match/match_models.dart';

/// A text in both languages, stored with a registration so its history
/// never changes when the bank does.
class AnalysisLabel {
  const AnalysisLabel(this.sv, this.en);
  final String sv, en;

  String of({required bool swedish}) => swedish ? sv : en;
}

/// The kinds the backend accepts (core.match_analysis_items.kind).
abstract final class AnalysisKind {
  static const observation = 'observation';
  static const structure = 'structure';
  static const insight = 'insight';
  static const adjustment = 'adjustment';
  static const evaluation = 'evaluation';
  static const patternReview = 'pattern_review';
  static const window = 'window';
  static const summary = 'summary';
}

/// Where the match time of a registration came from.
abstract final class AnalysisClockSource {
  static const matchClock = 'match_clock';
  static const manual = 'manual';
  static const device = 'device';
}

/// The match time a registration gets.
class AnalysisTime {
  const AnalysisTime({
    required this.period,
    required this.elapsedSeconds,
    required this.displayMinute,
    required this.clockSource,
  });

  /// A minute the leader typed, e.g. for something seen a while ago.
  factory AnalysisTime.manual({
    required int period,
    required int minute,
    List<int> periodMinutes = const [45, 45],
  }) {
    final safePeriod = period.clamp(1, 6);
    final safeMinute = minute.clamp(1, 360);
    return AnalysisTime(
      period: safePeriod,
      elapsedSeconds: (safeMinute - 1) * 60,
      displayMinute: displayMinuteFor(safeMinute, safePeriod, periodMinutes),
      clockSource: AnalysisClockSource.manual,
    );
  }

  final int? period, elapsedSeconds;
  final String? displayMinute;
  final String clockSource;
}

/// "45+2" past the end of a period, else the minute itself.
String displayMinuteFor(int minute, int period, List<int> periodMinutes) {
  var end = 0;
  for (var i = 0; i < period && i < periodMinutes.length; i++) {
    end += periodMinutes[i];
  }
  if (period > periodMinutes.length || end <= 0 || minute <= end) {
    return '$minute';
  }
  return '$end+${minute - end}';
}

/// The time now from the match clock: the same on every leader's device,
/// since the snapshot carries the server's offset. Before kick-off, or
/// without a snapshot, only the device's clock is known.
AnalysisTime analysisTimeNow(MatchSnapshot? match) {
  if (match == null ||
      match.state == 'planning' ||
      match.state == 'cancelled') {
    return const AnalysisTime(
      period: null,
      elapsedSeconds: null,
      displayMinute: null,
      clockSource: AnalysisClockSource.device,
    );
  }
  final seconds = match.elapsedNow().inSeconds.clamp(0, 21600);
  final period = match.currentPeriod.clamp(1, 6);
  return AnalysisTime(
    period: period,
    elapsedSeconds: seconds,
    displayMinute: displayMinuteFor(
      seconds ~/ 60 + 1,
      period,
      match.periodMinutes,
    ),
    clockSource: AnalysisClockSource.matchClock,
  );
}

/// One registration: an observation, a structure, an insight …
class AnalysisItem {
  const AnalysisItem({
    required this.id,
    required this.kind,
    this.phase,
    this.definitionKey,
    this.definitionSnapshot = const {},
    this.period,
    this.elapsedSeconds,
    this.displayMinute,
    this.clockSource = AnalysisClockSource.device,
    required this.recordedAt,
    this.receivedAt,
    this.detail = const {},
    this.relatedIds = const [],
    this.status,
    this.state = 'active',
    this.revision = 1,
    this.createdBy,
    this.createdByName,
    this.updatedAt,
    this.pending = false,
  });

  factory AnalysisItem.fromJson(Map<String, dynamic> json) => AnalysisItem(
    id: json['id'] as String,
    kind: json['kind'] as String,
    phase: json['phase'] as String?,
    definitionKey: json['definition_key'] as String?,
    definitionSnapshot: _map(json['definition_snapshot']),
    period: (json['period'] as num?)?.toInt(),
    elapsedSeconds: (json['elapsed_seconds'] as num?)?.toInt(),
    displayMinute: json['display_minute'] as String?,
    clockSource: json['clock_source'] as String? ?? AnalysisClockSource.device,
    recordedAt:
        DateTime.tryParse(json['recorded_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    receivedAt: DateTime.tryParse(json['received_at'] as String? ?? ''),
    detail: _map(json['detail']),
    relatedIds: (json['related_ids'] as List? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    status: json['status'] as String?,
    state: json['state'] as String? ?? 'active',
    revision: (json['revision'] as num?)?.toInt() ?? 1,
    createdBy: json['created_by'] as String?,
    createdByName: json['created_by_name'] as String?,
    updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
    pending: json['pending'] == true,
  );

  final String id, kind;
  final String? phase, definitionKey, displayMinute, status;
  final Map<String, dynamic> definitionSnapshot, detail;
  final int? period, elapsedSeconds;
  final String clockSource, state;
  final DateTime recordedAt;
  final DateTime? receivedAt, updatedAt;
  final List<String> relatedIds;
  final int revision;
  final String? createdBy, createdByName;

  /// Saved on the device but not yet confirmed by the server.
  final bool pending;

  bool get isActive => state == 'active';

  /// The label as it was when registered, in the reader's language.
  String label({required bool swedish}) =>
      (definitionSnapshot[swedish ? 'sv' : 'en'] ??
              definitionSnapshot['sv'] ??
              definitionKey ??
              kind)
          .toString();

  /// What the record call sends: everything the device decides.
  Map<String, dynamic> toRecordJson() => {
    'id': id,
    'kind': kind,
    'phase': ?phase,
    'definition_key': ?definitionKey,
    'definition_snapshot': definitionSnapshot,
    'period': ?period,
    'elapsed_seconds': ?elapsedSeconds,
    'display_minute': ?displayMinute,
    'clock_source': clockSource,
    'recorded_at': recordedAt.toUtc().toIso8601String(),
    'detail': detail,
    'related_ids': relatedIds,
    'status': ?status,
  };

  /// Everything, for the device's cache.
  Map<String, dynamic> toJson() => {
    ...toRecordJson(),
    'received_at': receivedAt?.toUtc().toIso8601String(),
    'state': state,
    'revision': revision,
    'created_by': createdBy,
    'created_by_name': createdByName,
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    if (pending) 'pending': true,
  };

  /// The keys an update may change (update_match_analysis_item).
  static const changeableKeys = {
    'phase',
    'period',
    'elapsed_seconds',
    'display_minute',
    'detail',
    'related_ids',
    'status',
  };

  /// This item with [changes] applied on the device, before the server has
  /// answered.
  AnalysisItem withChanges(Map<String, dynamic> changes) {
    final json = toJson()..addAll(changes);
    if (changes.containsKey('period') ||
        changes.containsKey('elapsed_seconds')) {
      json['clock_source'] = AnalysisClockSource.manual;
    }
    json['revision'] = revision + 1;
    json['pending'] = true;
    return AnalysisItem.fromJson(json);
  }

  AnalysisItem voided() => AnalysisItem.fromJson(
    toJson()
      ..['state'] = 'voided'
      ..['pending'] = true,
  );

  AnalysisItem asPending() =>
      AnalysisItem.fromJson(toJson()..['pending'] = true);
}

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

/// The match's analysis as the server last gave it, plus what the device
/// still has to send.
class MatchAnalysis {
  const MatchAnalysis({
    required this.eventId,
    this.teamId,
    this.clubId,
    this.canEdit = false,
    this.canDecide = false,
    this.cursor,
    this.items = const {},
    this.profile = const {},
    this.profileRevision = 0,
    this.clubResponses = const [],
    this.canManageClubResponses = false,
  });

  factory MatchAnalysis.fromJson(Map<String, dynamic> json) => MatchAnalysis(
    eventId: json['event_id'] as String,
    teamId: json['team_id'] as String?,
    clubId: json['club_id'] as String?,
    canEdit: json['can_edit'] == true,
    canDecide: json['can_decide'] == true,
    cursor: DateTime.tryParse(json['cursor'] as String? ?? ''),
    items: {
      for (final item
          in (json['items'] as List? ?? const []).whereType<Map>().map(
            (item) => AnalysisItem.fromJson(Map<String, dynamic>.from(item)),
          ))
        item.id: item,
    },
    profile: _map(json['profile']),
    profileRevision: (json['profile_revision'] as num?)?.toInt() ?? 0,
    clubResponses: [
      for (final item in (json['club_responses'] as List? ?? const []))
        if (item is Map) Map<String, dynamic>.from(item),
    ],
    canManageClubResponses: json['can_manage_club_responses'] == true,
  );

  final String eventId;
  final String? teamId, clubId;
  final bool canEdit, canDecide;

  /// The club's tactical responses (step 2b), and whether this reader keeps
  /// them (club admin). Read whole with every read.
  final List<Map<String, dynamic>> clubResponses;
  final bool canManageClubResponses;

  /// Pass back as `since` to get only what changed after this read.
  final DateTime? cursor;
  final Map<String, AnalysisItem> items;
  final Map<String, dynamic> profile;
  final int profileRevision;

  Map<String, dynamic> toJson() => {
    'event_id': eventId,
    'team_id': teamId,
    'club_id': clubId,
    'can_edit': canEdit,
    'can_decide': canDecide,
    'cursor': cursor?.toUtc().toIso8601String(),
    'items': [for (final item in items.values) item.toJson()],
    'profile': profile,
    'profile_revision': profileRevision,
    'club_responses': clubResponses,
    'can_manage_club_responses': canManageClubResponses,
  };

  /// [newer] read with `since`: its items replace older copies of the same
  /// id (by revision, a confirmed copy over a pending one of the same
  /// revision); everything else stays.
  MatchAnalysis merge(MatchAnalysis newer) {
    final merged = Map<String, AnalysisItem>.of(items);
    for (final item in newer.items.values) {
      final old = merged[item.id];
      if (old == null ||
          item.revision > old.revision ||
          (item.revision == old.revision && !item.pending)) {
        merged[item.id] = item;
      }
    }
    return MatchAnalysis(
      eventId: eventId,
      teamId: newer.teamId ?? teamId,
      clubId: newer.clubId ?? clubId,
      canEdit: newer.canEdit,
      canDecide: newer.canDecide,
      cursor: newer.cursor ?? cursor,
      items: merged,
      profile: newer.profile,
      profileRevision: newer.profileRevision,
      clubResponses: newer.clubResponses,
      canManageClubResponses: newer.canManageClubResponses,
    );
  }

  MatchAnalysis withItem(AnalysisItem item) => MatchAnalysis(
    eventId: eventId,
    teamId: teamId,
    clubId: clubId,
    canEdit: canEdit,
    canDecide: canDecide,
    cursor: cursor,
    items: {...items, item.id: item},
    profile: profile,
    profileRevision: profileRevision,
    clubResponses: clubResponses,
    canManageClubResponses: canManageClubResponses,
  );

  MatchAnalysis withProfile(Map<String, dynamic> next, int revision) =>
      MatchAnalysis(
        eventId: eventId,
        teamId: teamId,
        clubId: clubId,
        canEdit: canEdit,
        canDecide: canDecide,
        cursor: cursor,
        items: items,
        profile: next,
        profileRevision: revision,
        clubResponses: clubResponses,
        canManageClubResponses: canManageClubResponses,
      );

  /// All registrations in match order (time, then when they arrived).
  List<AnalysisItem> get timeline {
    final list = items.values.toList();
    list.sort((a, b) {
      final byPeriod = (a.period ?? 0).compareTo(b.period ?? 0);
      if (byPeriod != 0) return byPeriod;
      final byTime = (a.elapsedSeconds ?? 0).compareTo(b.elapsedSeconds ?? 0);
      if (byTime != 0) return byTime;
      return a.recordedAt.compareTo(b.recordedAt);
    });
    return list;
  }

  /// How many active observations each definition has, optionally in one
  /// phase: the counters on the buttons.
  Map<String, int> observationCounts({String? phase}) {
    final counts = <String, int>{};
    for (final item in items.values) {
      if (!item.isActive || item.kind != AnalysisKind.observation) continue;
      if (phase != null && item.phase != phase) continue;
      final key = item.definitionKey;
      if (key == null) continue;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  /// The structures in force per phase (several when the opponent varies).
  Map<String, List<AnalysisItem>> get currentStructures {
    final byPhase = <String, List<AnalysisItem>>{};
    for (final item in timeline) {
      if (!item.isActive ||
          item.kind != AnalysisKind.structure ||
          item.status == 'replaced') {
        continue;
      }
      byPhase.putIfAbsent(item.phase ?? '', () => []).add(item);
    }
    return byPhase;
  }
}
