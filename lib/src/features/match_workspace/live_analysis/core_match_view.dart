/// T3.1 (2026-12-16): the tactical core's Matchläge laid out for the room
/// there is ([matchLayoutFor], the approved breakpoints). A phone shows
/// one track at a time with a switch; a tablet and a desktop show both
/// side by side; a wide desktop adds Tidigare beslut as a column. The
/// instructions in force are one row across the analysis's whole width.
/// Everything the coach did lives in the controller, so nothing is lost
/// when the window or the phone turns.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_ground_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_instruction_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_question_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_solution_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';

/// From this width of the analysis's own area Tidigare beslut has a
/// column of its own.
const pastColumnFrom = 1100.0;

class CoreMatchBody extends StatelessWidget {
  const CoreMatchBody({super.key, required this.controller, this.onReload});
  final CoreMatchController controller;

  /// Reads the match's content again (D4: after a version conflict).
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    final textScale = textScaleOf(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final layout = matchLayoutFor(box.biggest, textScale: textScale);
          final pastColumn =
              layout == MatchLayout.wide &&
              box.maxWidth / textScale >= pastColumnFrom;
          final body = switch (layout) {
            MatchLayout.compact => _compact(context),
            MatchLayout.short => _short(context),
            MatchLayout.medium ||
            MatchLayout.wide => _sideBySide(context, pastColumn: pastColumn),
          };
          return Column(
            key: Key('core-layout-${layout.name}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Top(
                controller: controller,
                pastButton: !pastColumn,
                trackSwitch: layout == MatchLayout.short,
              ),
              _Status(controller: controller, onReload: onReload),
              if (layout == MatchLayout.compact)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                  child: _TrackSwitch(controller: controller),
                ),
              CoreInstructionRow(controller: controller),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }

  /// A phone standing (§5.1): one track; the opened instruction first.
  Widget _compact(BuildContext context) {
    final track = controller.track;
    return ListView(
      key: const Key('core-body'),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      children: [
        if (controller.expanded != null) ...[
          CoreInstructionCard(controller: controller),
          const SizedBox(height: 8),
        ],
        ..._track(track),
      ],
    );
  }

  /// A phone lying: one track, the observations left and the solutions
  /// right, each scrolling on its own.
  Widget _short(BuildContext context) {
    final track = controller.track;
    return Row(
      key: const Key('core-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 6, 12),
            children: [
              CoreGroundCard(controller: controller, track: track),
              const SizedBox(height: 8),
              CoreQuestionCard(controller: controller, track: track),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(6, 4, 12, 12),
            children: [
              if (controller.expanded != null) ...[
                CoreInstructionCard(controller: controller),
                const SizedBox(height: 8),
              ],
              CoreSolutionPanel(controller: controller, track: track),
            ],
          ),
        ),
      ],
    );
  }

  /// A tablet or a desktop (§5.2–5.3): both tracks, each scrolling on
  /// its own; Tidigare beslut beside them when there is room.
  Widget _sideBySide(BuildContext context, {required bool pastColumn}) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    Widget column(String track) => ListView(
      key: Key('core-column-$track'),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 4),
          child: Row(
            children: [
              Icon(Icons.circle, size: 10, color: trackColor(track)),
              const SizedBox(width: 6),
              Text(
                trackName(track).of(swedish: swedish),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
        ),
        ..._track(track),
      ],
    );
    return Column(
      key: const Key('core-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.expanded != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: CoreInstructionCard(controller: controller),
            ),
          ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: 4),
              for (final track in tracks) Expanded(child: column(track)),
              if (pastColumn) ...[
                const VerticalDivider(width: 1),
                SizedBox(
                  width: 300,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(8, 4, 12, 16),
                    children: [CorePastDecisions(controller: controller)],
                  ),
                ),
              ] else
                const SizedBox(width: 4),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _track(String track) => [
    CoreGroundCard(controller: controller, track: track),
    const SizedBox(height: 8),
    CoreQuestionCard(controller: controller, track: track),
    const SizedBox(height: 12),
    CoreSolutionPanel(controller: controller, track: track),
  ];
}

class _TrackSwitch extends StatelessWidget {
  const _TrackSwitch({required this.controller});
  final CoreMatchController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    return SegmentedButton<String>(
      key: const Key('core-track-switch'),
      showSelectedIcon: false,
      segments: [
        for (final track in tracks)
          ButtonSegment(
            value: track,
            icon: Icon(Icons.circle, size: 10, color: trackColor(track)),
            label: Text(
              trackName(track).of(swedish: swedish),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {controller.track},
      onSelectionChanged: (value) => controller.track = value.first,
    );
  }
}

/// The base formation, the way to Tidigare beslut and the sync state.
class _Top extends StatelessWidget {
  const _Top({
    required this.controller,
    required this.pastButton,
    required this.trackSwitch,
  });
  final CoreMatchController controller;
  final bool pastButton, trackSwitch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final sync = controller.live.sync.state;
    final past = controller.past.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: CoreBaseFormation(controller: controller)),
          if (trackSwitch)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _TrackSwitch(controller: controller),
            ),
          if (pastButton)
            IconButton(
              key: const Key('core-past-button'),
              tooltip: swedish ? 'Tidigare beslut' : 'Earlier decisions',
              icon: Badge(
                isLabelVisible: past > 0,
                label: Text('$past'),
                child: const Icon(Icons.history),
              ),
              onPressed: () => showCorePastDecisions(context, controller),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Tooltip(
              message: switch (sync) {
                AnalysisSyncState.synced => swedish ? 'Synkat' : 'Synced',
                AnalysisSyncState.pending => swedish ? 'Skickar…' : 'Sending…',
                AnalysisSyncState.offline => 'Offline',
              },
              child: Icon(
                switch (sync) {
                  AnalysisSyncState.synced => Icons.cloud_done_outlined,
                  AnalysisSyncState.pending => Icons.cloud_upload_outlined,
                  AnalysisSyncState.offline => Icons.cloud_off_outlined,
                },
                key: const Key('core-sync'),
                size: 18,
                color: sync == AnalysisSyncState.offline
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Said only when something is off (D3–D4): the content is not yet
/// confirmed, or registrations wait for the match's content version.
class _Status extends StatelessWidget {
  const _Status({required this.controller, this.onReload});
  final CoreMatchController controller;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final parked = controller.live.sync.parked.length;
    final String? text = parked > 0
        ? (swedish
              ? '$parked registreringar väntar på matchens innehållsversion. '
                    'De sparas på enheten.'
              : '$parked registrations wait for the match\'s content '
                    'version. They are kept on the device.')
        : controller.unconfirmed
        ? (swedish
              ? 'Offline: appens eget innehåll används tills servern '
                    'bekräftat matchens version.'
              : 'Offline: the app\'s own content is used until the server '
                    'confirms the match\'s version.')
        : null;
    if (text == null) return const SizedBox.shrink();
    return Container(
      key: const Key('core-status'),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
          ),
          if (onReload != null)
            TextButton(
              key: const Key('core-reload'),
              onPressed: onReload,
              child: Text(swedish ? 'Hämta igen' : 'Reload'),
            ),
        ],
      ),
    );
  }
}
