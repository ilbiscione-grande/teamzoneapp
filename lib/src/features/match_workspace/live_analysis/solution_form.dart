/// Writing a solution (own solutions, step E3): area, command, name and
/// instruction, then what it builds on, what confirms it and when it does
/// not fit – picked from the package's questions, no JSON. The card as it
/// will look is on top, with when it shows. Pops the package item to save.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_answer_picker.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

/// Saves a package item: null when saved, else what went wrong, in the
/// coach's words.
typedef SolutionSave = Future<String?> Function(Map<String, dynamic> item);

/// Opens the form for [draft]. It saves with [onSave] and closes only when
/// that worked (2026-12-09: a save that failed after the form had closed
/// lost the coach's solution); true when saved.
Future<bool> openSolutionForm(
  BuildContext context, {
  required AnalysisContent content,
  required SolutionDraft draft,
  required SolutionSave onSave,
  String scope = 'team',
}) async =>
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SolutionForm(
          content: content,
          draft: draft,
          scope: scope,
          onSave: onSave,
        ),
      ),
    ) ??
    false;

class SolutionForm extends StatefulWidget {
  const SolutionForm({
    super.key,
    required this.content,
    required this.draft,
    required this.onSave,
    this.scope = 'team',
  });

  final AnalysisContent content;
  final SolutionDraft draft;
  final SolutionSave onSave;
  final String scope;

  @override
  State<SolutionForm> createState() => _SolutionFormState();
}

class _SolutionFormState extends State<SolutionForm> {
  SolutionDraft get _draft => widget.draft;
  late final _command = TextEditingController(text: _draft.command);
  late final _name = TextEditingController(text: _draft.name);
  late final _instruction = TextEditingController(text: _draft.instruction);
  late final _why = TextEditingController(text: _draft.why);
  late final _risk = TextEditingController(text: _draft.risk);
  var _tried = false;
  var _saving = false;
  String? _failed;

