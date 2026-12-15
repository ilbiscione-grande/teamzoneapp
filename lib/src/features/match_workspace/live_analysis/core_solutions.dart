/// Which solutions the tactical core offers, and in which order
/// (docs/implementation/live-analysis-tactical-core-t21.md §2–7, T2.1
/// spec §4–8, §17–19). Pure and deterministic: the same current answers
/// give the same order, whatever order they were registered in. No
/// percentages, nothing the coach sees as a number.
///
/// The order of judgement (T2.1 §5.4):
///
/// 1. **Relevant** – a ground observation activates it, or a deepening
///    answer supports it. One observation is enough.
/// 2. **Contextual fit** – the match picture it is for, weak in or
///    contradicted by ([CoreFit]); a current primary Ja lifts it one step.
/// 3. **Support and contradiction** – what the deepening says for and
///    against it.
/// 4. **Risks and obstacles** – a manageable risk is shown with how to
///    handle it; a critical risk or an obstacle stops a recommendation; an
///    obstacle is never the first choice.
/// 5. **Variant** – chosen only by current support.
/// 6. **Level** ([CoreLevel]): ground observations alone are a
///    Grundförslag; a deepening answer makes it Stöds; a concrete Ja (an
///    opportunity or a variant, or the questions the solution requires)
///    and nothing against it makes it Rekommenderad. Ibland: situational,
///    never more than Stöds.
/// 7. **Rank** – level, primary support, fit, then points. Ground points
///    are the hypothesis (T2.2): per ground dimension, the strongest link
///    that holds times how much that dimension matters to the solution
///    ([ContentResponse.dimensions]); a dimension the solution is for
///    without a link counts its weight once, a `counter` fit takes its
///    weight off. A deepening Ja (+[primaryYes]) outweighs one dimension.
/// 8. **Experience** – at most [maxExperienceBonus] points, so never past
///    a solution of another level or fit.
///
/// Answers to be checked again after a change in the match picture
/// ([stale]) count for nothing: history only (§17).
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_core.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';

/// A ground link's weight when the package gives none.
const groundWeight = 2;

/// Deepening answers: primary Ja, Ibland, Nej; secondary Ja, Ibland.
const primaryYes = 8, primarySometimes = 4, primaryNo = -8;
const secondaryYes = 3, secondarySometimes = 1;

/// Taken while a risk holds.
const riskPenalty = 2;

/// At most this much from earlier experiences, up or down.
const maxExperienceBonus = 2;

enum CoreLevel {
  /// Grundförslag: ground observations make it tactically interesting.
  suggestion,

  /// Stöds av observationer: a deepening observation supports it.
  supported,

  /// Rekommenderad: a concrete possibility and nothing against it.
  recommended,
}

/// How the current match picture fits a solution, worst first.
enum CoreFit { contradicts, weak, neutral, primary }

/// A risk that holds now and how much it matters.
class CoreRisk {
  const CoreRisk(this.label, this.severity, this.question);
  final ContentLabel label;

  /// manageable, situational or critical.
  final String severity;
  final String question;
}

/// One solution, or one variant of it, as the core offers it. Everything
/// needed to explain it (T2.1 §25) is here; the live view shows little.
class CoreSolution {
  CoreSolution(this.solution, this.variant);

  final ContentResponse solution;
  final ContentVariant? variant;

  CoreLevel level = CoreLevel.suggestion;
  CoreFit fit = CoreFit.neutral;
  int score = 0;

  /// What [experience] added, within ±[maxExperienceBonus].
  int experience = 0;

  /// A primary link holds with Ja or Ibland.
  bool primarySupported = false;

  /// A primary link holds with Ja.
  bool primaryConfirmed = false;
  bool situational = false;
  bool prerequisiteConfirmed = false;
  bool obstacle = false;

  /// A critical risk holds (blocks Rekommenderad).
  bool criticalRisk = false;

  /// Why it has its level: a short code (see [levelReasons]).
  String levelReason = 'ground_only';

  /// The ground observations that made it relevant or fit it.
  final ground = <String>[];

  /// The hypothesis behind a Grundförslag (T2.2): each ground
  /// observation and the points it gave (negative: counted against).
  final hypothesis = <String, int>{};

  /// The deepening answers that support it, and those against it.
  final support = <String>[];
  final against = <String>[];

  /// The ground observations that make it weak or contradict it.
  final fitAgainst = <String>[];

  /// Answers about it that are to be checked again: not counted.
  final stale = <String>[];

  /// Questions it requires before a recommendation that are not Ja yet.
  final missing = <String>[];

  /// An obstacle and a confirmation hold at once (§11, §18): the
  /// questions involved, to be looked at again. Empty: no contradiction.
  final contradiction = <String>[];

