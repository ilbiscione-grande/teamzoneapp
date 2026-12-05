/// The team's play idea in its analysis profile (step 3d, spec section 9):
/// its base formation, its formations per phase, its principles (linked to
/// Säsongsplanering's where it has them), its own tactical commands, and the
/// press traps, attack patterns and alternatives it has prepared. All of it
/// is the team's own data in core.team_analysis_profiles.profile; nothing
/// here is a default for every team. Only the keys below are read and
/// written here; the rest of the profile is kept as it is.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';

/// Our phases a formation is given for, from our side.
class OurPhase {
  const OurPhase(this.key, this.label);
  final String key;
  final AnalysisLabel label;
}

const ourPhases = [
  OurPhase('our_build_up', AnalysisLabel('Vårt uppspel', 'Our build-up')),
  OurPhase(
    'our_attack',
    AnalysisLabel('Vårt etablerade anfall', 'Our established attack'),
  ),
  OurPhase('our_press', AnalysisLabel('Vår press', 'Our press')),
  OurPhase('our_defence', AnalysisLabel('Vårt försvar', 'Our defence')),
];

/// What a prepared move is.
abstract final class PreparedType {
  static const pressTrap = 'press_trap';
  static const attackPattern = 'attack_pattern';
  static const alternative = 'alternative';
  static const all = [pressTrap, attackPattern, alternative];

  static const labels = {
    pressTrap: AnalysisLabel('Pressfälla', 'Press trap'),
    attackPattern: AnalysisLabel('Anfallsmönster', 'Attack pattern'),
    alternative: AnalysisLabel('Taktiskt alternativ', 'Tactical option'),
  };
  static const plural = {
    pressTrap: AnalysisLabel('Pressfällor', 'Press traps'),
    attackPattern: AnalysisLabel('Anfallsmönster', 'Attack patterns'),
    alternative: AnalysisLabel('Taktiska alternativ', 'Tactical options'),
  };
}

/// Our formation in one phase, with a note on how it is played.
class PhaseFormation {
  const PhaseFormation({this.formation = '', this.note = ''});
  factory PhaseFormation.fromJson(Object? json) => json is Map
      ? PhaseFormation(
          formation: '${json['formation'] ?? ''}'.trim(),
          note: '${json['note'] ?? ''}'.trim(),
        )
      : const PhaseFormation();
  final String formation, note;
  bool get isEmpty => formation.isEmpty && note.isEmpty;
  Map<String, dynamic> toJson() => {
    if (formation.isNotEmpty) 'formation': formation,
    if (note.isNotEmpty) 'note': note,
  };
}

/// One of the team's principles; [teamPrincipleId] links it to the same
/// principle in Säsongsplanering, [area] is its phase there.
class PlayPrinciple {
  const PlayPrinciple({
    required this.id,
    required this.text,
    this.area,
    this.teamPrincipleId,
  });
  factory PlayPrinciple.fromJson(Map json) => PlayPrinciple(
    id: '${json['id']}',
    text: '${json['text'] ?? ''}'.trim(),
    area: json['area'] as String?,
    teamPrincipleId: json['team_principle_id'] as String?,
  );
  final String id, text;
  final String? area, teamPrincipleId;
  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'area': ?area,
    'team_principle_id': ?teamPrincipleId,
  };
}

/// A word the team uses on the pitch ("Sex hög") and what it means.
class TeamCommand {
  const TeamCommand({required this.id, required this.text, this.meaning = ''});
  factory TeamCommand.fromJson(Map json) => TeamCommand(
    id: '${json['id']}',
    text: '${json['text'] ?? ''}'.trim(),
    meaning: '${json['meaning'] ?? ''}'.trim(),
  );
  final String id, text, meaning;
  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    if (meaning.isNotEmpty) 'meaning': meaning,
  };
}

/// A press trap, attack pattern or option the team has prepared, ready to
/// give as an instruction during the match.
class PreparedMove {
  const PreparedMove({
    required this.id,
    required this.type,
    required this.name,
    this.command = '',
    this.description = '',
    this.phase,
  });
  factory PreparedMove.fromJson(Map json) => PreparedMove(
    id: '${json['id']}',
    type: PreparedType.all.contains(json['type'])
        ? json['type'] as String
        : PreparedType.alternative,
    name: '${json['name'] ?? ''}'.trim(),
    command: '${json['command'] ?? ''}'.trim(),
    description: '${json['description'] ?? ''}'.trim(),
    phase: json['phase'] as String?,
  );
  final String id, type, name, command, description;

  /// An analysis phase (`opp_press` …) where it is relevant, if any.
  final String? phase;

