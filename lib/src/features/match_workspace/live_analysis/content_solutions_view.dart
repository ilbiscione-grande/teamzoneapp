/// Match → Analysinnehåll → Lösningar (own solutions, E2 and E6): every
/// solution the analysis can suggest, by phase, marked TeamZone /
/// Klubbens / Lagets / Omskriven / Dold. With the right to change a level:
/// new, rewrite, take back, hide and show again – each saved as a new
/// version of that level's package. The club's level (E6) is there for
/// the club admin, and its solutions reach every team in the club.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_form.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_layer.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/team_solution_store.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

/// The phases in the order the list shows them.
const _phases = [
  'their_ball',
  'our_ball',
  'they_win',
  'they_lose',
  'set_piece',
  'shape',
];

const _origins = {
  SolutionOrigin.teamzone: ContentLabel('TeamZone', 'TeamZone'),
  SolutionOrigin.club: ContentLabel('Klubbens', "The club's"),
  SolutionOrigin.rewritten: ContentLabel('Omskriven', 'Rewritten'),
  SolutionOrigin.hidden: ContentLabel('Dold', 'Hidden'),
};

class ContentSolutionsView extends StatefulWidget {
  const ContentSolutionsView({
    super.key,
    required this.teamId,
    this.source,
    this.loadBase,
  });

  final String teamId;
  final ContentLibrarySource? source;
  final Future<Map<String, dynamic>> Function()? loadBase;

  @override
  State<ContentSolutionsView> createState() => _ContentSolutionsViewState();
}

class _ContentSolutionsViewState extends State<ContentSolutionsView> {
  late TeamSolutionStore _store = _storeAt('team');
  var _busy = false;
  String? _problem;

  TeamSolutionStore _storeAt(String scope) => TeamSolutionStore(
    teamId: widget.teamId,
    scope: scope,
    source: widget.source,
    loadBase: widget.loadBase,
  );

