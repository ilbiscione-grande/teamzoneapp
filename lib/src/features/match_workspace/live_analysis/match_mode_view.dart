/// Matchläge (2026-12-13), the default: the same analysis as Fördjupat,
/// shown for a coach without a match analyst. Observe, act, evaluate –
/// in a glance of a few seconds, with one hand. Two question tracks in
/// fixed places, one box in the middle (the instruction in force or one
/// recommendation), and the bar at the thumb. No headings, no progress,
/// no percentage, nothing overdue.
///
/// Responsive (R2–R3, 2026-12-13): the room decides the layout
/// ([matchLayoutFor]), never the kind of device, and a bigger screen
/// never asks more: still two questions and one recommendation. The
/// space shows what a phone keeps behind a tap.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_focus.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_path.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_side.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_track.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_focus.dart';

/// Below this height, with the middle box shown, only the stronger track
/// shows: nothing has to scroll (§7).
const smallScreenHeight = 480.0;

/// From this height the match picture on a wide screen is open, answers
/// and all.
const pictureOpenFrom = 720.0;

class MatchModeBody extends StatefulWidget {
  const MatchModeBody({super.key, required this.controller, this.bar});
  final LiveWorkspaceController controller;

  /// The button bar: at the bottom, or under the centre on a wide screen.
  final Widget? bar;

  @override
  State<MatchModeBody> createState() => _MatchModeBodyState();
}

