/// Earlier similar situations (Live Analysis 2.0, step 3c, spec §18):
/// which of the team's experiences resemble the match now, what they
/// show, and how much that may move a solution in the order. Pure: no I/O.
///
/// * Likeness is a weighted Jaccard over the tactical factors (the
///   package's weights, 1 where none), only between experiences of the same
///   solution; another version of it counts at [otherVersionFactor].
/// * Only positive, adjust and reconsider count as tests; the rest are
///   shown as not fully tested (§16).
/// * Experience moves a solution at most [maxExperienceBonus] points – less
///   than one support that holds – and never past what it requires: the
///   standing (first choice, to check, situational) is decided first.
/// * The words say "earlier similar situations", never that a change
///   caused an outcome (§18).
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

/// At least this alike to count as similar.
const minSimilarity = 0.3;

/// Likeness kept when the experience is of another version of the
/// solution.
const otherVersionFactor = 0.8;

/// The most experience may add to (or take from) a solution's score.
const maxExperienceBonus = 8;

/// Fewer tests than this: shown as a small basis.
const smallBasis = 3;

/// The classifications that count as tests (§16, §18).
const testedClasses = {'positive', 'adjust', 'reconsider'};

/// A quick evaluation's experience (2026-12-13): it counts, for less.
const preliminaryClass = 'preliminary';

/// How much a preliminary experience weighs against a tested one.
const preliminaryWeight = 0.3;

/// One experience as `api.list_tactical_experiences` gives it.
class Experience {
  const Experience({
    required this.id,
    required this.responseKey,
    required this.classification,
    required this.result,
    this.responseVersion,
    this.factors = const {},
    this.execution,
    this.situations,
    this.nextStep,
    this.effects = const [],
    this.sideEffects = const [],
    this.opponent,
    this.date,
    this.period,
    this.minute,
    this.comment,
    this.instruction,
    this.eventId,
  });

  factory Experience.fromJson(Map<String, dynamic> json) {
    List<String> ids(Object? value) => [
      for (final id in value is List ? value : const []) '$id',
    ];
    return Experience(
      id: '${json['id']}',
      responseKey: '${json['response_key']}',
      responseVersion: (json['response_version'] as num?)?.toInt(),
      classification: '${json['classification']}',
      result: '${json['result']}',
      factors: ids(json['factors']).toSet(),
      execution: json['execution'] as String?,
      situations: json['situations'] as String?,
      nextStep: json['next_step'] as String?,
      effects: ids(json['effects']),
      sideEffects: ids(json['side_effects']),
      opponent: json['opponent'] as String?,
      date: DateTime.tryParse('${json['match_date']}'),
      period: (json['period'] as num?)?.toInt(),
      minute: json['minute'] as String?,
      comment: json['comment'] as String?,
      instruction: json['instruction'] as String?,
      eventId: json['event_id'] as String?,
    );
  }

  final String id, responseKey, classification, result;
  final int? responseVersion, period;
  final Set<String> factors;
  final String? execution, situations, nextStep, opponent, minute, comment;
  final String? instruction, eventId;
  final List<String> effects, sideEffects;
  final DateTime? date;

  bool get tested => testedClasses.contains(classification);

  /// Carried out only partly or poorly: a possible training need (§17).
  bool get executionProblem => execution == 'poor' || execution == 'partly';
}

/// The tactical factors of the match now: those the current answers
/// point to.
Set<String> currentFactors(AnalysisContent content, MatchAnalysis analysis) {
  final found = <String>{};
  for (final entry in currentAnswerItems(analysis).entries) {
    final question = content.question(entry.key);
    if (question == null) continue;
    final values = answerValues(entry.value);
    for (final answer in question.allAnswers) {
      if (values.contains(answer.id)) found.addAll(answer.factors);
    }
  }
  return found;
}

/// Weighted Jaccard of [a] and [b] with the package's weights.
double factorSimilarity(AnalysisContent content, Set<String> a, Set<String> b) {
  final weights = {for (final f in content.factors) f.id: f.weight};
  double weight(String id) => weights[id] ?? 1;
  final union = a.union(b);
  if (union.isEmpty) return 0;
  final total = union.fold<double>(0, (sum, id) => sum + weight(id));
  if (total <= 0) return 0;
  final shared = a
      .intersection(b)
      .fold<double>(0, (sum, id) => sum + weight(id));
  return shared / total;
}

class SimilarExperience {
  const SimilarExperience(this.experience, this.similarity);
  final Experience experience;
  final double similarity;
}