  /// The functions of the questions whose Ja supports it now (T2.1 §9).
  final yesFunctions = <String>{};

  final risks = <CoreRisk>[];
  final obstacles = <ContentLabel>[];
  final notes = <ContentLabel>[];

  /// What the instruction means to do (§15), from the observation.
  String? intent;

  /// The team's instruction (§20–21), when the team has one.
  ContentLabel? teamInstruction;

  String get key =>
      variant == null ? solution.id : '${solution.id}/${variant!.id}';

  ContentLabel get command => variant?.command ?? solution.command;
  ContentLabel get instruction => variant?.instruction ?? solution.instruction;

  /// What to check on the pitch while the critical prerequisite is
  /// unknown (T2.1 §7); null when it is confirmed or the package has none.
  /// Not on a Grundförslag: there it matters for no decision yet.
  ContentLabel? get check =>
      prerequisiteConfirmed || level == CoreLevel.suggestion
      ? null
      : solution.check;

  /// The questions behind it, ground first: its short explanation.
  List<String> get because => [...ground, ...support];

  @override
  String toString() =>
      '$key ${level.name} ${fit.name} $score'
      '${obstacle ? ' obstacle' : ''}${situational ? ' situational' : ''}';
}

/// The codes [CoreSolution.levelReason] takes.
const levelReasons = {
  'ground_only', // only ground observations
  'deep_support', // a deepening answer supports it
  'identify_only', // a Ja that shows a behaviour, not yet a possibility
  'situational', // Ibland
  'requires_missing', // a question it requires is not Ja yet
  'obstacle',
  'critical_risk',
  'contradicted_picture',
  'concrete_yes', // Rekommenderad: a Ja shows the possibility
  'requires_met', // Rekommenderad: the questions it requires are Ja
};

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
      _read(solution, index[solution.id] ?? const [], state, recheck),
    );
  }
  for (final entry in found) {
    final bonus = experience[entry.key] ?? experience[entry.solution.id] ?? 0;
    entry.experience = bonus.clamp(-maxExperienceBonus, maxExperienceBonus);
    entry.score += entry.experience;
    final adaptation = content.adaptations[entry.solution.id];
    if (adaptation != null) {
      entry.teamInstruction =
          adaptation.variants[entry.variant?.id] ?? adaptation.instruction;
    }
  }
  found.sort(_compare);

  // Two variants of one solution only when each stands on its own Ja;
  // never the same thing twice, never an obstacle or a contradicted one.
  final top = <CoreSolution>[];
  final later = <CoreSolution>[];
  for (final entry in found) {
    final same = top.where((e) => e.solution.id == entry.solution.id).length;
    final allowed =
        same == 0 ||
        (same == 1 && entry.variant != null && entry.primaryConfirmed);
    if (top.length < content.maxSolutions &&
        allowed &&
        !entry.obstacle &&
        entry.fit != CoreFit.contradicts) {
      top.add(entry);
    } else {
      later.add(entry);
    }
  }
  return CoreSolutions(top, [...top, ...later]);
}

int _compare(CoreSolution a, CoreSolution b) {
  if (a.obstacle != b.obstacle) return a.obstacle ? 1 : -1;
  final contradictedA = a.fit == CoreFit.contradicts;
  if (contradictedA != (b.fit == CoreFit.contradicts)) {
    return contradictedA ? 1 : -1;
  }
  final level = b.level.index.compareTo(a.level.index);
  if (level != 0) return level;
  if (a.primarySupported != b.primarySupported) {
    return a.primarySupported ? -1 : 1;
  }
  final fit = b.fit.index.compareTo(a.fit.index);
  if (fit != 0) return fit;
  final score = b.score.compareTo(a.score);
  if (score != 0) return score;
  final priority = b.solution.priority.compareTo(a.solution.priority);
  if (priority != 0) return priority;
  return a.key.compareTo(b.key);
}

/// What the deepening says about one solution, per variant (null: the
/// solution itself).
class _Deep {
  final points = <String?, int>{};
  final primaryPositive = <String?>{};
  final primaryYes = <String?>{};
  final concreteYes = <String?>{};
  final secondaryYes = <String?>{};
  final prerequisiteSometimes = <String?>{};
  final excluded = <String>{};
  final confirmed = <String?>{};
  final prerequisiteBy = <String?, List<String>>{};
  final support = <String?, List<String>>{};
  final against = <String?, List<String>>{};
  final yesFunctions = <String?, Set<String>>{};
  final intents = <String?, String>{};
  final risks = <String?, List<CoreRisk>>{};
  final obstacles = <String?, List<(ContentLabel, String)>>{};
  final notes = <ContentLabel>[];
  final stale = <String>{};
}

