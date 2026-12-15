/// The parts of a content package the tactical core 1.0 adds
/// (docs/implementation/live-analysis-tactical-core.md): typed links from
/// a question's answers to solutions, solution variants, and the team's
/// own instruction for a solution. Plain data, parsed from validated JSON.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

/// The package's method: `levels` (the knowledge-driven engine, packages
/// up to 0.7.0) or `core` (tactical core 1.0).
const contentMethods = {'levels', 'core'};

/// The highest engine version (`settings.engine`) each method's engine
/// in this build can run (D2): a package that needs more is refused, never
/// read with an engine that lacks what it relies on.
const supportedEngines = {'levels': 1, 'core': 1};

/// The content schema versions this build reads.
const supportedSchemas = {1};

/// What an answer does to a solution (spec §15, approval 2026-12-14).
const linkTypes = {
  /// Makes the solution relevant: a ground suggestion (§14).
  'activates',

  /// Adds support; Nej on a primary link lowers it (§16).
  'supports',

  /// Contradicts the critical prerequisite: a confirmed obstacle (§19).
  'limits',

  /// Shows a risk; how much it matters is its [ContentLink.severity].
  'risk',

  /// Points at one variant of the solution; Nej leaves that variant out.
  'variant',

  /// Confirms the critical prerequisite on Ja (approval §7: a Ja
  /// elsewhere never does); Ibland makes the solution situational.
  'prerequisite',

  /// Context only: a note, no effect on the order.
  'context',
};

/// How strongly a link counts: the question is about this solution
/// (`primary`) or adds to it (`secondary`).
const linkRanks = {'primary', 'secondary'};

/// What a question does for a solution (T2.1 §9.2). Only a Ja on an
/// `opportunity` or `variant` link (or on a question the solution
/// requires) can make the solution recommended.
const linkFunctions = {
  'identify',
  'deepen',
  'opportunity',
  'prerequisite',
  'risk',
  'variant',
};

/// How much a risk matters (T2.1 §8): manageable with a complementary
/// instruction, situational, or critical (blocks Rekommenderad).
const riskSeverities = {'manageable', 'situational', 'critical'};

/// What the instruction means to do (T2.1 §15).
const linkIntents = {'change', 'reinforce', 'maintain', 'exploit'};

/// How a match picture fits a solution (T2.1 §5; `counter` T2.2): it
/// is for it, makes it weak, counts against the hypothesis without
/// changing its class, or contradicts it.
const fitKinds = {'primary', 'weak', 'counter', 'contradicts'};

/// How much a ground dimension matters to a solution (T2.2): 1 normal,
/// 2 important, 3 decisive.
const dimensionWeights = {1, 2, 3};

/// The default function of a link without one.
String defaultLinkFunction(String type, String rank) => switch (type) {
  'supports' => rank == 'primary' ? 'opportunity' : 'deepen',
  'variant' => 'variant',
  'prerequisite' => 'prerequisite',
  'limits' || 'risk' => 'risk',
  _ => 'deepen',
};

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
    String? function,
    this.severity,
    this.intent,
  }) : function = function ?? '';

  factory ContentLink.fromJson(Map<String, dynamic> json) => ContentLink(
    solution: json['solution'] as String,
    type: json['type'] as String,
    on: {for (final id in json['on'] as List) id as String},
    rank: json['rank'] as String? ?? 'primary',
    variant: json['variant'] as String?,
    weight: json['weight'] as int?,
    note: json['note'] == null ? null : ContentLabel.fromJson(json['note']),
    function:
        json['function'] as String? ??
        defaultLinkFunction(
          json['type'] as String,
          json['rank'] as String? ?? 'primary',
        ),
    severity: json['severity'] as String?,
    intent: json['intent'] as String?,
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

  /// What the question does for the solution ([linkFunctions]).
  final String function;

  /// A risk's severity ([riskSeverities]); null: manageable.
  final String? severity;

  /// The instruction's intent when this link holds ([linkIntents]).
  final String? intent;

  bool get primary => rank == 'primary';
  bool get critical => severity == 'critical';

  /// A Ja on it can make the solution recommended (T2.1 §6.3).
  bool get concrete => function == 'opportunity' || function == 'variant';
}

/// One variant of a solution (§11): its own command and instruction,
/// prioritised and evaluated on its own, under the same solution.
class ContentVariant {
  const ContentVariant({
    required this.id,
    required this.command,
    required this.instruction,
    this.sometimes,
    this.recommendRequires = const [],
  });

  factory ContentVariant.fromJson(Map<String, dynamic> json) => ContentVariant(
    id: json['id'] as String,
    command: ContentLabel.fromJson(json['command']),
    instruction: ContentLabel.fromJson(json['instruction']),
    sometimes: json['sometimes'] == null
        ? null
        : ContentLabel.fromJson(json['sometimes']),
    recommendRequires: [
      for (final id in json['recommend_requires'] as List? ?? const [])
        id as String,
    ],
  );

  final String id;
  final ContentLabel command, instruction;

  /// When to use it, for a variant supported only by Ibland (§16:
  /// "Attackera bakom wingback när denne kliver fram").
  final ContentLabel? sometimes;

  /// Questions that must be Ja before this variant is recommended.
  final List<String> recommendRequires;
}

/// One match picture and how it fits a solution (T2.1 §5): `primary`
/// (what it is for), `weak` (less relevant) or `contradicts`.
class ContentFit {
  const ContentFit({
    required this.question,
    required this.on,
    required this.fit,
    this.variant,
  });

  factory ContentFit.fromJson(Map<String, dynamic> json) => ContentFit(
    question: json['question'] as String,
    on: {for (final id in json['on'] as List) id as String},
    fit: json['fit'] as String,
    variant: json['variant'] as String?,
  );

  final String question;
  final Set<String> on;
  final String fit;
  final String? variant;
}

/// How much one ground observation matters to a solution (T2.2).
class ContentDimension {
  const ContentDimension({required this.question, required this.weight});

  factory ContentDimension.fromJson(Map<String, dynamic> json) =>
      ContentDimension(
        question: json['question'] as String,
        weight: (json['weight'] as num).toInt(),
      );

  final String question;
  final int weight;
}

Map<String, int> parseDimensions(Object? json) {
  final dimensions = <String, int>{};
  for (final item in json as List? ?? const []) {
    final dimension = ContentDimension.fromJson(
      Map<String, dynamic>.from(item as Map),
    );
    dimensions[dimension.question] = dimension.weight;
  }
  return dimensions;
}

List<ContentFit> parseFits(Object? json) => [
  for (final item in json as List? ?? const [])
    ContentFit.fromJson(Map<String, dynamic>.from(item as Map)),
];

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