  bool get _club => _store.scope == 'club';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await _store.load();
      if (mounted) setState(() => _problem = null);
    } on ContentImportRejected {
      if (mounted) setState(() => _problem = 'denied');
    } catch (error) {
      AppErrors.caught('content_solutions.load', error);
      if (mounted) setState(() => _problem = 'offline');
    }
  }

  Future<void> _switch(String scope) async {
    setState(() {
      _store = _storeAt(scope);
      _busy = true;
    });
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  String get _savedText {
    final swedish = AppStrings.of(context).isSwedish;
    return _club
        ? (swedish
              ? 'Sparad för klubben. Gäller lagens nästa match.'
              : "Saved for the club. Applies from the teams' next match.")
        : (swedish
              ? 'Sparad. Gäller från nästa match.'
              : 'Saved. Applies from the next match.');
  }

  /// A list action: saved, or what went wrong, below.
  Future<void> _save(Map<String, dynamic> next, String done) async {
    final swedish = AppStrings.of(context).isSwedish;
    setState(() => _busy = true);
    final failed = await _store.store(next, swedish: swedish);
    if (!mounted) return;
    setState(() => _busy = false);
    _say(failed ?? done);
  }

  Future<void> _edit(SolutionDraft draft) async {
    final swedish = AppStrings.of(context).isSwedish;
    if (!_store.loaded) return;
    final saved = await openSolutionForm(
      context,
      content: _store.content,
      draft: draft,
      scope: _store.scope,
      onSave: (item) => _store.put(item, swedish: swedish),
    );
    if (!mounted) return;
    setState(() {});
    if (saved) _say(_savedText);
  }

  Future<void> _act(LayeredSolution solution) async {
    final swedish = AppStrings.of(context).isSwedish;
    final origin = solution.origin;
    final level = _club
        ? (swedish ? 'klubben' : 'the club')
        : (swedish ? 'laget' : 'the team');
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget item(String key, IconData icon, String text) => ListTile(
          key: Key('sol-act-$key'),
          leading: Icon(icon),
          title: Text(text),
          onTap: () => Navigator.pop(sheetContext, key),
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (origin != SolutionOrigin.hidden)
                item(
                  'rewrite',
                  Icons.edit_outlined,
                  origin == SolutionOrigin.own
                      ? (swedish ? 'Ändra' : 'Change')
                      : (swedish
                            ? 'Skriv om för $level'
                            : 'Rewrite for $level'),
                ),
              if (origin == SolutionOrigin.rewritten)
                item(
                  'restore',
                  Icons.restore,
                  swedish ? 'Återställ originalet' : 'Back to the original',
                ),
              if (origin != SolutionOrigin.own &&
                  origin != SolutionOrigin.hidden)
                item(
                  'hide',
                  Icons.visibility_off_outlined,
                  swedish ? 'Dölj för $level' : 'Hide for $level',
                ),
              if (origin == SolutionOrigin.hidden)
                item(
                  'show',
                  Icons.visibility_outlined,
                  swedish ? 'Visa igen' : 'Show',
                ),
              if (origin == SolutionOrigin.own)
                item(
                  'delete',
                  Icons.delete_outline,
                  swedish ? 'Ta bort' : 'Delete',
                ),
            ],
          ),
        );
      },
    );
    if (action == null || !mounted) return;
    final own = _store.ownOrNew(swedish: swedish);
    switch (action) {
      case 'rewrite':
        await _edit(SolutionDraft.fromJson(solution.json));
      case 'restore':
        await _save(
          removeSolution(own.json, solution.id),
          swedish ? 'Originalet gäller igen.' : 'The original applies again.',
        );
      case 'hide':
        await _save(
          hideSolution(own.json, solution.json, raise: !own.fresh),
          swedish ? 'Dold för $level.' : 'Hidden for $level.',
        );
      case 'show':
        await _save(
          showSolution(own.json, solution.id, below: solution.below),
          swedish ? 'Visas igen.' : 'Shown again.',
        );
      case 'delete':
        final sure = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(swedish ? 'Ta bort lösningen?' : 'Delete it?'),
            content: Text(
              swedish
                  ? 'Den föreslås inte i kommande matcher. Matcher som redan '
                        'använt den behåller sin historik.'
                  : 'It is not suggested in coming matches. Matches that used '
                        'it keep their history.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(swedish ? 'Avbryt' : 'Cancel'),
              ),
              FilledButton(
                key: const Key('sol-delete-confirm'),
                onPressed: () => Navigator.pop(context, true),
                child: Text(swedish ? 'Ta bort' : 'Delete'),
              ),
            ],
          ),
        );
        if (sure == true && mounted) {
          await _save(
            removeSolution(own.json, solution.id),
            swedish ? 'Borttagen.' : 'Deleted.',
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final store = _store;
    Widget body;
    if (_problem != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _problem == 'denied'
                ? (swedish
                      ? 'Lösningarna visas för den som analyserar lagets '
                            'matcher.'
                      : 'Shown to those who analyse the team\'s matches.')
                : (swedish
                      ? 'Kunde inte hämta lösningarna.'
                      : 'Could not load the solutions.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else if (!store.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final content = store.content;
      final solutions = store.solutions;
      String? phase(LayeredSolution solution) => content.areas
          .where((area) => area.id == solution.json['area'])
          .firstOrNull
          ?.situation;
      final phases = [
        for (final id in _phases)
          if (solutions.any((s) => phase(s) == id)) id,
      ];
      final may = store.may;
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          key: const Key('sol-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // E6: the club admin also writes the club's solutions.
            if (store.mayAt.contains('club'))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SegmentedButton<String>(
                  key: const Key('sol-scope'),
                  segments: [
                    ButtonSegment(
                      value: 'team',
                      label: Text(swedish ? 'Laget' : 'Team'),
                    ),
                    ButtonSegment(
                      value: 'club',
                      label: Text(swedish ? 'Klubben' : 'Club'),
                    ),
                  ],
                  selected: {store.scope},
                  onSelectionChanged: _busy
                      ? null
                      : (value) => unawaited(_switch(value.first)),
                ),
              ),
            Text(
              _club
                  ? (swedish
                        ? 'Klubbens lösningar gäller alla lag i klubben. Ett '
                              'lag kan skriva om dem för sig.'
                        : "The club's solutions apply to every team.")
                  : may
                  ? (swedish
                        ? 'Skriv egna lösningar eller skriv om TeamZones för '
                              'laget. Det gäller från nästa match.'
                        : 'Write your own solutions or rewrite TeamZone\'s '
                              'for the team. Applies from the next match.')
                  : (swedish
                        ? 'Lösningarna analysen kan föreslå. Den som planerar '
                              'matcherna kan ändra dem.'
                        : 'The solutions the analysis can suggest.'),
              style: theme.textTheme.bodyMedium,
            ),
            if (_busy) const LinearProgressIndicator(),
            if (may)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FilledButton.icon(
                  key: const Key('sol-new'),
                  icon: const Icon(Icons.add),
                  label: Text(swedish ? 'Ny lösning' : 'New solution'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_edit(SolutionDraft())),
                ),
              ),
            for (final id in phases) ...[
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 4),
                child: SituationHeading(situation: id),
              ),
              for (final solution in solutions)
                if (phase(solution) == id)
                  _row(solution, swedish, theme, may: may),
            ],
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(swedish ? 'Lösningar' : 'Solutions')),
      body: body,
    );
  }

  Widget _row(
    LayeredSolution solution,
    bool swedish,
    ThemeData theme, {
    required bool may,
  }) {
    final json = solution.json;
    String text(Object? label) =>
        label is Map ? '${label[swedish ? 'sv' : 'en'] ?? ''}' : '';
    final hidden =
        solution.origin == SolutionOrigin.hidden || json['hidden'] == true;
    final mine =
        solution.origin == SolutionOrigin.own ||
        solution.origin == SolutionOrigin.rewritten;
    final origin = solution.origin == SolutionOrigin.own
        ? (_club
              ? const ContentLabel('Klubbens', "The club's")
              : const ContentLabel('Lagets', "The team's"))
        : _origins[solution.origin]!;
    return ListTile(
      key: Key('sol-row-${solution.id}'),
      contentPadding: EdgeInsets.zero,
      enabled: !_busy,
      title: Text(
        text(json['command']),
        style: TextStyle(
          fontWeight: FontWeight.w800,
          decoration: hidden ? TextDecoration.lineThrough : null,
          color: hidden ? theme.colorScheme.onSurfaceVariant : null,
        ),
      ),
      subtitle: Text(text(json['name'])),
      trailing: Chip(
        key: Key('sol-origin-${solution.id}'),
        label: Text(origin.of(swedish: swedish)),
        visualDensity: VisualDensity.compact,
        backgroundColor: mine ? theme.colorScheme.primaryContainer : null,
      ),
      onTap: may ? () => unawaited(_act(solution)) : null,
    );
  }
}
