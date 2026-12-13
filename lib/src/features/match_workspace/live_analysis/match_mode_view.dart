/// Matchläge (2026-12-13), the default: the same analysis as Fördjupat,
/// shown for a coach without a match analyst. Observe, act, evaluate –
/// in a glance of a few seconds, with one hand. Two question tracks in
/// fixed places, one box in the middle (the instruction in force or one
/// recommendation), and the bar at the thumb. No headings, no progress,
/// no percentage, nothing overdue.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_focus.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_track.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';

/// Below this height, with the middle box shown, only the stronger track
/// shows: nothing has to scroll (§7).
const smallScreenHeight = 480.0;

class MatchModeBody extends StatelessWidget {
  const MatchModeBody({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final questions = controller.trackQuestions;
    final active = MatchActive.active(controller);
    final recommendation = controller.recommendation;
    // A new recommendation under the instruction in force only where no
    // instruction is in force yet.
    final busyAreas = {for (final item in active) '${item.detail['area']}'};
    final showRecommendation =
        recommendation != null &&
        !busyAreas.contains(recommendation.response.area);
    final middle = active.isNotEmpty || showRecommendation;
    return LayoutBuilder(
      builder: (context, constraints) {
        var shown = tracks;
        if (middle && constraints.maxHeight < smallScreenHeight) {
          final us = questions[trackUs]?.score ?? -1;
          final them = questions[trackThem]?.score ?? -1;
          shown = [if (us >= them) trackUs else trackThem];
        }
        // The tracks on top, always in the same place; the middle box
        // fixed above the bar, so Använd and the evaluation are in reach
        // without scrolling, whatever the questions' length.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                key: const Key('mm-body'),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                children: [
                  for (final track in shown) ...[
                    MatchTrack(
                      controller: controller,
                      track: track,
                      suggestion: questions[track],
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!middle)
                    // Nothing to use yet: Fler still lists what fits, and
                    // the coach's own instruction.
                    Align(
                      alignment: Alignment.centerRight,
                      child: _MoreSolutions(controller: controller),
                    ),
                ],
              ),
            ),
            if (middle)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * 0.6,
                ),
                child: SingleChildScrollView(
                  key: const Key('mm-middle'),
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (active.isNotEmpty)
                        MatchActive(controller: controller),
                      // Beside an instruction in force: one row, so the
                      // questions keep their place (§4: not all at once).
                      if (showRecommendation && active.isNotEmpty)
                        MatchNextRecommendation(
                          controller: controller,
                          solution: recommendation,
                        )
                      else if (showRecommendation)
                        MatchRecommendation(
                          controller: controller,
                          solution: recommendation,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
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
