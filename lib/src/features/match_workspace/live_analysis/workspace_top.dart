/// The top of the Live Analysis 2.0 workspace, kept to one row
/// (2026-12-12: "för mycket plottrig information på den övre delen"):
/// score and minute, the block as a small menu, the half-time picture
/// and the sync as an icon. And the line above the solutions: open
/// Problem/Möjlighet and "Fler frågor", in place of rows of their own.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';

import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_deep_tabs.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_picture.dart';

/// Past this minute no match is still on: the clock was left running.
const overdueMinute = 150;

class LiveTopBar extends StatelessWidget {
  const LiveTopBar({
    super.key,
    required this.controller,
    this.deepMenu = false,
  });
  final LiveWorkspaceController controller;

  /// Fördjupat on a narrow screen: the area tabs as a menu here.
  final bool deepMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final match = controller.match;
    final overdue = (match.minute ?? 0) >= overdueMinute;
    final shared = SharedMatchHead.of(context);
    // Synced is the normal case: an icon is enough. Words only when
    // something waits or is off.
    final (icon, text) = switch (controller.sync.state) {
      AnalysisSyncState.synced => (Icons.cloud_done_outlined, null),
      AnalysisSyncState.pending => (Icons.cloud_upload_outlined, null),
      AnalysisSyncState.offline => (Icons.cloud_off_outlined, 'Offline'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
      child: Row(
        children: [
          // Narrow phones: the score and minute shrink, never overflow.
          if (!shared)
            Flexible(
              child: Text(
                [
                  '${match.us}–${match.them}',
                  // A match never ended in Rapportering keeps counting
                  // (2026-12-09: 361'): say so instead of the minute.
                  if (overdue)
                    swedish ? 'Klockan går' : 'Clock running'
                  else if (match.minute != null)
                    "${match.minute! + 1}'",
                ].join(' · '),
                key: const Key('live2-header'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
          const SizedBox(width: 8),
          // No blocks and no counters (2026-12-14): the analysis follows
          // what we know, not the clock.
          const Spacer(),
          // Fördjupat on a phone: the area tabs as one menu (2026-12-14).
          if (deepMenu) DeepTabMenu(controller: controller),
          // Matchläge ⇄ Fördjupat (2026-12-13), on this device.
          IconButton(
            key: const Key('live2-mode'),
            tooltip: controller.matchMode
                ? (swedish ? 'Fördjupat läge' : 'In-depth mode')
                : (swedish ? 'Matchläge' : 'Match mode'),
            icon: Icon(
              controller.matchMode
                  ? Icons.manage_search_outlined
                  : Icons.bolt_outlined,
            ),
            onPressed: () =>
                unawaited(controller.setMatchMode(!controller.matchMode)),
          ),
          // Step 4a: the half-time picture with the three messages.
          IconButton(
            key: const Key('live2-picture'),
            tooltip: swedish ? 'Matchbild och budskap' : 'Match picture',
            icon: const Icon(Icons.summarize_outlined),
            onPressed: () => unawaited(
              showMatchPicture(
                context,
                controller,
                PictureScope.halfTime(match.period ?? 1),
              ),
            ),
          ),
          Tooltip(
            message: switch (controller.sync.state) {
              AnalysisSyncState.synced => swedish ? 'Synkat' : 'Synced',
              AnalysisSyncState.pending => swedish ? 'Skickar…' : 'Sending…',
              AnalysisSyncState.offline => 'Offline',
            },
            child: Icon(
              icon,
              key: const Key('live2-sync'),
              size: 18,
              color: text == null
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.error,
            ),
          ),
          if (text != null) ...[
            const SizedBox(width: 4),
            Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// The line above the solutions: "Lösningar", the open Problem/Möjlighet
/// they answer (the tick marks one dealt with), and "Fler frågor" once
/// the block's share is asked.
class SolutionsHeading extends StatelessWidget {
  const SolutionsHeading({
    super.key,
    required this.controller,
    this.label = true,
  });
  final LiveWorkspaceController controller;

  /// False when there are no solutions under it.
  final bool label;

  static bool needed(LiveWorkspaceController controller) =>
      _areaFlags(controller).isNotEmpty;

  /// A chosen situation has its own band (2026-12-14): only area flags
  /// here.
  static List<AnalysisItem> _areaFlags(LiveWorkspaceController controller) => [
    for (final flag in controller.flags)
      if (flag.detail['situation'] == null) flag,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final flags = _areaFlags(controller);
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      key: const Key('live2-solutions-heading'),
      children: [
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (label)
                Text(swedish ? 'Lösningar' : 'Solutions', style: muted),
              for (final flag in flags) ...[
                if (label) Text('·', style: muted),
                InputChip(
                  key: Key('live2-flag-${flag.id}'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: Icon(
                    flag.detail['type'] == 'problem'
                        ? Icons.report_problem_outlined
                        : Icons.lightbulb_outline,
                    size: 16,
                  ),
                  label: Text(flag.label(swedish: swedish)),
                  deleteIcon: const Icon(Icons.check, size: 16),
                  deleteButtonTooltipMessage: swedish ? 'Klart' : 'Dealt with',
                  onDeleted: controller.canEdit
                      ? () => unawaited(controller.resolve(flag))
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