  /// The instruction it gives: "Fälla kant: lock in mot kanten …".
  String get instruction => [
    if (command.isNotEmpty) command,
    if (description.isNotEmpty) description else if (command.isEmpty) name,
  ].join(': ');

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'name': name,
    if (command.isNotEmpty) 'command': command,
    if (description.isNotEmpty) 'description': description,
    'phase': ?phase,
  };
}

/// The play idea part of a team's analysis profile.
class PlayIdea {
  const PlayIdea({
    this.baseFormation = '',
    this.formations = const {},
    this.principles = const [],
    this.guidingPrinciple = '',
    this.commands = const [],
    this.prepared = const [],
  });

  factory PlayIdea.fromProfile(Map<String, dynamic> profile) {
    List<Map> list(String key) =>
        (profile[key] as List? ?? const []).whereType<Map>().toList();
    final formations = profile['formations'];
    return PlayIdea(
      baseFormation: '${profile['base_formation'] ?? ''}'.trim(),
      formations: {
        if (formations is Map)
          for (final phase in ourPhases)
            if (PhaseFormation.fromJson(formations[phase.key]) case final value
                when !value.isEmpty)
              phase.key: value,
      },
      principles: [
        for (final item in list('principles'))
          if (item['id'] != null) PlayPrinciple.fromJson(item),
      ],
      guidingPrinciple: '${profile['guiding_principle'] ?? ''}'.trim(),
      commands: [
        for (final item in list('commands'))
          if (item['id'] != null) TeamCommand.fromJson(item),
      ],
      prepared: [
        for (final item in list('prepared'))
          if (item['id'] != null) PreparedMove.fromJson(item),
      ],
    );
  }

  final String baseFormation, guidingPrinciple;
  final Map<String, PhaseFormation> formations;
  final List<PlayPrinciple> principles;
  final List<TeamCommand> commands;
  final List<PreparedMove> prepared;

  bool get isEmpty =>
      baseFormation.isEmpty &&
      guidingPrinciple.isEmpty &&
      formations.isEmpty &&
      principles.isEmpty &&
      commands.isEmpty &&
      prepared.isEmpty;

  /// The prepared moves of one type, or relevant in [phase] (those without
  /// a phase are relevant everywhere).
  List<PreparedMove> preparedOf(String type) =>
      prepared.where((move) => move.type == type).toList();
  List<PreparedMove> preparedFor(String? phase) => prepared
      .where(
        (move) => move.phase == null || phase == null || move.phase == phase,
      )
      .toList();

  /// [profile] with this play idea in it; every other key kept.
  Map<String, dynamic> into(Map<String, dynamic> profile) => {
    ...profile,
    'base_formation': baseFormation,
    'formations': {
      for (final entry in formations.entries)
        if (!entry.value.isEmpty) entry.key: entry.value.toJson(),
    },
    'principles': [
      for (final item in principles)
        if (item.text.isNotEmpty) item.toJson(),
    ],
    'guiding_principle': guidingPrinciple,
    'commands': [
      for (final item in commands)
        if (item.text.isNotEmpty) item.toJson(),
    ],
    'prepared': [
      for (final item in prepared)
        if (item.name.isNotEmpty) item.toJson(),
    ],
  };

  PlayIdea copyWith({
    String? baseFormation,
    Map<String, PhaseFormation>? formations,
    List<PlayPrinciple>? principles,
    String? guidingPrinciple,
    List<TeamCommand>? commands,
    List<PreparedMove>? prepared,
  }) => PlayIdea(
    baseFormation: baseFormation ?? this.baseFormation,
    formations: formations ?? this.formations,
    principles: principles ?? this.principles,
    guidingPrinciple: guidingPrinciple ?? this.guidingPrinciple,
    commands: commands ?? this.commands,
    prepared: prepared ?? this.prepared,
  );

  /// The principles with Säsongsplanering's [season] ones (id, area, title)
  /// added where not already linked; linked ones take the season's text.
  PlayIdea withSeasonPrinciples(
    List<({String id, String area, String title})> season,
  ) {
    final byId = {for (final item in season) item.id: item};
    final linked = <String>{};
    final next = [
      for (final item in principles)
        if (item.teamPrincipleId case final id? when byId.containsKey(id))
          () {
            linked.add(id);
            final source = byId[id]!;
            return PlayPrinciple(
              id: item.id,
              text: source.title,
              area: source.area,
              teamPrincipleId: id,
            );
          }()
        else
          item,
      for (final item in season)
        if (!linked.contains(item.id) && item.title.trim().isNotEmpty)
          PlayPrinciple(
            id: 'season-${item.id}',
            text: item.title.trim(),
            area: item.area,
            teamPrincipleId: item.id,
          ),
    ];
    return copyWith(principles: next);
  }
}