List<CoreSolution> _read(
  ContentResponse solution,
  List<(ContentQuestion, ContentLink)> links,
  EngineState state,
  Set<String> recheck,
) {
  var activated = false;
  final ground = <String, int>{};
  final deep = _Deep();

  for (final (question, link) in links) {
    final values = state.answers[question.id]?.values;
    if (values == null) continue;
    final holds = values.any(link.on.contains);
    if (isGround(question)) {
      if (!holds) continue;
      final weight = link.weight ?? groundWeight;
      if (weight > (ground[question.id] ?? 0)) ground[question.id] = weight;
      if (link.type == 'activates') activated = true;
      continue;
    }
    if (recheck.contains(question.id)) {
      if (holds || values.contains('no')) deep.stale.add(question.id);
      continue;
    }
    _deepLink(deep, solution, question.id, link, values);
  }

  final relevant =
      activated ||
      deep.points.entries.any(
        (e) => e.value > 0 && !deep.excluded.contains(e.key),
      );
  if (!relevant) return const [];

  final variants = [
    for (final variant in solution.variants)
      if (!deep.excluded.contains(variant.id) &&
          (deep.points[variant.id] ?? 0) > 0)
        variant,
  ];
  final entries = [
    if (variants.isEmpty) CoreSolution(solution, null),
    for (final variant in variants) CoreSolution(solution, variant),
  ];
  for (final entry in entries) {
    _judge(entry, deep, state, ground);
  }
  return entries;
}

void _deepLink(
  _Deep deep,
  ContentResponse solution,
  String question,
  ContentLink link,
  Set<String> values,
) {
  final yes = values.contains('yes');
  final sometimes = values.contains('sometimes');
  final no = values.contains('no');
  final holds = values.any(link.on.contains);
  final variant = link.variant;
  switch (link.type) {
    case 'supports' || 'variant':
      final at = link.type == 'variant' ? variant : null;
      if (link.type == 'variant' && no) {
        deep.excluded.add(variant!);
        (deep.against[at] ??= []).add(question);
        return;
      }
      final points = link.weight != null
          ? (holds ? link.weight! : 0)
          : link.primary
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
      if (points == 0) return;
      deep.points[at] = (deep.points[at] ?? 0) + points;
      if (points < 0) {
        (deep.against[at] ??= []).add(question);
        return;
      }
      (deep.support[at] ??= []).add(question);
      if (yes) (deep.yesFunctions[at] ??= {}).add(link.function);
      if (link.intent != null) deep.intents[at] ??= link.intent!;
      if (link.primary) {
        deep.primaryPositive.add(at);
        if (yes) {
          deep.primaryYes.add(at);
          if (link.concrete) deep.concreteYes.add(at);
        }
      } else if (yes) {
        deep.secondaryYes.add(at);
      }
    case 'prerequisite':
      if (yes) {
        deep.confirmed.add(variant);
        (deep.prerequisiteBy[variant] ??= []).add(question);
        (deep.yesFunctions[variant] ??= {}).add(link.function);
      } else if (sometimes) {
        deep.prerequisiteSometimes.add(variant);
      }
    case 'limits':
      if (holds) {
        (deep.obstacles[variant] ??= []).add((
          link.note ?? solution.prerequisites.first,
          question,
        ));
      }
    case 'risk':
      if (holds) {
        (deep.risks[variant] ??= []).add(
          CoreRisk(
            link.note ?? solution.risks.first,
            link.severity ?? 'manageable',
            question,
          ),
        );
      }
    case 'context':
      if (holds) deep.notes.addAll([?link.note]);
  }
}

/// The ground hypothesis (T2.2): per dimension, its strongest link times
/// how much it matters to the solution; for it without a link: its
/// weight; a `counter` fit: minus its weight. In the package's order.
void _hypothesis(
  CoreSolution entry,
  EngineState state,
  Map<String, int> ground,
) {
  final dimensions = entry.solution.dimensions;
  int weight(String question) => dimensions[question] ?? 1;
  final points = <String, int>{
    for (final MapEntry(:key, :value) in ground.entries)
      key: value * weight(key),
  };
  for (final item in entry.solution.fits) {
    if (item.variant != null && item.variant != entry.variant?.id) continue;
    final answer = state.answers[item.question]?.values;
    if (answer == null || !answer.any(item.on.contains)) continue;
    if (item.fit == 'primary') {
      points.putIfAbsent(item.question, () => weight(item.question));
    } else if (item.fit == 'counter') {
      points[item.question] =
          (points[item.question] ?? 0) - weight(item.question);
      entry.fitAgainst.add(item.question);
    }
  }
  entry.hypothesis.addAll(points);
}

