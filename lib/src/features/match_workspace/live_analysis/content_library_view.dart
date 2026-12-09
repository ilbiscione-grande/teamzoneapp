/// Match → Analysinnehåll (Live Analysis 2.0, step 4b): the packages the
/// team's matches are analysed with – TeamZone's, the club's, the team's –
/// with import (checked on the device before it is sent), export as JSON
/// and going back to the level below.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/core/share/export_file.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_library.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_solutions_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';

/// A picked file: its name and text.
typedef PickedContentFile = ({String name, String text});

Future<PickedContentFile?> _pickJson() async {
  final pick = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
    withData: true,
  );
  final file = pick?.files.single;
  final bytes = file?.bytes;
  if (file == null || bytes == null) return null;
  return (name: file.name, text: utf8.decode(bytes, allowMalformed: true));
}

const _scopes = ['global', 'club', 'team'];

const _scopeNames = {
  'global': ContentLabel('TeamZone', 'TeamZone'),
  'club': ContentLabel('Klubbens', "The club's"),
  'team': ContentLabel('Lagets', "The team's"),
};

class ContentLibraryView extends StatefulWidget {
  const ContentLibraryView({
    super.key,
    required this.teamId,
    this.source,
    this.pickFile,
    this.loadBase,
  });

  final String teamId;
  final ContentLibrarySource? source;
  final Future<PickedContentFile?> Function()? pickFile;

  /// The bundled package's JSON (the base when TeamZone has none).
  final Future<Map<String, dynamic>> Function()? loadBase;

  @override
  State<ContentLibraryView> createState() => _ContentLibraryViewState();
}

