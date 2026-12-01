import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

/// The club's contract templates; TeamZone's suggestions for a club that has
/// none.
class ContractTemplatesView extends StatefulWidget {
  const ContractTemplatesView({
    super.key,
    required this.clubId,
    required this.data,
    required this.onChanged,
  });
  final String clubId;
  final ClubContracts data;
  final Future<void> Function() onChanged;

  @override
  State<ContractTemplatesView> createState() => _ContractTemplatesViewState();
}

class _ContractTemplatesViewState extends State<ContractTemplatesView> {
  bool _busy = false;

  Future<void> _addSuggestions() async {
    final sv = AppStrings.of(context).isSwedish;
    setState(() => _busy = true);
    try {
      for (final t in suggestedContractTemplates) {
        await ContractsFeature.services.saveTemplate(
          widget.clubId,
          id: newContractId(),
          kind: t.kind,
          title: t.title,
          body: t.body,
        );
      }
      await widget.onChanged();
    } catch (error) {
      if (error is! ContractException) {
        AppErrors.caught('contracts.suggested_templates', error);
      }
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              error is ContractException
                  ? error.message(sv)
                  : (sv ? 'Det gick inte.' : 'That did not work.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([ContractTemplate? template]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _TemplateDialog(
        clubId: widget.clubId,
        template: template,
        swedish: AppStrings.of(context).isSwedish,
      ),
    );
    if (saved == true) await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final sv = AppStrings.of(context).isSwedish;
    final data = widget.data;
    final muted = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(
          sv
              ? 'En mall är avtalstexten med fält som fylls i för varje person, t.ex. {namn} och {ersättning}. Klubben ansvarar för innehållet; låt gärna någon kunnig granska mallen.'
              : 'A template is the contract text with fields filled in per person, e.g. {namn}. The club is responsible for the content.',
          style: muted,
        ),
        const SizedBox(height: 8),
        if (data.canEdit)
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('template-new'),
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.add),
                label: Text(sv ? 'Ny mall' : 'New template'),
              ),
              if (data.templates.isEmpty)
                OutlinedButton(
                  key: const Key('template-suggested'),
                  onPressed: _busy ? null : _addSuggestions,
                  child: Text(
                    sv
                        ? 'Lägg till TeamZones förslag'
                        : 'Add TeamZone\'s suggestions',
                  ),
                ),
            ],
          ),
        if (data.templates.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(sv ? 'Inga mallar ännu.' : 'No templates yet.'),
          ),
        for (final t in data.templates)
          Card(
            key: Key('template-${t.id}'),
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(t.title),
              subtitle: Text(
                [
                  contractKindLabel(t.kind, sv),
                  if (t.archived) sv ? 'arkiverad' : 'archived',
                ].join(' · '),
              ),
              trailing: data.canEdit ? const Icon(Icons.edit_outlined) : null,
              onTap: data.canEdit ? () => _edit(t) : null,
            ),
          ),
      ],
    );
  }
}

class _TemplateDialog extends StatefulWidget {
  const _TemplateDialog({
    required this.clubId,
    required this.swedish,
    this.template,
  });
  final String clubId;
  final bool swedish;
  final ContractTemplate? template;

  @override
  State<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends State<_TemplateDialog> {
  late final String _id = widget.template?.id ?? newContractId();
  late String _kind = widget.template?.kind ?? 'player';
  late bool _archived = widget.template?.archived ?? false;
  late final _title = TextEditingController(text: widget.template?.title);
  late final _body = TextEditingController(text: widget.template?.body);
  int? _savedRevision;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _insert(String placeholder) {
    final selection = _body.selection;
    final text = _body.text;
    final at = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    _body.value = TextEditingValue(
      text: text.replaceRange(at, end, placeholder),
      selection: TextSelection.collapsed(offset: at + placeholder.length),
    );
  }

  Future<void> _save() async {
    final sv = widget.swedish;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = sv ? 'Skriv ett namn.' : 'Enter a name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _savedRevision = await ContractsFeature.services.saveTemplate(
        widget.clubId,
        id: _id,
        kind: _kind,
        title: _title.text.trim(),
        body: _body.text,
        archived: _archived,
        expectedRevision: _savedRevision ?? widget.template?.revision,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (error is! ContractException) {
        AppErrors.caught('contracts.template_save', error);
      }
      if (mounted) {
        setState(
          () => _error = error is ContractException
              ? error.message(sv)
              : (sv ? 'Det gick inte att spara.' : 'Could not save.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    return AlertDialog(
      title: Text(
        widget.template == null
            ? (sv ? 'Ny mall' : 'New template')
            : (sv ? 'Mall' : 'Template'),
      ),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('template-title'),
                controller: _title,
                maxLength: 120,
                decoration: InputDecoration(labelText: sv ? 'Namn' : 'Name'),
              ),
              SegmentedButton<String>(
                segments: [
                  for (final kind in const ['player', 'leader', 'other'])
                    ButtonSegment(
                      value: kind,
                      label: Text(contractKindLabel(kind, sv)),
                    ),
                ],
                selected: {_kind},
                onSelectionChanged: (v) => setState(() => _kind = v.single),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final entry in contractPlaceholders.entries)
                    Tooltip(
                      message: entry.value,
                      child: ActionChip(
                        label: Text(entry.key),
                        onPressed: () => _insert(entry.key),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('template-body'),
                controller: _body,
                maxLength: 30000,
                minLines: 10,
                maxLines: 24,
                decoration: InputDecoration(
                  labelText: sv ? 'Avtalstext' : 'Contract text',
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (widget.template != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(sv ? 'Arkiverad' : 'Archived'),
                  subtitle: Text(
                    sv
                        ? 'Visas inte när nya kontrakt skapas.'
                        : 'Not offered for new contracts.',
                  ),
                  value: _archived,
                  onChanged: (v) => setState(() => _archived = v),
                ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        FilledButton(
          key: const Key('template-save'),
          onPressed: _busy ? null : _save,
          child: Text(sv ? 'Spara' : 'Save'),
        ),
      ],
    );
  }
}
