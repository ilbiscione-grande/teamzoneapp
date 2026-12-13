/// The half-time picture and the picture after the match (Live Analysis
/// 2.0, step 4a, spec §23), built from the new registrations. Pure: no I/O.
///
/// What it holds, in the spec's order: the opponent's basic structure,
/// the main behaviours (by phase of play), threats and opportunities
/// (open Problem/Möjlighet), the instructions in force, the changes made
/// and how they were evaluated, and what is still unclear. From it come
/// three suggested messages – Förhindra eller korrigera, Utnyttja, Behåll
/// och förstärk – that the head coach edits and saves as a `summary`.
library;

import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';

/// The three messages, in the spec's order.
abstract final class PictureMessage {
  static const fix = 'fix';
  static const exploit = 'exploit';
  static const keep = 'keep';
  static const all = [fix, exploit, keep];

  static const labels = {
    fix: ContentLabel('Förhindra eller korrigera', 'Prevent or correct'),
    exploit: ContentLabel('Utnyttja', 'Exploit'),
    keep: ContentLabel('Behåll och förstärk', 'Keep and strengthen'),
  };

  /// How long one message may be.
  static const maxLength = 300;
}

/// Which picture: at half-time (the period just played) or after the
/// match (all of it).
class PictureScope {
  const PictureScope.halfTime(int this.period) : after = false;
  const PictureScope.after() : period = null, after = true;

  final int? period;
  final bool after;

  /// The saved summary's key.
  String get key => after ? 'live2.after' : 'live2.halftime.p$period';

  /// Whether something registered in [itemPeriod] belongs to it.
  bool covers(int? itemPeriod) =>
      after || itemPeriod == null || itemPeriod == period;
}

/// One current answer, as the picture shows it.
class PictureAnswer {
  const PictureAnswer(this.question, this.values, this.item);
  final ContentQuestion question;
  final Set<String> values;
  final AnalysisItem item;

  bool get unclear => values.contains('unclear');
}

/// A decision with its evaluations, newest last.
class PictureDecision {
  const PictureDecision(this.item, this.evaluations);
  final AnalysisItem item;
  final List<AnalysisItem> evaluations;

  String? get latest => evaluations.isEmpty ? null : evaluations.last.status;
}

class MatchPicture {
  const MatchPicture({
    required this.scope,
    required this.structure,
    required this.behaviours,
    required this.threats,
    required this.opportunities,
    required this.active,
    required this.changes,
    required this.unclear,
  });

