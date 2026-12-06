/// Earlier similar situations on a solution (Live Analysis 2.0, step 3c):
/// one line on the card, the rest in its sheet. Small numbers say so; the
/// words never claim a change caused an outcome (§18).
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experience_match.dart';

/// "Tidigare liknande: 4 fungerade · 1 delvis · 1 inte".
String experienceCounts(ExperienceSummary summary, {required bool swedish}) => [
  if (summary.working > 0)
    swedish ? '${summary.working} fungerade' : '${summary.working} worked',
  if (summary.partly > 0)
    swedish ? '${summary.partly} delvis' : '${summary.partly} partly',
  if (summary.notWorking > 0)
    swedish ? '${summary.notWorking} inte' : '${summary.notWorking} not',
  if (summary.tests == 0)
    swedish
        ? '${summary.notFullyTested} ej fullt testade'
        : '${summary.notFullyTested} not fully tested',
].join(' · ');

/// The line on the card, or nothing.
class ExperienceLine extends StatelessWidget {
  const ExperienceLine({super.key, required this.summary});
  final ExperienceSummary? summary;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(
            Icons.history,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              [
                experienceCounts(summary, swedish: swedish),
                if (summary.small && summary.tests > 0)
                  swedish ? 'litet underlag' : 'small basis',
              ].join(' · '),
              key: const Key('live2-experience-line'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The sheet's section: counts, what went well, problems, and how
/// uncertain it is.
class ExperienceSection extends StatelessWidget {
  const ExperienceSection({super.key, required this.summary});
  final ExperienceSummary? summary;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Text(text, style: theme.textTheme.labelMedium),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('live2-experience'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            swedish
                ? 'Tidigare liknande situationer'
                : 'Earlier similar situations',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          if (summary.tests > 0) ...[
            Text(
              swedish
                  ? 'Fungerade: ${summary.working}'
                  : 'Worked: ${summary.working}',
            ),
            Text(
              swedish
                  ? 'Fungerade delvis: ${summary.partly}'
                  : 'Partly: ${summary.partly}',
            ),
            Text(
              swedish
                  ? 'Fungerade inte: ${summary.notWorking}'
                  : 'Did not work: ${summary.notWorking}',
            ),
          ],
          if (summary.notFullyTested > 0)
            Text(
              swedish
                  ? '${summary.notFullyTested} ej fullvärdigt testade '
                        '(genomförandet brast eller för lite underlag)'
                  : '${summary.notFullyTested} not fully tested '
                        '(not carried out, or too little to go on)',
              style: muted,
            ),
          if (summary.successes.isNotEmpty) ...[
            title(swedish ? 'Sågs när det fungerade' : 'Seen when it worked'),
            for (final label in summary.successes)
              Text('• ${label.of(swedish: swedish)}'),
          ],
          if (summary.problems.isNotEmpty) ...[
            title(swedish ? 'Tidigare problem' : 'Earlier problems'),
            for (final label in summary.problems)
              Text('• ${label.of(swedish: swedish)}'),
          ],
          if (summary.executionProblems > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                swedish
                    ? 'Genomförandet har brustit ${summary.executionProblems} '
                          'gånger – kan vara ett träningsbehov.'
                    : 'Carried out poorly ${summary.executionProblems} times '
                          '– may be a training need.',
                style: muted,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              summary.small
                  ? (swedish
                        ? 'Litet underlag: läs det som en fingervisning.'
                        : 'Small basis: take it as a hint.')
                  : (swedish
                        ? 'Samband i tid, inte bevisad orsak.'
                        : 'Linked in time, not a proven cause.'),
              key: const Key('live2-experience-note'),
              style: muted,
            ),
          ),
        ],
      ),
    );
  }
}
