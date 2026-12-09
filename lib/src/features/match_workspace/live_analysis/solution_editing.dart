/// Opening the solution form from inside a match (own solutions, E4 and
/// E5): reads the team's levels as the server has them now, fills the form
/// from what [start] makes of them and saves to the team's package. The
/// match that is running keeps its locked content; the change applies from
/// the next match.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_form.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/team_solution_store.dart';

/// Opens the form for the team [teamId]; true when a solution was saved.
/// [start] gives the draft from the levels as they are, or null when there
/// is nothing to edit (the solution is gone since).
Future<bool> editTeamSolution(
  BuildContext context, {
  required String teamId,
  required SolutionDraft? Function(TeamSolutionStore store) start,
  ContentLibrarySource? source,
  Future<Map<String, dynamic>> Function()? loadBase,
}) async {
  final swedish = AppStrings.of(context).isSwedish;
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) =>
      messenger?.showSnackBar(SnackBar(content: Text(text)));
  final store = TeamSolutionStore(
    teamId: teamId,
    source: source,
    loadBase: loadBase,
  );
  try {
    await store.load();
  } catch (error) {
    AppErrors.caught('solution_editing.load', error);
    say(
      swedish
          ? 'Kunde inte hämta lagets lösningar. Försök igen.'
          : "Could not load the team's solutions. Try again.",
    );
    return false;
  }
  if (!context.mounted) return false;
  if (!store.may) {
    say(
      swedish
          ? 'Du får inte ändra lagets lösningar.'
          : "You may not change the team's solutions.",
    );
    return false;
  }
  final draft = start(store);
  if (draft == null) {
    say(
      swedish
          ? 'Lösningen finns inte längre i lagets innehåll.'
          : "The solution is no longer in the team's content.",
    );
    return false;
  }
  final saved = await openSolutionForm(
    context,
    content: store.content,
    draft: draft,
    onSave: (item) => store.put(item, swedish: swedish),
  );
  if (saved) {
    say(
      swedish
          ? 'Sparad för laget. Gäller från nästa match.'
          : 'Saved for the team. Applies from the next match.',
    );
  }
  return saved;
}