void _judge(
  CoreSolution entry,
  _Deep deep,
  EngineState state,
  Map<String, int> ground,
) {
  final v = entry.variant?.id;
  final keys = [null, ?v];
  bool any(Set<String?> set) => keys.any(set.contains);
  List<T> all<T>(Map<String?, List<T>> map) => [
    for (final k in keys) ...?map[k],
  ];

  _hypothesis(entry, state, ground);
  entry.score =
      entry.hypothesis.values.fold(0, (sum, p) => sum + p) +
      keys.fold(0, (sum, k) => sum + (deep.points[k] ?? 0));
  entry.ground.addAll([
    for (final MapEntry(:key, :value) in entry.hypothesis.entries)
      if (value > 0) key,
  ]);
  entry.support.addAll(all(deep.support));
  entry.against.addAll(all(deep.against));
  entry.stale.addAll(deep.stale);
  entry.notes.addAll(deep.notes);
  entry.primarySupported = any(deep.primaryPositive);
  entry.primaryConfirmed = any(deep.primaryYes);
  for (final k in keys) {
    entry.yesFunctions.addAll(deep.yesFunctions[k] ?? const {});
  }
  entry.intent = deep.intents[v] ?? deep.intents[null];

  // Required questions (per solution and variant) must be Ja now.
  final required = {
    ...entry.solution.recommendRequires,
    ...?entry.variant?.recommendRequires,
  };
  for (final question in required) {
    final answer = state.answers[question]?.values;
    if (deep.stale.contains(question) || !(answer?.contains('yes') ?? false)) {
      entry.missing.add(question);
    }
  }
  entry.prerequisiteConfirmed =
      any(deep.confirmed) && (required.isEmpty || entry.missing.isEmpty);

  // Risks and obstacles.
  entry.risks.addAll(all(deep.risks));
  final obstacles = all(deep.obstacles);
  entry.obstacles.addAll([for (final (label, _) in obstacles) label]);
  entry.obstacle = obstacles.isNotEmpty;
  entry.criticalRisk = entry.risks.any((r) => r.severity == 'critical');
  if (entry.risks.isNotEmpty) entry.score -= riskPenalty;
  if (entry.obstacle && any(deep.confirmed)) {
    entry.contradiction.addAll({
      for (final (_, question) in obstacles) question,
      ...all(deep.prerequisiteBy),
    });
  }
  entry.situational =
      (entry.primarySupported && !entry.primaryConfirmed) ||
      (any(deep.prerequisiteSometimes) && !any(deep.confirmed)) ||
      entry.risks.any((r) => r.severity == 'situational');

  // Contextual fit: the worst fit that holds; a current primary Ja lifts
  // it one step (concrete observations can make it relevant anyway).
  var fit = CoreFit.neutral;
  var anyPrimary = false;
  for (final item in entry.solution.fits) {
    if (item.variant != null && item.variant != v) continue;
    final answer = state.answers[item.question]?.values;
    if (answer == null || !answer.any(item.on.contains)) continue;
    switch (item.fit) {
      case 'contradicts':
        fit = CoreFit.contradicts;
        entry.fitAgainst.add(item.question);
      case 'weak':
        if (fit != CoreFit.contradicts) fit = CoreFit.weak;
        entry.fitAgainst.add(item.question);
      case 'primary':
        anyPrimary = true;
    }
  }
  if (fit == CoreFit.neutral && anyPrimary) fit = CoreFit.primary;
  if (entry.primaryConfirmed && fit.index < CoreFit.neutral.index) {
    fit = CoreFit.values[fit.index + 1];
  }
  entry.fit = fit;

  // Level.
  final supported =
      entry.primarySupported || any(deep.secondaryYes) || any(deep.confirmed);
  final canRecommend = required.isNotEmpty
      ? entry.primaryConfirmed && entry.missing.isEmpty
      : any(deep.concreteYes);
  final blocked = entry.obstacle
      ? 'obstacle'
      // A critical risk is handled once the prerequisite is confirmed
      // (T2.2: Q_B15 does not rule out TVINGA LÅNGT when we control the
      // depth); until then it stops a recommendation, never the card.
      : entry.criticalRisk && !entry.prerequisiteConfirmed
      ? 'critical_risk'
      : fit == CoreFit.contradicts
      ? 'contradicted_picture'
      : entry.situational
      ? 'situational'
      : null;
  if (canRecommend && blocked == null) {
    entry.level = CoreLevel.recommended;
    entry.levelReason = required.isNotEmpty ? 'requires_met' : 'concrete_yes';
  } else if (supported) {
    entry.level = CoreLevel.supported;
    entry.levelReason =
        blocked ??
        (required.isNotEmpty && entry.missing.isNotEmpty
            ? 'requires_missing'
            : entry.primaryConfirmed
            ? 'identify_only'
            : 'deep_support');
  } else {
    entry.level = CoreLevel.suggestion;
    entry.levelReason = blocked ?? 'ground_only';
  }
}