class _ContentLibraryViewState extends State<ContentLibraryView> {
  ContentLibrary? _library;
  String? _problem;
  var _busy = false;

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
      if (mounted) {
        setState(() {
          _library = library;
          _problem = null;
        });
      }
    } on ContentImportRejected {
      if (mounted) setState(() => _problem = 'denied');
    } catch (error) {
      AppErrors.caught('content_library.list', error);
      if (mounted) setState(() => _problem = 'offline');
    }
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export(ContentPackageRow row) async {
    final swedish = AppStrings.of(context).isSwedish;
    try {
      final json = await _source.export(row.id, widget.teamId);
      final text = const JsonEncoder.withIndent('  ').convert(json);
      final saved = await saveExportFile(
        '${row.key}-${row.version}.json',
        Uint8List.fromList(utf8.encode(text)),
      );
      if (saved && mounted) _say(swedish ? 'Paketet sparat.' : 'Saved.');
    } catch (error) {
      AppErrors.caught('content_library.export', error);
      if (mounted) {
        _say(swedish ? 'Kunde inte exportera.' : 'Could not export.');
      }
    }
  }

  Future<void> _retire(ContentPackageRow row) async {
    final swedish = AppStrings.of(context).isSwedish;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(swedish ? 'Sluta använda paketet?' : 'Stop using it?'),
        content: Text(
          swedish
              ? '${row.title.of(swedish: true)} ${row.version} används inte i '
                    'nya analyser. Det som redan analyserats ändras inte, och '
                    'paketet finns kvar under Tidigare.'
              : '${row.title.of(swedish: false)} ${row.version} is not used '
                    'in new analyses. What was analysed is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(swedish ? 'Avbryt' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('content-retire-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(swedish ? 'Sluta använda' : 'Stop using'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await _source.retire(row.id);
      await _load();
    } catch (error) {
      AppErrors.caught('content_library.retire', error);
      if (mounted) _say(swedish ? 'Det gick inte.' : 'It did not work.');
    }
  }

  Future<void> _import(String scope) async {
    final swedish = AppStrings.of(context).isSwedish;
    final library = _library;
    if (library == null) return;
    final file = await (widget.pickFile ?? _pickJson)();
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    try {
      // What it is laid on: TeamZone's package (or the bundled one) and,
      // for a team package, the club's.
      final global = library.activeAt('global');
      final base = global.isEmpty
          ? await (widget.loadBase ?? bundledContentJson)()
          : await _source.export(global.first.id, widget.teamId);
      final below = [
        if (scope == 'team')
          for (final row in library.activeAt('club'))
            await _source.export(row.id, widget.teamId),
      ];
      final check = checkContentImport(
        file.text,
        scope: scope,
        base: base,
        below: below,
      );
      if (!mounted) return;
      // No progress bar under a dialog.
      setState(() => _busy = false);
      if (!check.ok) {
        await _showIssues(file.name, [
          for (final issue in check.issues.take(8)) '$issue',
        ]);
        return;
      }
      if (await _confirm(check, swedish) != true || !mounted) return;
      setState(() => _busy = true);
      await _source.import(
        scope,
        scope == 'global' ? null : widget.teamId,
        check.json!,
      );
      await _load();
      if (mounted) _say(swedish ? 'Paketet används nu.' : 'Now in use.');
    } on ContentImportRejected catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await _showIssues(file.name, [
        switch (error.reason) {
          'analysis_content_version_exists' =>
            swedish
                ? 'Den versionen finns redan. Höj versionsnumret i paketet.'
                : 'That version exists. Raise the version number.',
          'analysis_content_forbidden' =>
            swedish
                ? 'Du får inte importera på den nivån.'
                : 'You may not import at that level.',
          _ => error.reason,
        },
        if (error.detail != null) error.detail!,
      ]);
    } catch (error) {
      AppErrors.caught('content_library.import', error);
      if (mounted) {
        _say(swedish ? 'Kunde inte importera.' : 'Could not import.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showIssues(String name, List<String> lines) {
    final swedish = AppStrings.of(context).isSwedish;
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('content-import-issues'),
        title: Text(
          swedish ? '$name kan inte importeras' : '$name cannot be imported',
        ),
        content: SingleChildScrollView(child: Text(lines.join('\n'))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirm(ContentImportCheck check, bool swedish) {
    final json = check.json!;
    final package = json['package'] as Map;
    int count(String part) => (json[part] as List?)?.length ?? 0;
    final parts = [
      if (count('questions') > 0)
        '${count('questions')} ${swedish ? 'frågor' : 'questions'}',
      if (count('rules') > 0)
        '${count('rules')} ${swedish ? 'regler' : 'rules'}',
      if (count('responses') > 0)
        '${count('responses')} ${swedish ? 'lösningar' : 'solutions'}',
      if (count('principles') > 0)
        '${count('principles')} ${swedish ? 'principer' : 'principles'}',
    ];
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '${ContentLabel.fromJson(package['title']).of(swedish: swedish)} '
          '${package['version']}',
        ),
        content: Text(
          [
            if (parts.isNotEmpty) parts.join(', '),
            swedish
                ? 'Används i nya analyser från nu. Det som redan analyserats '
                      'ändras inte.'
                : 'Used in new analyses from now on. What was analysed is '
                      'kept.',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(swedish ? 'Avbryt' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('content-import-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(swedish ? 'Importera' : 'Import'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final library = _library;
    if (_problem != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _problem == 'denied'
                ? (swedish
                      ? 'Analysinnehållet visas för den som analyserar lagets '
                            'matcher.'
                      : 'Shown to those who analyse the team\'s matches.')
                : (swedish
                      ? 'Kunde inte hämta analysinnehållet.'
                      : 'Could not load the content.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (library == null) {
      return const Center(child: CircularProgressIndicator());
    }
    String date(DateTime? at) => at == null
        ? ''
        : '${at.year}-${at.month.toString().padLeft(2, '0')}-'
              '${at.day.toString().padLeft(2, '0')}';
    Widget row(ContentPackageRow row) => ListTile(
      key: Key('content-package-${row.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        '${row.title.of(swedish: swedish)} · ${row.version}',
        style: row.active ? const TextStyle(fontWeight: FontWeight.w700) : null,
      ),
      subtitle: Text(
        [
          row.active
              ? (swedish ? 'Används' : 'In use')
              : (swedish ? 'Tidigare' : 'Earlier'),
          date(row.importedAt),
          ?row.importedBy,
        ].where((text) => text.isNotEmpty).join(' · '),
      ),
      trailing: Wrap(
        children: [
          IconButton(
            key: Key('content-export-${row.id}'),
            tooltip: swedish ? 'Exportera' : 'Export',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => unawaited(_export(row)),
          ),
          if (row.active && library.mayImport.contains(row.scope))
            IconButton(
              key: Key('content-retire-${row.id}'),
              tooltip: swedish ? 'Sluta använda' : 'Stop using',
              icon: const Icon(Icons.archive_outlined),
              onPressed: () => unawaited(_retire(row)),
            ),
        ],
      ),
    );
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('content-library'),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            swedish
                ? 'Analysen bygger på TeamZones innehåll. Klubbens och lagets '
                      'paket läggs ovanpå: egna frågor, lösningar, principer '
                      'och kommandon.'
                : 'The analysis runs on TeamZone\'s content, with the '
                      'club\'s and the team\'s packages on top.',
            style: theme.textTheme.bodyMedium,
          ),
          // Own solutions (step E2): every solution, and the team's own.
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              key: const Key('content-solutions'),
              icon: const Icon(Icons.lightbulb_outline),
              label: Text(swedish ? 'Lösningar' : 'Solutions'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ContentSolutionsView(
                    teamId: widget.teamId,
                    source: widget.source,
                    loadBase: widget.loadBase,
                  ),
                ),
              ),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          for (final scope in _scopes) ...[
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: Text(
                _scopeNames[scope]!.of(swedish: swedish),
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (scope == 'global' && library.activeAt('global').isEmpty)
              Text(
                swedish
                    ? 'Exempelpaketet som följer med appen.'
                    : 'The example package that comes with the app.',
              ),
            for (final package in library.packages)
              if (package.scope == scope) row(package),
            if (library.mayImport.contains(scope))
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: Key('content-import-$scope'),
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(swedish ? 'Importera paket' : 'Import package'),
                  onPressed: _busy ? null : () => unawaited(_import(scope)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