  factory MatchPicture.of(
    AnalysisContent content,
    MatchAnalysis analysis,
    PictureScope scope,
  ) {
    final situationOf = {
      for (final area in content.areas) area.id: area.situation,
    };
    final structure = <PictureAnswer>[];
    final behaviours = <String, List<PictureAnswer>>{};
    final unclear = <PictureAnswer>[];
    final current = currentAnswerItems(analysis);
    for (final question in content.questions) {
      final item = current[question.id];
      if (item == null) continue;
      final answer = PictureAnswer(question, answerValues(item), item);
      if (answer.unclear) {
        unclear.add(answer);
        continue;
      }
      final situation = situationOf[question.area] ?? 'shape';
      if (situation == 'shape') {
        structure.add(answer);
      } else {
        behaviours.putIfAbsent(situation, () => []).add(answer);
      }
    }
    final flags = [
      for (final item in analysis.items.values)
        if (item.isActive &&
            item.kind == LiveKind.flag &&
            item.detail['type'] != changeFlag &&
            (item.status == 'open' || scope.covers(item.period)))
          item,
    ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final evaluations = evaluationsByDecision(analysis);
    final decided = [
      for (final item in decisionItems(analysis))
        if (item.status != 'suggested')
          PictureDecision(item, evaluations[item.id] ?? const []),
    ];
    return MatchPicture(
      scope: scope,
      structure: structure,
      behaviours: behaviours,
      threats: [
        for (final flag in flags)
          if (flag.detail['type'] == 'problem') flag,
      ],
      opportunities: [
        for (final flag in flags)
          if (flag.detail['type'] == 'opportunity') flag,
      ],
      active: [
        for (final decision in decided)
          if (decisionsInForce.contains(decision.item.status)) decision,
      ],
      changes: [
        for (final decision in decided)
          if (scope.covers(decision.item.period)) decision,
      ],
      unclear: unclear,
    );
  }

  final PictureScope scope;
  final List<PictureAnswer> structure;

  /// Situation (their_ball, our_ball, they_win, they_lose) → answers.
  final Map<String, List<PictureAnswer>> behaviours;
  final List<AnalysisItem> threats, opportunities;
  final List<PictureDecision> active, changes;
  final List<PictureAnswer> unclear;

  bool get isEmpty =>
      structure.isEmpty &&
      behaviours.isEmpty &&
      threats.isEmpty &&
      opportunities.isEmpty &&
      changes.isEmpty;

  /// The three messages as suggested: problems and what did not work to
  /// correct, opportunities and fitting solutions to exploit, what works
  /// to keep. The head coach edits them before saving.
  Map<String, String> suggest(
    AnalysisContent content,
    List<SolutionSuggestion> solutions, {
    required bool swedish,
  }) {
    String area(AnalysisItem flag) =>
        content.areas
            .where((a) => a.id == flag.detail['area'])
            .firstOrNull
            ?.label
            .of(swedish: swedish) ??
        '${flag.detail['area']}';
    final inForce = {for (final d in active) d.item.definitionKey};
    final fix = [
      for (final flag in threats)
        if (flag.status == 'open') area(flag),
      for (final d in active)
        if (d.latest == 'not_working')
          (swedish ? 'Fungerar inte: ' : 'Not working: ') +
              decisionCommand(d.item, swedish: swedish),
    ];
    final exploit = [
      for (final flag in opportunities)
        if (flag.status == 'open') area(flag),
      for (final s in solutions)
        if (s.standing == SolutionStanding.firstChoice &&
            !inForce.contains(s.response.id))
          s.response.command.of(swedish: swedish),
    ];
    final keep = [
      for (final d in active)
        if (d.latest == 'working' || d.latest == 'partly' || d.latest == null)
          decisionCommand(d.item, swedish: swedish),
    ];
    String join(List<String> parts) {
      final text = parts.toSet().join('. ');
      return text.length > PictureMessage.maxLength
          ? text.substring(0, PictureMessage.maxLength)
          : text;
    }

    return {
      PictureMessage.fix: join(fix),
      PictureMessage.exploit: join(exploit),
      PictureMessage.keep: join(keep),
    };
  }
}

/// The saved messages of [scope], the latest if several.
AnalysisItem? savedPicture(MatchAnalysis analysis, PictureScope scope) {
  AnalysisItem? found;
  for (final item in analysis.items.values) {
    if (!item.isActive ||
        item.kind != AnalysisKind.summary ||
        item.definitionKey != scope.key) {
      continue;
    }
    if (found == null || item.recordedAt.isAfter(found.recordedAt)) {
      found = item;
    }
  }
  return found;
}

/// A new summary of [scope] with [messages].
AnalysisItem pictureItem(
  LiveRecords records,
  PictureScope scope,
  Map<String, String> messages, {
  required AnalysisTime time,
}) => records.summary(
  scope.key,
  scope.after
      ? const ContentLabel('Efter matchen', 'After the match')
      : ContentLabel('Halvtid ${scope.period}', 'Half-time ${scope.period}'),
  {
    for (final key in PictureMessage.all)
      if ((messages[key] ?? '').trim().isNotEmpty)
        key: messages[key]!.trim().length > PictureMessage.maxLength
            ? messages[key]!.trim().substring(0, PictureMessage.maxLength)
            : messages[key]!.trim(),
    'period': ?scope.period,
    if (scope.after) 'after': true,
  },
  time: time,
);
