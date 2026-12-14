/// The parts of a content package the tactical core 1.0 adds
/// (docs/implementation/live-analysis-tactical-core.md): typed links from
/// a question's answers to solutions, solution variants, and the team's
/// own instruction for a solution. Plain data, parsed from validated JSON.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

/// The package's method: `levels` (the knowledge-driven engine, packages
/// up to 0.7.0) or `core` (tactical core 1.0).
const contentMethods = {'levels', 'core'};

/// What an answer does to a solution (spec §15, approval 2026-12-14).
const linkTypes = {
  /// Makes the solution relevant: a ground suggestion (§14).
  'activates',

  /// Adds support; Nej on a primary link lowers it (§16).
  'supports',

  /// Contradicts the critical prerequisite: a confirmed obstacle (§19).
  'limits',

  /// Shows a risk; the solution cannot be recommended while it holds.
  'risk',

  /// Points at one variant of the solution; Nej leaves that variant out.
  'variant',

  /// Confirms the critical prerequisite (approval §7: a Ja elsewhere
  /// never does; only a question that observes the prerequisite itself).
  'prerequisite',

  /// Context only: a note, no effect on the order.
  'context',
};

/// How strongly a link counts: the question is about this solution
/// (`primary`) or adds to it (`secondary`).
const linkRanks = {'primary', 'secondary'};

/// One link from a question to a solution.
class ContentLink {
  const ContentLink({
    required this.solution,
    required this.type,
    required this.on,
    this.rank = 'primary',
    this.variant,
    this.weight,
    this.note,
  });

  factory ContentLink.fromJson(Map<String, dynamic> json) => ContentLink(
    solution: json['solution'] as String,
    type: json['type'] as String,
    on: {for (final id in json['on'] as List) id as String},
    rank: json['rank'] as String? ?? 'primary',
    variant: json['variant'] as String?,
    weight: json['weight'] as int?,
    note: json['note'] == null ? null : ContentLabel.fromJson(json['note']),
  );

  /// The solution (a response id).
  final String solution;
  final String type;

  /// The answers that make the link hold (for a deepening question
  /// usually yes and sometimes; for a ground question the observed value).
  final Set<String> on;
  final String rank;

  /// The variant a `variant` link points at.
  final String? variant;

  /// Overrides the engine's weight for this link (ground links: 2 for the
  /// matrix in §14, 1 for what only §12 names).
  final int? weight;

  /// A short text (a context link, or why a risk matters).
  final ContentLabel? note;

  bool get primary => rank == 'primary';
}

/// One variant of a solution (§11): its own command and instruction,
/// prioritised and evaluated on its own, under the same solution.
class ContentVariant {
  const ContentVariant({
    required this.id,
    required this.command,
    required this.instruction,
    this.sometimes,
  });

  factory ContentVariant.fromJson(Map<String, dynamic> json) => ContentVariant(
    id: json['id'] as String,
    command: ContentLabel.fromJson(json['command']),
    instruction: ContentLabel.fromJson(json['instruction']),
    sometimes: json['sometimes'] == null
        ? null
        : ContentLabel.fromJson(json['sometimes']),
  );

  final String id;
  final ContentLabel command, instruction;

  /// When to use it, for a variant supported only by Ibland (§16:
  /// "Attackera bakom wingback när denne kliver fram").
  final ContentLabel? sometimes;
}

/// The team's way of doing a solution (§20–21): its instruction, and per
/// variant where it differs. Laid over the general solution, never a copy.
class ContentAdaptation {
  const ContentAdaptation({
    required this.solution,
    required this.instruction,
    this.variants = const {},
  });

  factory ContentAdaptation.fromJson(Map<String, dynamic> json) =>
      ContentAdaptation(
        solution: json['id'] as String,
        instruction: ContentLabel.fromJson(json['instruction']),
        variants: {
          for (final entry in (json['variants'] as Map? ?? const {}).entries)
            entry.key as String: ContentLabel.fromJson(entry.value),
        },
      );

  final String solution;
  final ContentLabel instruction;
  final Map<String, ContentLabel> variants;
}

List<ContentLink> parseLinks(Object? json) => [
  for (final item in json as List? ?? const [])
    ContentLink.fromJson(Map<String, dynamic>.from(item as Map)),
];

List<ContentVariant> parseVariants(Object? json) => [
  for (final item in json as List? ?? const [])
    ContentVariant.fromJson(Map<String, dynamic>.from(item as Map)),
];

Map<String, ContentAdaptation> parseAdaptations(Object? json) => {
  for (final item in json as List? ?? const [])
    (item as Map)['id'] as String: ContentAdaptation.fromJson(
      Map<String, dynamic>.from(item),
    ),
};