class _MatchModeBodyState extends State<MatchModeBody> {
  // A track keeps a half-tapped multi-answer when the layout changes
  // (a window resized, a phone turned).
  final _keys = {
    trackUs: GlobalKey(debugLabel: 'mm-track-us'),
    trackThem: GlobalKey(debugLabel: 'mm-track-them'),
  };

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final textScale = textScaleOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final parts = _Parts(controller, _keys);
        final layout = matchLayoutFor(
          constraints.biggest,
          textScale: textScale,
        );
        final bar = widget.bar;
        final body = switch (layout) {
          MatchLayout.compact => _compact(parts, constraints),
          MatchLayout.short => _short(
            parts,
            threeColumns: constraints.maxWidth / textScale >= shortFrom,
          ),
          MatchLayout.medium => _medium(parts),
          MatchLayout.wide => _wide(parts, constraints, bar),
        };
        return KeyedSubtree(
          key: Key('mm-layout-${layout.name}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The coach's chosen situation, above everything, in the
              // same place on every screen.
              if (controller.focus != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: FocusBand(controller: controller),
                ),
              Expanded(child: body),
              if (bar != null && layout != MatchLayout.wide) bar,
            ],
          ),
        );
      },
    );
  }

  /// A phone: as M3–M5, unchanged.
  Widget _compact(_Parts parts, BoxConstraints constraints) {
    var shown = tracks;
    if (parts.middle && constraints.maxHeight < smallScreenHeight) {
      final us = parts.questions[trackUs]?.score ?? -1;
      final them = parts.questions[trackThem]?.score ?? -1;
      shown = [if (us >= them) trackUs else trackThem];
    }
    // The tracks on top, always in the same place; the middle box fixed
    // above the bar, so Använd and the evaluation are in reach without
    // scrolling, whatever the questions' length.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('mm-body'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            children: [
              for (final track in shown) ...[
                parts.track(track),
                const SizedBox(height: 8),
              ],
              // The match picture in one line, on a phone too (2026-12-14).
              MatchPictureLine(controller: parts.controller),
              if (!parts.middle)
                // Nothing to use yet: Fler still lists what fits, and the
                // coach's own instruction.
                Align(
                  alignment: Alignment.centerRight,
                  child: _MoreSolutions(controller: parts.controller),
                ),
            ],
          ),
        ),
        if (parts.middle)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.6),
            child: SingleChildScrollView(
              key: const Key('mm-middle'),
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: parts.middleBox(oneRow: true),
            ),
          ),
      ],
    );
  }

  /// Low and wide (a lying phone): three columns, each scrolling alone,
  /// so the second track is never cut off.
  /// With nothing in the middle the two tracks share the width.
  Widget _short(_Parts parts, {required bool threeColumns}) {
    // Too narrow for three (bigger text): the stronger track beside the
    // middle box, as a phone does with little height.
    var shown = tracks;
    if (!threeColumns && parts.middle) {
      final us = parts.questions[trackUs]?.score ?? -1;
      final them = parts.questions[trackThem]?.score ?? -1;
      shown = [if (us >= them) trackUs else trackThem];
    }
    return Row(
      key: const Key('mm-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final track in shown)
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  parts.track(track),
                  if (!parts.middle && track == shown.last)
                    Align(
                      alignment: Alignment.centerRight,
                      child: _MoreSolutions(controller: parts.controller),
                    ),
                ],
              ),
            ),
          ),
        if (parts.middle)
          Expanded(
            child: SingleChildScrollView(
              key: const Key('mm-middle'),
              padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
              child: parts.middleBox(oneRow: true),
            ),
          ),
      ],
    );
  }

  /// A standing tablet: the tracks side by side, the instruction and the
  /// recommendation side by side right under them – the main work in one
  /// place, no gap to the bottom (2026-12-13) – then the match picture.
  Widget _medium(_Parts parts) => ListView(
    key: const Key('mm-body'),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    children: [
      parts.tracksSideBySide(),
      const SizedBox(height: 12),
      if (parts.middle)
        // Fixed slots: the instruction left, the recommendation right,
        // so neither moves when the other comes or goes.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: parts.activeItems.isEmpty
                  ? const SizedBox.shrink()
                  : MatchActive(controller: parts.controller),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: parts.showRecommendation
                  ? MatchRecommendation(
                      controller: parts.controller,
                      solution: parts.recommendation!,
                    )
                  : parts.path != null
                  ? MatchPath(
                      controller: parts.controller,
                      solution: parts.path!,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        )
      else
        Align(
          alignment: Alignment.centerRight,
          child: _MoreSolutions(controller: parts.controller),
        ),
      const SizedBox(height: 12),
      MatchPictureLine(controller: parts.controller),
    ],
  );

  /// Room for it all: the tracks and the match picture in the centre, the
  /// work on the right – instructions in force first, the recommendation
  /// under them, then (lower, scrolling on its own) the alternatives and
  /// the decisions made earlier.
  Widget _wide(_Parts parts, BoxConstraints constraints, Widget? bar) {
    final rightWidth = (constraints.maxWidth * 0.3).clamp(340.0, 420.0);
    final centreWidth = constraints.maxWidth - rightWidth - 1;
    final pictureOpen = constraints.maxHeight >= pictureOpenFrom;
    final controller = parts.controller;
    return Row(
      key: const Key('mm-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (centreWidth >= 560)
                      parts.tracksSideBySide()
                    else
                      for (final track in tracks) ...[
                        parts.track(track),
                        const SizedBox(height: 8),
                      ],
                    const SizedBox(height: 12),
                    MatchPictureLine(controller: controller, open: pictureOpen),
                  ],
                ),
              ),
              ?bar,
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        SizedBox(
          width: rightWidth,
          child: LayoutBuilder(
            builder: (context, right) => Column(
              key: const Key('mm-right'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The work first, never pushed away by history.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: right.maxHeight * 0.7),
                  child: SingleChildScrollView(
                    key: const Key('mm-middle'),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in parts.activeItems) ...[
                          MatchActive(controller: controller, item: item),
                          const SizedBox(height: 8),
                        ],
                        if (parts.showRecommendation)
                          MatchRecommendation(
                            controller: controller,
                            solution: parts.recommendation!,
                          )
                        else if (parts.path != null)
                          MatchPath(
                            controller: controller,
                            solution: parts.path!,
                          ),
                        if (!parts.middle) const _NothingNow(),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    key: const Key('mm-secondary'),
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    children: [
                      MatchAlternatives(controller: controller),
                      MatchPastDecisions(controller: controller),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// What every layout places: the tracks and the middle box.
class _Parts {
  _Parts(this.controller, this.keys)
    : groups = controller.trackGroups,
      questions = controller.trackQuestions,
      activeItems = MatchActive.active(controller),
      recommendation = controller.recommendation {
    // A new recommendation under the instruction in force only where no
    // instruction is in force yet.
    final busyAreas = {
      for (final item in activeItems) '${item.detail['area']}',
    };
    showRecommendation =
        recommendation != null &&
        !busyAreas.contains(recommendation!.response.area);
    // The way towards a solution only where no recommendation stands:
    // one thing at a time (2026-12-14).
    path = showRecommendation ? null : pathToSolution(controller);
  }

  final LiveWorkspaceController controller;
  final Map<String, GlobalKey> keys;
  final Map<String, TrackGroup> groups;
  final Map<String, QuestionSuggestion> questions;
  final List<AnalysisItem> activeItems;
  final SolutionSuggestion? recommendation;
  late final bool showRecommendation;
  late final SolutionSuggestion? path;

  bool get middle =>
      activeItems.isNotEmpty || showRecommendation || path != null;

  Widget track(String track) => MatchTrack(
    key: keys[track],
    controller: controller,
    track: track,
    group: groups[track] ?? TrackGroup.empty,
  );

  Widget tracksSideBySide() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: track(trackUs)),
      const SizedBox(width: 12),
      Expanded(child: track(trackThem)),
    ],
  );

  /// The instruction in force over the recommendation. With [oneRow] a
  /// recommendation beside an instruction is one row, so the questions
  /// keep their place (§4: not all at once).
  Widget middleBox({required bool oneRow}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (activeItems.isNotEmpty) MatchActive(controller: controller),
      if (showRecommendation && activeItems.isNotEmpty && oneRow)
        MatchNextRecommendation(
          controller: controller,
          solution: recommendation!,
        )
      else if (showRecommendation)
        MatchRecommendation(controller: controller, solution: recommendation!)
      // On a phone the instruction in force keeps the room: the way
      // towards a solution only shows when nothing is in force.
      else if (path != null && activeItems.isEmpty)
        MatchPath(controller: controller, solution: path!),
    ],
  );
}

class _MoreSolutions extends StatelessWidget {
  const _MoreSolutions({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    key: const Key('mm-more-solutions'),
    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    icon: const Icon(Icons.list_alt_outlined, size: 18),
    label: Text(
      Localizations.localeOf(context).languageCode == 'sv'
          ? 'Lösningar'
          : 'Solutions',
    ),
    onPressed: () => showMatchSolutionsSheet(context, controller, null),
  );
}

/// The right column with nothing to do: said quietly, so the empty space
/// is not taken for something missing.
class _NothingNow extends StatelessWidget {
  const _NothingNow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Text(
        Localizations.localeOf(context).languageCode == 'sv'
            ? 'Ingen instruktion eller rekommendation just nu.'
            : 'No instruction or recommendation right now.',
        key: const Key('mm-nothing'),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