  @override
  void dispose() {
    for (final controller in [_command, _name, _instruction, _why, _risk]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _read() {
    _draft
      ..command = _command.text
      ..name = _name.text
      ..instruction = _instruction.text
      ..why = _why.text
      ..risk = _risk.text;
  }

  Future<void> _pick(
    AnswerPicks picks,
    String title, {
    String? question,
    bool blocks = false,
  }) async {
    final result = await pickSolutionAnswers(
      context,
      widget.content,
      title: title,
      current: picks,
      question: question,
    );
    if (result == null || !mounted) return;
    setState(() {
      if (blocks) _draft.touchBlocks();
      if (result.$2.isEmpty) {
        picks.remove(result.$1);
      } else {
        picks[result.$1] = result.$2;
      }
    });
  }

  String _answers(String question, Set<String> values, bool swedish) {
    final found = widget.content.question(question);
    if (found == null) return values.join(', ');
    return [
      for (final answer in found.allAnswers)
        if (values.contains(answer.id)) answer.label.of(swedish: swedish),
    ].join(swedish ? ' eller ' : ' or ');
  }

  String _label(String question, bool swedish) =>
      widget.content.question(question)?.label.of(swedish: swedish) ?? question;

  Future<void> _save() async {
    final swedish = AppStrings.of(context).isSwedish;
    _read();
    final issues = checkDraft(_draft, widget.content);
    setState(() => _tried = true);
    if (issues.any((issue) => issue.blocking)) return;
    if (issues.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            issues.map((issue) => issue.of(swedish: swedish)).join('\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(swedish ? 'Ändra' : 'Change'),
            ),
            FilledButton(
              key: const Key('sol-save-anyway'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(swedish ? 'Spara ändå' : 'Save anyway'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    final id = _draft.id ?? newSolutionId(widget.scope, _draft.command);
    setState(() {
      _saving = true;
      _failed = null;
    });
    String? failed;
    try {
      failed = await widget.onSave(_draft.toJson(id: id));
    } catch (_) {
      failed = swedish ? 'Kunde inte spara.' : 'Could not save.';
    }
    if (!mounted) return;
    if (failed == null) {
      Navigator.of(context).pop(true);
      return;
    }
    // Stays open with what was written.
    setState(() {
      _saving = false;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final content = widget.content;
    _read();
    final issues = [
      ...(_tried ? checkDraft(_draft, content) : const <DraftIssue>[]),
      if (_failed case final failed?) DraftIssue('save', failed, failed),
    ];

    Widget field(
      String key,
      TextEditingController controller,
      String label, {
      int lines = 1,
      int? max,
      bool caps = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        key: Key('sol-$key'),
        controller: controller,
        minLines: lines,
        // Grows with the text: a field that scrolls itself takes the
        // swipe meant for the form.
        maxLines: lines == 1 ? 1 : null,
        maxLength: max,
        textCapitalization: caps
            ? TextCapitalization.characters
            : TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );

    Widget picks(
      String key,
      String title,
      String hint,
      AnswerPicks picks, {
      bool blocks = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          Text(
            hint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          for (final entry in picks.entries)
            ListTile(
              key: Key('sol-$key-${entry.key}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(_label(entry.key, swedish)),
              subtitle: Text(
                _answers(entry.key, entry.value, swedish),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () => unawaited(
                _pick(picks, title, question: entry.key, blocks: blocks),
              ),
              trailing: IconButton(
                key: Key('sol-$key-remove-${entry.key}'),
                tooltip: swedish ? 'Ta bort' : 'Remove',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  if (blocks) _draft.touchBlocks();
                  picks.remove(entry.key);
                }),
              ),
            ),
          if (blocks && _draft.keepsBlocks)
            Text(
              swedish
                  ? 'Ett villkor som inte kan visas här behålls.'
                  : 'A condition that cannot be shown here is kept.',
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('sol-add-$key'),
              icon: const Icon(Icons.add),
              label: Text(swedish ? 'Lägg till svar' : 'Add answer'),
              onPressed: () => unawaited(_pick(picks, title, blocks: blocks)),
            ),
          ),
        ],
      ),
    );

    final area = content.areas.where((a) => a.id == _draft.area).firstOrNull;
    final shows = [
      for (final entry in _draft.requires.entries)
        _answers(entry.key, entry.value, swedish),
      if (_draft.kept.isNotEmpty) (swedish ? 'mer' : 'more'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _draft.isNew
              ? (swedish ? 'Ny lösning' : 'New solution')
              : (swedish ? 'Skriv om lösning' : 'Rewrite solution'),
        ),
      ),
      body: ListView(
        key: const Key('sol-form'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // The card as it will look in the analysis.
          Card(
            key: const Key('sol-preview'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (area?.situation case final situation?)
                    SituationHeading(situation: situation),
                  Text(
                    _command.text.trim().isEmpty
                        ? (swedish ? 'KOMMANDO' : 'COMMAND')
                        : _command.text.trim().toUpperCase(),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (_name.text.trim().isNotEmpty) Text(_name.text.trim()),
                  const SizedBox(height: 6),
                  Text(
                    shows.isEmpty
                        ? (swedish
                              ? 'Visas när: välj svar under Bygger på'
                              : 'Shows when: pick answers under Builds on')
                        : '${swedish ? 'Visas när' : 'Shows when'}: '
                              '${shows.join(' + ')}',
                    key: const Key('sol-shows-when'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            swedish ? 'Spelfas och område' : 'Phase and area',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in content.areas)
                ChoiceChip(
                  key: Key('sol-area-${item.id}'),
                  label: Text(item.label.of(swedish: swedish)),
                  selected: item.id == _draft.area,
                  onSelected: (_) => setState(() => _draft.area = item.id),
                ),
            ],
          ),
          field(
            'command',
            _command,
            swedish ? 'Kommando (det ni ropar)' : 'Command (what you call)',
            max: 24,
            caps: true,
          ),
          field('name', _name, swedish ? 'Namn' : 'Name', max: maxSolutionText),
          field(
            'instruction',
            _instruction,
            swedish ? 'Instruktion' : 'Instruction',
            lines: 3,
            max: maxSolutionText,
          ),
          field(
            'why',
            _why,
            swedish ? 'Varför (valfritt)' : 'Why (optional)',
            max: maxSolutionText,
          ),
          picks(
            'requires',
            swedish ? 'Bygger på' : 'Builds on',
            swedish
                ? 'Svaren som ska stämma. Alla måste vara sedda för Rekommenderad.'
                : 'The answers that must hold. All seen for Recommended.',
            _draft.requires,
          ),
          picks(
            'verify',
            swedish ? 'Bekräftas av (valfritt)' : 'Confirmed by (optional)',
            swedish
                ? 'Svar att kontrollera innan ni väljer den.'
                : 'Answers to check before choosing it.',
            _draft.verify,
          ),
          picks(
            'blocks',
            swedish
                ? 'Passar inte om (valfritt)'
                : 'Does not fit if (optional)',
            swedish
                ? 'Svar som gör att den inte föreslås.'
                : 'Answers that keep it from being suggested.',
            _draft.blocks,
            blocks: true,
          ),
          field(
            'risk',
            _risk,
            swedish ? 'Risk (valfritt)' : 'Risk (optional)',
            max: maxSolutionText,
          ),
          if (issues.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                issues.map((issue) => issue.of(swedish: swedish)).join('\n'),
                key: const Key('sol-issues'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            swedish
                ? 'Gäller från nästa match. En pågående match behåller sitt '
                      'innehåll.'
                : 'Applies from the next match. A match under way keeps its '
                      'content.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('sol-save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _saving ? null : () => unawaited(_save()),
            child: _saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(swedish ? 'Spara' : 'Save'),
          ),
        ],
      ),
    );
  }
}
