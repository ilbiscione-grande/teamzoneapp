/// T3.3 (2026-12-16): at most three solutions per track, one full card at
/// a time. The picker shows them in the engine's order, the first choice
/// with a quiet green dot; looking at one never activates it. The card
/// says what to do, how sure the engine is, what it builds on and what it
/// needs; critical risks, obstacles and contradictions show at once,
/// everything else under Mer info (§8).
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_ground_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solutions.dart';

/// The knowledge levels as the coach reads them (§8.3).
const coreLevelNames = {
  CoreLevel.suggestion: ContentLabel('Grundförslag', 'Ground suggestion'),
  CoreLevel.supported: ContentLabel('Stöds', 'Supported'),
  CoreLevel.recommended: ContentLabel('Rekommenderad', 'Recommended'),
};

/// Why a solution has its level, in a few words (Mer info).
const coreLevelReasonText = {
  'ground_only': ContentLabel(
    'Bygger på grundbilden. Fördjupade observationer kan stärka den.',
    'Built on the ground picture. Deeper observations can strengthen it.',
  ),
  'deep_support': ContentLabel(
    'Fördjupade observationer stöder lösningen.',
    'Deeper observations support it.',
  ),
  'identify_only': ContentLabel(
    'Beteendet är sett, men inte att ytan går att använda.',
    'The behaviour is seen, not yet that the space can be used.',
  ),
  'situational': ContentLabel(
    'Gäller i vissa lägen (svaret var Ibland).',
    'Applies at times (the answer was Sometimes).',
  ),
  'requires_missing': ContentLabel(
    'En observation som krävs för en rekommendation saknas.',
    'An observation needed for a recommendation is missing.',
  ),
  'obstacle': ContentLabel(
    'Ett hinder är observerat.',
    'An obstacle is observed.',
  ),
  'critical_risk': ContentLabel(
    'En kritisk risk är observerad.',
    'A critical risk is observed.',
  ),
  'contradicted_picture': ContentLabel(
    'Matchbilden talar emot lösningen.',
    'The match picture speaks against it.',
  ),
  'concrete_yes': ContentLabel(
    'En observation visar att möjligheten finns.',
    'An observation shows the possibility is there.',
  ),
  'requires_met': ContentLabel(
    'Observationerna som krävs är bekräftade.',
    'The observations it needs are confirmed.',
  ),
};

class CoreSolutionPanel extends StatelessWidget {
  const CoreSolutionPanel({
    super.key,
    required this.controller,
    required this.track,
  });
  final CoreMatchController controller;
  final String track;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final list = controller.solutions(track);
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          swedish
              ? 'Lösningar visas när grundbilden har ett svar.'
              : 'Solutions show once the ground picture has an answer.',
          key: Key('core-solutions-none-$track'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final viewed = controller.viewed(track)!;
    return Column(
      key: Key('core-solutions-$track'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, solution) in list.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key('core-pick-$track-${solution.key}'),
                    avatar: i == 0
                        ? const Icon(
                            Icons.circle,
                            size: 10,
                            color: Colors.green,
                          )
                        : null,
                    showCheckmark: false,
                    label: Text(_name(solution, swedish: swedish)),
                    selected: solution.key == viewed.key,
                    onSelected: (_) => controller.view(track, solution),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        CoreSolutionCard(
          key: Key('core-card-$track-${viewed.key}'),
          controller: controller,
          track: track,
          solution: viewed,
          first: viewed.key == list.first.key,
        ),
      ],
    );
  }
}

/// A solution's command, with its variant's own name when it has one.
String _name(CoreSolution solution, {required bool swedish}) =>
    solution.command.of(swedish: swedish);

