/// The solutions at one level – the team's or the club's – as the server
/// has them (own solutions, E2–E6): read the layers, list them, and save a
/// change as a new version of that level's package through the import
/// (step 4b). Used by Analysinnehåll → Lösningar, the solution sheet in
/// the analysis (E4) and the review after the match (E5).
library;

import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_layer.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';

/// The levels a coach can write solutions at.
const solutionScopes = ['team', 'club'];

class TeamSolutionStore {
  TeamSolutionStore({
    required this.teamId,
    this.scope = 'team',
    ContentLibrarySource? source,
    Future<Map<String, dynamic>> Function()? loadBase,
  }) : _source = source ?? ContentLibraryFeature.source,
       _loadBase = loadBase ?? bundledContentJson;

  final String teamId;

  /// `team` or `club`.
  final String scope;
  final ContentLibrarySource _source;
  final Future<Map<String, dynamic>> Function() _loadBase;

  Map<String, dynamic>? _base;
  List<Map<String, dynamic>> _clubs = const [];
  Map<String, dynamic>? _own;
  AnalysisContent? _content;
  Set<String> _mayAt = const {};

  bool get loaded => _content != null;

  /// What the level's matches run on, this level's package included.
  AnalysisContent get content => _content!;

  /// Whether the user may change this level.
  bool get may => _mayAt.contains(scope);

  /// The levels the user may change.
  Set<String> get mayAt => _mayAt;

  /// Every solution, with where it comes from.
  List<LayeredSolution> get solutions => layeredSolutions([
    if (_base case final base?) (scope: 'global', json: base),
    if (scope == 'team')
      for (final club in _clubs) (scope: 'club', json: club),
  ], _own);

  /// The solution [id] as this level sees it.
  LayeredSolution? solution(String id) =>
      solutions.where((s) => s.id == id).firstOrNull;

  /// Reads the levels again. Throws [ContentImportRejected] when the user
  /// may not see them.
  Future<void> load() async {
    final library = await _source.list(teamId);
    final global = library.activeAt('global');
    final base = global.isEmpty
        ? await _loadBase()
        : await _source.export(global.first.id, teamId);
    final clubs = [
      for (final row in library.activeAt('club'))
        await _source.export(row.id, teamId),
    ];
    final mine = library.activeAt(scope);
    final own = mine.isEmpty
        ? null
        : scope == 'club'
        ? clubs.first
        : await _source.export(mine.first.id, teamId);
    _base = base;
    _clubs = clubs;
    _own = own;
    _mayAt = library.mayImport;
    // A club's solutions lie on TeamZone's; a team's on the club's too.
    _content = layerContent(base, [
      if (scope == 'team') ...clubs,
      ?own,
    ]).content;
  }

  /// This level's package to change: its own, or a new one.
  ({Map<String, dynamic> json, bool fresh}) ownOrNew({required bool swedish}) {
    final own = _own;
    if (own != null) return (json: own, fresh: false);
    final club = scope == 'club';
    return (
      json: newOwnPackage(
        scope: scope,
        key: club ? 'club.solutions' : 'team.$teamId'.toLowerCase(),
        title: club
            ? (swedish ? 'Klubbens lösningar' : "The club's solutions")
            : (swedish ? 'Lagets lösningar' : "The team's solutions"),
      ),
      fresh: true,
    );
  }

  /// Saves [item] (a solution) at this level.
  Future<String?> put(Map<String, dynamic> item, {required bool swedish}) {
    final own = ownOrNew(swedish: swedish);
    return store(
      putSolution(own.json, item, raise: !own.fresh),
      swedish: swedish,
    );
  }

  /// Saves [next] as this level's package: null when saved, else what
  /// went wrong, in the coach's words. Reads the levels again either way.
  Future<String?> store(
    Map<String, dynamic> next, {
    required bool swedish,
  }) async {
    final base = _base;
    if (base == null) return swedish ? 'Inte laddat än.' : 'Not loaded yet.';
    final check = layerContent(base, [
      if (scope == 'team') ..._clubs,
      next,
    ]).layers.last;
    if (check.issues.isNotEmpty) {
      AppErrors.caught(
        'content_solutions.check',
        StateError(check.issues.take(3).join('; ')),
      );
      return swedish
          ? 'Kunde inte sparas: ${check.issues.first}'
          : 'Could not be saved: ${check.issues.first}';
    }
    try {
      await _source.import(scope, teamId, next);
      await load();
      return null;
    } on ContentImportRejected catch (error) {
      try {
        await load();
      } catch (_) {}
      return switch (error.reason) {
        'analysis_content_version_exists' =>
          swedish
              ? 'Någon annan sparade samtidigt. Listan är uppdaterad – spara '
                    'igen.'
              : 'Someone else saved at the same time. Save again.',
        'analysis_content_forbidden' =>
          swedish
              ? (scope == 'club'
                    ? 'Du får inte ändra klubbens lösningar.'
                    : 'Du får inte ändra lagets lösningar.')
              : 'You may not change these solutions.',
        _ => [error.reason, ?error.detail].join(': '),
      };
    } catch (error) {
      AppErrors.caught('content_solutions.save', error);
      return swedish
          ? 'Kunde inte spara. Kontrollera anslutningen och försök igen.'
          : 'Could not save. Check the connection and try again.';
    }
  }
}
