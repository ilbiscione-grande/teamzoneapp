/// The top of the Live Analysis 2.0 workspace, kept to one row
/// (2026-12-12: "för mycket plottrig information på den övre delen"):
/// score and minute, the block as a small menu, the half-time picture
/// and the sync as an icon. And the line above the solutions: open
/// Problem/Möjlighet and "Fler frågor", in place of rows of their own.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_picture.dart';

/// Past this minute no match is still on: the clock was left running.
const overdueMinute = 150;

class LiveTopBar extends StatelessWidget {
  const LiveTopBar({super.key, required this.controller});
  final LiveWorkspaceController controller;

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
          // Matchläge: the blocks work in the background, not as a form
          // to finish (§7).
          Expanded(
            child: controller.matchMode
                ? const SizedBox.shrink()
                : _BlockMenu(controller: controller),
          ),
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

/// The chosen block with how far it has come; a tap lists all three.
/// (Was a row of tabs: one more row, and cut-off names on a phone.)
class _BlockMenu extends StatelessWidget {
  const _BlockMenu({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final swedish = AppStrings.of(context).isSwedish;
    final progress = {
      for (final item in controller.result.progress) item.block.id: item,
    };
    final blocks = controller.content.blocks;
    final chosen = blocks
        .where((block) => block.id == controller.block)
        .firstOrNull;
    return Align(
      alignment: Alignment.centerRight,
      child: PopupMenuButton<String>(
        key: const Key('live2-blocks'),
        tooltip: swedish ? 'Välj block' : 'Choose block',
        onSelected: controller.chooseBlock,
        itemBuilder: (_) => [
          for (final block in blocks)
            CheckedPopupMenuItem<String>(
              key: Key('live2-block-${block.id}'),
              value: block.id,
              checked: block.id == controller.block,
              child: Text(_text(block, progress[block.id], swedish)),
            ),
        ],
        child: Container(
          height: 32,
          padding: const EdgeInsets.only(left: 12, right: 4),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  chosen == null
                      ? (swedish ? 'Block' : 'Block')
                      : _text(chosen, progress[chosen.id], swedish),
                  key: const Key('live2-block-chosen'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
              Icon(Icons.arrow_drop_down, color: scheme.onSecondaryContainer),
            ],
          ),
        ),
      ),
    );
  }

  String _text(ContentBlock block, BlockProgress? progress, bool sv) {
    final label = block.label.of(swedish: sv);
    if (progress == null || progress.relevant == 0) return label;
    return '$label ${progress.answered}/${progress.relevant}';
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
      controller.flags.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final flags = controller.flags;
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