class CoreSolutionCard extends StatelessWidget {
  const CoreSolutionCard({
    super.key,
    required this.controller,
    required this.track,
    required this.solution,
    required this.first,
  });
  final CoreMatchController controller;
  final String track;
  final CoreSolution solution;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    String t(ContentLabel label) => label.of(swedish: swedish);
    final more = controller.moreOpen(track);
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final basis = _basis(swedish: swedish);
    final prerequisite =
        solution.check ?? solution.solution.prerequisites.firstOrNull;
    final active = controller.isActive(solution);
    final warnings = <String>[
      for (final risk in solution.risks)
        if (risk.severity == 'critical') t(risk.label),
      for (final obstacle in solution.obstacles) t(obstacle),
      if (solution.contradiction.isNotEmpty)
        swedish
            ? 'Observationerna pekar åt olika håll – titta igen.'
            : 'The observations point different ways – look again.',
      if (solution.fit == CoreFit.contradicts)
        swedish
            ? 'Grundbilden talar emot lösningen.'
            : 'The ground picture speaks against it.',
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (first)
                  Text(
                    swedish ? 'Förstahandsval' : 'First choice',
                    style: muted,
                  ),
                const Spacer(),
                Flexible(
                  child: Text(
                    [
                      t(coreLevelNames[solution.level]!),
                      if (solution.situational)
                        swedish ? 'Situationsberoende' : 'Situational',
                    ].join(' · '),
                    key: Key('core-level-$track'),
                    textAlign: TextAlign.end,
                    style: muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _name(solution, swedish: swedish),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              t(solution.teamInstruction ?? solution.instruction),
              key: Key('core-instruction-$track'),
              style: theme.textTheme.bodyLarge,
            ),
            if (basis.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '${swedish ? 'Underlag' : 'Based on'}: ${basis.join(' · ')}',
                key: Key('core-basis-$track'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (prerequisite != null) ...[
              const SizedBox(height: 4),
              Text(
                '${swedish ? 'Förutsättning' : 'Prerequisite'}: ${t(prerequisite)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            for (final warning in warnings)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        warning,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (more) ...[
              const Divider(height: 16),
              ..._moreInfo(context, swedish: swedish),
            ],
            const SizedBox(height: 6),
            // Side by side, or one under the other when narrow.
            OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowSpacing: 4,
              children: [
                FilledButton(
                  key: Key('core-activate-$track'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(coreTapSize * 2, coreTapSize),
                  ),
                  onPressed:
                      !active && controller.canEdit && controller.canDecide
                      ? () => fireAndForget(controller.activate(solution))
                      : null,
                  child: Text(
                    active
                        ? (swedish ? 'Aktiv' : 'Active')
                        : (swedish ? 'Aktivera' : 'Activate'),
                  ),
                ),
                TextButton(
                  key: Key('core-more-$track'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(coreTapSize, coreTapSize),
                  ),
                  onPressed: () => controller.toggleMore(track),
                  child: Text(
                    more
                        ? (swedish ? 'Mindre' : 'Less')
                        : (swedish ? 'Mer info' : 'More info'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The observations behind it (§8.4): ground answers as their values,
  /// deeper ones as the question with its answer. At most four.
  List<String> _basis({required bool swedish}) {
    final found = <String>[];
    for (final id in solution.because.toSet()) {
      final question = controller.content.question(id);
      if (question == null) continue;
      final value = answerText(controller, question, swedish: swedish);
      if (value == null) continue;
      found.add(
        isGround(question)
            ? value
            : '${(question.short ?? question.label).of(swedish: swedish)} ($value)',
      );
      if (found.length == 4) break;
    }
    return found;
  }

  List<Widget> _moreInfo(BuildContext context, {required bool swedish}) {
    final theme = Theme.of(context);
    String t(ContentLabel label) => label.of(swedish: swedish);
    Widget section(String title, List<String> lines) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelMedium),
          for (final line in lines)
            Text(line, style: theme.textTheme.bodySmall),
        ],
      ),
    );
    final response = solution.solution;
    final reason = coreLevelReasonText[solution.levelReason];
    final variants = [
      for (final variant in response.variants)
        if (variant.id != solution.variant?.id) t(variant.command),
    ];
    final tried = _tried(swedish: swedish);
    return [
      section(swedish ? 'Varför' : 'Why', [
        ?(reason == null ? null : t(reason)),
        for (final note in solution.notes) t(note),
      ]),
      if (response.risks.isNotEmpty || solution.risks.isNotEmpty)
        section(swedish ? 'Risker' : 'Risks', [
          for (final risk in solution.risks)
            '${t(risk.label)} (${_severity(risk.severity, swedish: swedish)})',
          for (final risk in response.risks) t(risk),
        ]),
      if (response.prerequisites.length > 1)
        section(swedish ? 'Förutsättningar' : 'Prerequisites', [
          for (final item in response.prerequisites) t(item),
        ]),
      if (solution.variant != null || variants.isNotEmpty)
        section(swedish ? 'Variant' : 'Variant', [
          if (solution.variant != null) t(solution.variant!.command),
          if (variants.isNotEmpty)
            '${swedish ? 'Andra' : 'Others'}: ${variants.join(', ')}',
        ]),
      if (solution.teamInstruction != null)
        section(swedish ? 'Grundlösningen' : 'The core solution', [
          t(solution.instruction),
        ]),
      if (response.evaluation != null)
        section(swedish ? 'Utvärderingsfråga' : 'Evaluation question', [
          t(response.evaluation!),
        ]),
      if (tried != null)
        section(swedish ? 'Tidigare erfarenheter' : 'Earlier experience', [
          tried,
        ]),
    ];
  }

  /// The team's earlier matches with this solution (§8.5), counted.
  String? _tried({required bool swedish}) {
    final mine = controller.analysis.eventId;
    final found = [
      for (final experience in controller.live.bank)
        if (experience.responseKey == solution.solution.id &&
            experience.eventId != mine)
          experience,
    ];
    if (found.isEmpty) return null;
    final counts = <String, int>{};
    for (final experience in found) {
      counts[experience.result] = (counts[experience.result] ?? 0) + 1;
    }
    return [
      swedish
          ? 'Provad i ${found.length} tidigare matcher'
          : 'Tried in ${found.length} earlier matches',
      for (final entry in coreEvaluationResults.entries)
        if (counts[entry.key] case final count?)
          '${entry.value.of(swedish: swedish)} $count',
    ].join(' · ');
  }
}

String _severity(String severity, {required bool swedish}) =>
    switch (severity) {
      'critical' => swedish ? 'kritisk' : 'critical',
      'situational' => swedish ? 'situationsberoende' : 'situational',
      _ => swedish ? 'hanterbar' : 'manageable',
    };
