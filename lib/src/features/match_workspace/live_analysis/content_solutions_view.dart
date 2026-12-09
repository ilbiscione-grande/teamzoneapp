/// Match → Analysinnehåll → Lösningar (own solutions, step E2): every
/// solution the team's analysis can suggest, by phase, marked TeamZone /
/// Klubbens / Lagets / Omskriven / Dold. With the right to plan matches:
/// new, rewrite, take back, hide and show again – each saved as a new
/// version of the team's package through the import (step 4b).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_form.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_layer.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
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
  SolutionOrigin.own: ContentLabel('Lagets', "The team's"),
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
  Map<String, dynamic>? _base;
  List<Map<String, dynamic>> _clubs = const [];
  Map<String, dynamic>? _own;
  AnalysisContent? _content;
  var _may = false;
  var _busy = false;
  String? _problem;

  ContentLibrarySource get _source =>
      widget.source ?? ContentLibraryFeature.source;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final library = await _source.list(widget.teamId);
      final global = library.activeAt('global');
      final base = global.isEmpty
          ? await (widget.loadBase ?? bundledContentJson)()
          : await _source.export(global.first.id, widget.teamId);
      final clubs = [
        for (final row in library.activeAt('club'))
          await _source.export(row.id, widget.teamId),
      ];
      final teams = library.activeAt('team');
      final own = teams.isEmpty
          ? null
          : await _source.export(teams.first.id, widget.teamId);
      final content = layerContent(base, [...clubs, ?own]).content;
      if (!mounted) return;
      setState(() {
        _base = base;
        _clubs = clubs;
        _own = own;
        _content = content;
        _may = library.mayImport.contains('team');
        _problem = null;
      });
    } on ContentImportRejected {
      if (mounted) setState(() => _problem = 'denied');
    } catch (error) {
      AppErrors.caught('content_solutions.load', error);
      if (mounted) setState(() => _problem = 'offline');
    }
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  /// The team's package to change: its own, or a new one.
  ({Map<String, dynamic> json, bool fresh}) get _ownOrNew {
    final own = _own;
    if (own != null) return (json: own, fresh: false);
    return (
      json: newOwnPackage(
        scope: 'team',
        key: 'team.${widget.teamId}'.toLowerCase(),
        title: AppStrings.of(context).isSwedish
            ? 'Lagets lösningar'
            : "The team's solutions",
      ),
      fresh: true,
    );
  }

  /// Saves [next] as the team's package: null when saved, else what went
  /// wrong, in the coach's words.
  Future<String?> _store(Map<String, dynamic> next) async {
    final swedish = AppStrings.of(context).isSwedish;
    final base = _base;
    if (base == null) return swedish ? 'Inte laddat än.' : 'Not loaded yet.';
    final check = layerContent(base, [..._clubs, next]).layers.last;
    if (check.issues.isNotEmpty) {
      AppErrors.caught(
        'content_solutions.check',
        StateError(check.issues.take(3).join('; ')),
      );
      return swedish
          ? 'Kunde inte sparas: ${check.issues.first}'
          : 'Could not be saved: ${check.issues.first}';
    }
    setState(() => _busy = true);
    try {
      await _source.import('team', widget.teamId, next);
      await _load();
      return null;
    } on ContentImportRejected catch (error) {
      await _load();
      return switch (error.reason) {
        'analysis_content_version_exists' =>
          swedish
              ? 'Någon annan sparade samtidigt. Listan är uppdaterad – spara '
                    'igen.'
              : 'Someone else saved at the same time. Save again.',
        'analysis_content_forbidden' =>
          swedish
              ? 'Du får inte ändra lagets lösningar.'
              : "You may not change the team's solutions.",
        _ => [error.reason, ?error.detail].join(': '),
      };
    } catch (error) {
      AppErrors.caught('content_solutions.save', error);
      return swedish
          ? 'Kunde inte spara. Kontrollera anslutningen och försök igen.'
          : 'Could not save. Check the connection and try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A list action: saved, or what went wrong, below.
  Future<void> _save(Map<String, dynamic> next, String done) async {
    final failed = await _store(next);
    if (mounted) _say(failed ?? done);
  }

  Future<void> _edit(SolutionDraft draft) async {
    final swedish = AppStrings.of(context).isSwedish;
    final content = _content;
    if (content == null) return;
    final saved = await openSolutionForm(
      context,
      content: content,
      draft: draft,
      // The team's package as it is when saving: after a version clash
      // the list is read again, and the next try builds on that.
      onSave: (item) {
        final own = _ownOrNew;
        return _store(putSolution(own.json, item, raise: !own.fresh));
      },
    );
    if (saved && mounted) {
      _say(
        swedish
            ? 'Sparad. Gäller från nästa match.'
            : 'Saved. Applies from the next match.',
      );
    }
  }

  Future<void> _act(LayeredSolution solution) async {
    final swedish = AppStrings.of(context).isSwedish;
    final origin = solution.origin;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget item(String key, IconData icon, String sv, String en) =>
            ListTile(
              key: Key('sol-act-$key'),
              leading: Icon(icon),
              title: Text(swedish ? sv : en),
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
                  origin == SolutionOrigin.own ? 'Ändra' : 'Skriv om för laget',
                  origin == SolutionOrigin.own ? 'Change' : 'Rewrite',
                ),
              if (origin == SolutionOrigin.rewritten)
                item(
                  'restore',
                  Icons.restore,
                  'Återställ originalet',
                  'Back to the original',
                ),
              if (origin != SolutionOrigin.own &&
                  origin != SolutionOrigin.hidden)
                item(
                  'hide',
                  Icons.visibility_off_outlined,
                  'Dölj för laget',
                  'Hide for the team',
                ),
              if (origin == SolutionOrigin.hidden)
                item('show', Icons.visibility_outlined, 'Visa igen', 'Show'),
              if (origin == SolutionOrigin.own)
                item('delete', Icons.delete_outline, 'Ta bort', 'Delete'),
            ],
          ),
        );
      },
    );
    if (action == null || !mounted) return;
    final own = _ownOrNew;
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
          swedish ? 'Dold för laget.' : 'Hidden for the team.',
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
    final content = _content;
    final base = _base;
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
    } else if (content == null || base == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final solutions = layeredSolutions([
        (scope: 'global', json: base),
        for (final club in _clubs) (scope: 'club', json: club),
      ], _own);
      String? phase(LayeredSolution solution) => content.areas
          .where((area) => area.id == solution.json['area'])
          .firstOrNull
          ?.situation;
      final phases = [
        for (final id in _phases)
          if (solutions.any((s) => phase(s) == id)) id,
      ];
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          key: const Key('sol-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              _may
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
            if (_may)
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
                if (phase(solution) == id) _row(solution, swedish, theme),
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

  Widget _row(LayeredSolution solution, bool swedish, ThemeData theme) {
    final json = solution.json;
    String text(Object? label) =>
        label is Map ? '${label[swedish ? 'sv' : 'en'] ?? ''}' : '';
    final hidden = solution.origin == SolutionOrigin.hidden;
    final mine =
        solution.origin == SolutionOrigin.own ||
        solution.origin == SolutionOrigin.rewritten;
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
        label: Text(_origins[solution.origin]!.of(swedish: swedish)),
        visualDensity: VisualDensity.compact,
        backgroundColor: mine ? theme.colorScheme.primaryContainer : null,
      ),
      onTap: _may ? () => unawaited(_act(solution)) : null,
    );
  }
}
