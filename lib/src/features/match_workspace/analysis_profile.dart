/// The team's analysis profile (core.team_analysis_profiles.profile): its
/// favourite observations, its own observations and its own tactical
/// responses. Read and changed here so the JSON's shape lives in one place;
/// the rest of the profile (formation per phase, thresholds) is kept as it is.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';

class AnalysisProfile {
  const AnalysisProfile(this.json);
  final Map<String, dynamic> json;

  /// The observation keys starred for the team, in the order starred.
  List<String> get favorites => (json['favorites'] as List? ?? const [])
      .whereType<String>()
      .toList(growable: false);

  bool isFavorite(String key) => favorites.contains(key);

  /// The team's own observations, as definitions to tap like the bank's.
  List<ObservationDefinition> get ownObservations => [
    for (final item
        in (json['own_observations'] as List? ?? const []).whereType<Map>())
      if (item['key'] is String && item['phase'] is String)
        ObservationDefinition(
          item['key'] as String,
          item['phase'] as String,
          AnalysisLabel(
            '${item['sv'] ?? item['en'] ?? ''}',
            '${item['en'] ?? item['sv'] ?? ''}',
          ),
          source: 'team',
        ),
  ];

  /// The bank's observations in [phase], then the team's own.
  List<ObservationDefinition> observationsIn(String phase) => [
    ...generalObservationsIn(phase),
    ...ownObservations.where((item) => item.phase == phase),
  ];

  /// A definition by key, the team's own included.
  ObservationDefinition? definition(String key) =>
      observationByKey(key) ??
      ownObservations.where((item) => item.key == key).firstOrNull;

  /// The profile with [key] starred or not.
  Map<String, dynamic> withFavorite(String key, bool starred) {
    final next = favorites.where((item) => item != key).toList();
    if (starred) next.add(key);
    return {...json, 'favorites': next};
  }

  /// The profile with an own observation in [phase] (one text, used in both
  /// languages). [id] keeps the key unique and stable.
  Map<String, dynamic> withOwnObservation(
    String phase,
    String text,
    String id,
  ) {
    final label = text.trim();
    final key = '$phase.team_${id.replaceAll('-', '').substring(0, 12)}';
    return {
      ...json,
      'own_observations': [
        ...(json['own_observations'] as List? ?? const []),
        {'key': key, 'phase': phase, 'sv': label, 'en': label},
      ],
    };
  }

  /// The team's own responses (its copies of general or club ones
  /// included).
  List<TacticalResponse> get responses => [
    for (final item in (json['responses'] as List? ?? const []))
      if (item is Map && item['key'] is String)
        TacticalResponse.fromJson(
          Map<String, dynamic>.from(item),
          source: ResponseSource.team,
        ),
  ];

  /// The profile with [response] (as saved, with its `key`) added, or in
  /// place of the one with the same key.
  Map<String, dynamic> withResponse(Map<String, dynamic> response) {
    final list = [
      for (final item in (json['responses'] as List? ?? const []))
        if (item is! Map || item['key'] != response['key']) item,
    ];
    final at = (json['responses'] as List? ?? const []).indexWhere(
      (item) => item is Map && item['key'] == response['key'],
    );
    list.insert(at < 0 ? list.length : at, response);
    return {...json, 'responses': list};
  }

  /// The profile without the team's response [key] (registrations made
  /// with it keep their text).
  Map<String, dynamic> withoutResponse(String key) => {
    ...json,
    'responses': [
      for (final item in (json['responses'] as List? ?? const []))
        if (item is! Map || item['key'] != key) item,
    ],
  };

  /// The profile without the own observation [key] (registrations made
  /// with it keep their text) and without it as a favourite.
  Map<String, dynamic> withoutOwnObservation(String key) => {
    ...json,
    'own_observations': [
      for (final item in (json['own_observations'] as List? ?? const []))
        if (item is! Map || item['key'] != key) item,
    ],
    'favorites': favorites.where((item) => item != key).toList(),
  };
}

/// The general bank's observations in one phase.
List<ObservationDefinition> generalObservationsIn(String phase) =>
    observationsIn(phase);