/// The experiences of [response] that resemble [factors], most alike
/// first. The solution's own factors are part of both sides.
List<SimilarExperience> similarExperiences(
  AnalysisContent content,
  ContentResponse response,
  Set<String> factors,
  List<Experience> experiences,
) {
  final now = {...factors, ...response.factors};
  final found = <SimilarExperience>[];
  for (final experience in experiences) {
    if (experience.responseKey != response.id) continue;
    var similarity = factorSimilarity(content, now, experience.factors);
    if (experience.responseVersion != null &&
        experience.responseVersion != response.version) {
      similarity *= otherVersionFactor;
    }
    if (similarity >= minSimilarity) {
      found.add(SimilarExperience(experience, similarity));
    }
  }
  found.sort((a, b) => b.similarity.compareTo(a.similarity));
  return found;
}

/// What earlier similar situations show for one solution.
class ExperienceSummary {
  const ExperienceSummary({
    required this.similar,
    required this.working,
    required this.partly,
    required this.notWorking,
    required this.notFullyTested,
    required this.successes,
    required this.problems,
    required this.executionProblems,
    this.preliminary = 0,
    this.preliminaryBalance = 0,
  });

  factory ExperienceSummary.of(
    ContentResponse response,
    List<SimilarExperience> similar,
  ) {
    final labels = {for (final e in response.evaluate) e.id: e};
    var working = 0, partly = 0, notWorking = 0, untested = 0, execution = 0;
    var preliminary = 0;
    var preliminaryBalance = 0.0;
    final good = <String, int>{}, bad = <String, int>{};
    for (final item in similar) {
      final experience = item.experience;
      if (experience.executionProblem) execution++;
      if (experience.classification == preliminaryClass) {
        preliminary++;
        preliminaryBalance += switch (experience.result) {
          'working' => 1,
          'partly' => 0.5,
          'not_working' => -1,
          // Too early: neither way.
          _ => 0,
        };
        continue;
      }
      if (!experience.tested) {
        untested++;
        continue;
      }
      switch (experience.result) {
        case 'working':
          working++;
        case 'partly':
          partly++;
        case 'not_working':
          notWorking++;
      }
      for (final id in experience.effects) {
        final effect = labels[id];
        if (effect == null) continue;
        if (effect.sign == 'positive' && experience.result != 'not_working') {
          good[id] = (good[id] ?? 0) + 1;
        }
      }
      for (final id in experience.sideEffects) {
        if (labels.containsKey(id)) bad[id] = (bad[id] ?? 0) + 1;
      }
    }
    List<ContentLabel> top(Map<String, int> counts) {
      final ids = counts.keys.toList()
        ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
      return [for (final id in ids.take(3)) labels[id]!.label];
    }

    return ExperienceSummary(
      similar: similar.length,
      working: working,
      partly: partly,
      notWorking: notWorking,
      notFullyTested: untested,
      successes: top(good),
      problems: top(bad),
      executionProblems: execution,
      preliminary: preliminary,
      preliminaryBalance: preliminaryBalance,
    );
  }

  final int similar, working, partly, notWorking, notFullyTested;
  final int executionProblems;
  final List<ContentLabel> successes, problems;

  /// Quick evaluations only (one per decision), and what they lean to:
  /// +1 worked, ½ partly, −1 did not, 0 too early.
  final int preliminary;
  final double preliminaryBalance;

  int get tests => working + partly + notWorking;
  bool get isEmpty => similar == 0;
  bool get small => tests < smallBasis;

  /// How far experience moves the solution: the balance of the tests,
  /// held back while they are few.
  /// Preliminary experiences count at [preliminaryWeight]. Experience
  /// only orders solutions within a category: it never makes one
  /// Rekommenderad (solutions.dart).
  int get bonus {
    final weight = tests + preliminaryWeight * preliminary;
    if (weight == 0) return 0;
    final balance =
        (working +
            0.5 * partly -
            notWorking +
            preliminaryWeight * preliminaryBalance) /
        weight;
    final confidence = (weight > 5 ? 5 : weight) / 5;
    return (maxExperienceBonus * balance * confidence).round();
  }
}

/// Each response's summary against the match now.
Map<String, ExperienceSummary> summarizeExperiences(
  AnalysisContent content,
  Set<String> factors,
  List<Experience> experiences,
) => {
  if (experiences.isNotEmpty)
    for (final response in content.responses)
      response.id: ExperienceSummary.of(
        response,
        similarExperiences(content, response, factors, experiences),
      ),
};
