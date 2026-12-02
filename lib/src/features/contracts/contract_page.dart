import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/contracts/contract_benefits.dart';
import 'package:teamzone_app/src/features/contracts/contract_files.dart';
import 'package:teamzone_app/src/features/contracts/contract_history.dart';
import 'package:teamzone_app/src/features/contracts/contract_overview.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:teamzone_app/src/features/contracts/contract_text.dart';

/// One contract. An existing one opens as an overview with its status,
/// files and history; Redigera opens the fields, and for a signed contract
/// asks first and keeps why in the history (product owner, 2026-12-02). A
/// new contract opens in the fields. Read only for the board's readers and
/// when the package has ended.
class ContractPage extends StatefulWidget {
  const ContractPage({
    super.key,
    required this.clubId,
    required this.club,
    this.contractId,
  });
  final String clubId;

  /// The club's people, teams and templates.
  final ClubContracts club;

  /// Null for a new contract.
  final String? contractId;

  static Future<void> open(
    BuildContext context, {
    required String clubId,
    required ClubContracts club,
    String? contractId,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ContractPage(clubId: clubId, club: club, contractId: contractId),
    ),
  );

  @override
  State<ContractPage> createState() => _ContractPageState();
}

class _ContractPageState extends State<ContractPage> {
  late final String _id = widget.contractId ?? newContractId();
  Contract? _contract;
  bool _loading = true, _busy = false;
  late bool _editing = widget.contractId == null;

  /// Why a signed contract is changed, asked when editing starts.
  String? _reason;
  String? _error;
  List<String> _benefits = const [];

  String? _personId, _teamId, _templateId, _period;
  String _kind = 'player';
  late DateTime _startsOn = DateTime.now();
  DateTime? _endsOn;
  final _title = TextEditingController();
  final _role = TextEditingController();
  final _amount = TextEditingController();
  final _terms = TextEditingController();
  final _body = TextEditingController();
  final _notes = TextEditingController();

  bool get _canEdit => widget.club.canEdit && _contract?.state != 'terminated';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_title, _role, _amount, _terms, _body, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.contractId == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final contract = await ContractsFeature.services.get(widget.contractId!);
      if (!mounted) return;
      setState(() {
        _apply(contract);
        _loading = false;
      });
    } catch (error) {
      if (error is! ContractException) AppErrors.caught('contract.get', error);
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _message(error);
        });
      }
    }
  }

  void _apply(Contract c) {
    _contract = c;
    _personId = c.personId;
    _kind = c.kind;
    _teamId = widget.club.teams.containsKey(c.teamId) ? c.teamId : null;
    _templateId = c.templateId;
    _startsOn = c.startsOn;
    _endsOn = c.endsOn;
    _period = c.compensationPeriod;
    _title.text = c.title;
    _role.text = c.roleTitle;
    _amount.text = c.compensationKr?.toString() ?? '';
    _terms.text = c.terms;
    _body.text = c.body;
    _notes.text = c.notes ?? '';
    _benefits = c.benefits;
  }

  bool get _sv => AppStrings.of(context).isSwedish;

  String _message(Object error) => error is ContractException
      ? error.message(_sv)
      : (_sv ? 'Det gick inte. Försök igen.' : 'That did not work.');

  void _say(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  /// Runs [action] and reloads the contract.
  Future<bool> _run(String operation, Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      final contract = await ContractsFeature.services.get(_id);
      if (mounted) setState(() => _apply(contract));
      return true;
    } catch (error) {
      if (error is! ContractException) AppErrors.caught(operation, error);
      if (mounted) setState(() => _error = _message(error));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  ContractPerson? get _person =>
      widget.club.people.where((p) => p.personId == _personId).firstOrNull;

  void _pickPerson(String? personId) {
    setState(() {
      _personId = personId;
      final person = _person;
      if (person == null) return;
      if (_contract == null) {
        _kind = person.isLeader ? 'leader' : 'player';
        final role = person.roles
            .where((r) => r.role == (person.isLeader ? 'leader' : 'player'))
            .firstOrNull;
        _teamId ??= role?.teamId;
        if (_title.text.isEmpty) {
          _title.text = person.isLeader ? 'Ledaravtal' : 'Spelaravtal';
        }
      }
    });
  }

  /// The chosen template with this contract's facts filled in.
  void _fillFromTemplate() {
    final template = widget.club.templates
        .where((t) => t.id == _templateId)
        .firstOrNull;
    if (template == null) return;
    _body.text = fillContractTemplate(
      template.body,
      club: widget.club.clubName,
      name: _person?.name ?? _contract?.name ?? '',
      role: _role.text.trim(),
      team: widget.club.teams[_teamId] ?? '',
      startsOn: _startsOn,
      endsOn: _endsOn,
      compensationKr: int.tryParse(_amount.text.trim()),
      compensationPeriod: _period,
      terms: _terms.text,
      benefits: _benefits,
    );
    setState(() {});
  }

  Future<void> _save() async {
    final amount = _amount.text.trim().isEmpty
        ? null
        : int.tryParse(_amount.text.trim());
    if (_personId == null || _title.text.trim().isEmpty) {
      setState(
        () => _error = _sv
            ? 'Välj person och skriv en rubrik.'
            : 'Pick a person and enter a title.',
      );
      return;
    }
    final saved = await _run('contract.save', () async {
      await ContractsFeature.services.save(
        widget.clubId,
        ContractDraft(
          id: _id,
          personId: _personId!,
          kind: _kind,
          title: _title.text.trim(),
          teamId: _teamId,
          roleTitle: _role.text.trim(),
          startsOn: _startsOn,
          endsOn: _endsOn,
          compensationKr: amount,
          compensationPeriod: amount == null ? null : (_period ?? 'month'),
          terms: _terms.text.trim(),
          body: _body.text,
          templateId: _templateId,
          notes: _notes.text.trim(),
          benefits: _benefits,
        ),
        _contract?.revision,
        reason: _reason,
      );
    });
    if (saved && mounted) {
      setState(() {
        _editing = false;
        _reason = null;
      });
      _say(_sv ? 'Sparat.' : 'Saved.');
    }
  }

  /// A draft opens at once; a signed contract asks first, and why.
  Future<void> _startEditing() async {
    final contract = _contract!;
    if (contract.state == 'draft') {
      setState(() => _editing = true);
      return;
    }
    final sv = _sv;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _EditSignedDialog(swedish: sv),
    );
    if (reason == null || !mounted) return;
    setState(() {
      _editing = true;
      _reason = reason.isEmpty ? null : reason;
    });
  }

  void _cancelEditing() => setState(() {
    _apply(_contract!);
    _editing = false;
    _reason = null;
    _error = null;
  });

  /// Förläng: a new draft from this contract, opened in its place.
  Future<void> _extend() async {
    final contract = _contract!;
    final sv = _sv;
    final from = contract.endsOn!.add(const Duration(days: 1));
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sv ? 'Förläng avtalet?' : 'Extend the contract?'),
        content: Text(
          sv
              ? 'Ett nytt utkast skapas för ${contract.name} från ${contractDate(from, sv)}, lika långt som det här avtalet och med samma ersättning, förmåner och villkor. Du ser över det och markerar det som signerat när det är påskrivet.'
              : 'A new draft is made for ${contract.name} from ${contractDate(from, sv)}, as long as this contract and with the same pay, benefits and terms. Review it and mark it signed once it is signed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(sv ? 'Avbryt' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('contract-extend-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(sv ? 'Skapa utkast' : 'Make draft'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final newId = newContractId();
    String? made;
    final ok = await _run(
      'contract.extend',
      () async =>
          made = await ContractsFeature.services.extend(contract.id, newId),
    );
    if (ok && made != null && mounted) _openOther(made!, replace: true);
  }

  void _openOther(String contractId, {bool replace = false}) {
    final route = MaterialPageRoute<void>(
      builder: (_) => ContractPage(
        clubId: widget.clubId,
        club: widget.club,
        contractId: contractId,
      ),
    );
    final navigator = Navigator.of(context);
    replace ? navigator.pushReplacement(route) : navigator.push(route);
  }

  Future<DateTime?> _pickDay(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime.now().add(const Duration(days: 3650)),
  );

  Future<void> _setState(String state) async {
    final contract = _contract!;
    final guardian = state == 'signed' && contract.needsGuardian;
    if (guardian && await _askGuardianSigned(contract) != true) return;
    if (!mounted) return;
    DateTime? day;
    if (state != 'draft') {
      day = await _pickDay(DateTime.now());
      if (day == null) return;
    }
    await _run(
      'contract.state',
      () => ContractsFeature.services.setState(
        contract.id,
        contract.revision,
        state,
        day,
        guardianSigned: guardian,
      ),
    );
  }

  /// A minor's contract: has a guardian signed it too?
  Future<bool?> _askGuardianSigned(Contract contract) {
    final sv = _sv;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          sv
              ? 'Har en vårdnadshavare skrivit under?'
              : 'Has a guardian signed?',
        ),
        content: Text(
          sv
              ? '${contract.name} är under 18 år när avtalet börjar. Avtalet gäller bara om en vårdnadshavare också har skrivit under.'
              : '${contract.name} is under 18 when the contract starts. It only holds if a guardian has signed it too.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(sv ? 'Inte än' : 'Not yet'),
          ),
          FilledButton(
            key: const Key('contract-guardian-signed'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              sv
                  ? 'Ja, vårdnadshavare har skrivit under'
                  : 'Yes, a guardian signed',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete() async {
    final contract = _contract!;
    final sv = _sv;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sv ? 'Ta bort utkastet?' : 'Delete the draft?'),
        content: Text(
          sv
              ? 'Utkastet och dess filer tas bort för gott.'
              : 'The draft and its files are deleted for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(sv ? 'Avbryt' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('contract-delete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(sv ? 'Ta bort' : 'Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await ContractsFeature.services.delete(contract.id, contract.revision);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (error is! ContractException) {
        AppErrors.caught('contract.delete', error);
      }
      if (mounted) setState(() => _error = _message(error));
    }
  }

  Future<void> _generatePdf() async {
    final contract = _contract!;
    if (contract.body.trim().isEmpty) {
      setState(
        () => _error = _sv
            ? 'Fyll i avtalstexten från en mall och spara först.'
            : 'Fill in the text from a template and save first.',
      );
      return;
    }
    final ok = await _run('contract.pdf', () async {
      final bytes = await buildContractPdf(
        club: widget.club.clubName,
        title: contract.title,
        body: contract.body,
        kind: contract.kind,
      );
      await ContractsFeature.services.upload(
        contract.id,
        fileId: newContractId(),
        kind: 'generated',
        name: '${contract.title} - ${contract.name}.pdf',
        mimeType: 'application/pdf',
        bytes: bytes,
      );
    });
    if (ok && mounted) {
      _say(
        _sv
            ? 'Avtalet är skapat som PDF. Öppna det för att skriva ut eller dela.'
            : 'The contract is a PDF now. Open it to print or share.',
      );
    }
  }

  Future<void> _uploadSigned(String kind) async {
    final picked = await pickContractFile(context);
    if (picked == null || !mounted) return;
    final ok = await _run(
      'contract.upload',
      () => ContractsFeature.services.upload(
        _contract!.id,
        fileId: newContractId(),
        kind: kind,
        name: picked.name,
        mimeType: picked.mimeType,
        bytes: picked.bytes,
      ),
    );
    if (ok && mounted) _say(_sv ? 'Filen är uppladdad.' : 'File uploaded.');
  }

  @override
  Widget build(BuildContext context) {
    final sv = _sv;
    final contract = _contract;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          contract == null
              ? (widget.contractId == null
                    ? (sv ? 'Nytt kontrakt' : 'New contract')
                    : (sv ? 'Kontrakt' : 'Contract'))
              : '${contract.name} · ${contract.title}',
        ),
        actions: [
          if (_canEdit && _editing) ...[
            if (contract != null)
              TextButton(
                key: const Key('contract-cancel'),
                onPressed: _busy ? null : _cancelEditing,
                child: Text(sv ? 'Avbryt' : 'Cancel'),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                key: const Key('contract-save'),
                onPressed: _busy || _loading ? null : _save,
                child: Text(sv ? 'Spara' : 'Save'),
              ),
            ),
          ] else if (_canEdit && contract != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                key: const Key('contract-edit'),
                onPressed: _busy ? null : _startEditing,
                icon: const Icon(Icons.edit_outlined),
                label: Text(sv ? 'Redigera' : 'Edit'),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      key: const Key('contract-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (_editing) ...[
                  if (contract != null && contract.state != 'draft')
                    _editingNotice(sv),
                  ..._fields(sv),
                ] else if (contract != null) ...[
                  _statusCard(contract, sv),
                  ContractOverview(contract: contract, swedish: sv),
                  ..._links(contract, sv),
                ],
                if (contract != null && !_editing) ...[
                  const Divider(height: 32),
                  ContractFilesSection(
                    files: contract.files,
                    canEdit: _canEdit && !_busy,
                    swedish: sv,
                    onDelete: (file) => _run(
                      'contract.file_delete',
                      () => ContractsFeature.services.deleteFile(file.id),
                    ),
                    actions: [
                      OutlinedButton.icon(
                        key: const Key('contract-generate-pdf'),
                        onPressed: _canEdit && !_busy ? _generatePdf : null,
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: Text(sv ? 'Skapa PDF' : 'Make PDF'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('contract-upload-signed'),
                        onPressed: _canEdit && !_busy
                            ? () => _uploadSigned('signed')
                            : null,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: Text(
                          sv
                              ? 'Ladda upp signerat avtal'
                              : 'Upload signed contract',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _canEdit && !_busy
                            ? () => _uploadSigned('attachment')
                            : null,
                        icon: const Icon(Icons.attach_file),
                        label: Text(sv ? 'Bilaga' : 'Attachment'),
                      ),
                    ],
                  ),
                  const Divider(height: 32),
                  ContractHistorySection(
                    versions: contract.versions,
                    swedish: sv,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _editingNotice(bool sv) => Card(
    key: const Key('contract-editing-signed'),
    margin: const EdgeInsets.only(bottom: 12),
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: ListTile(
      leading: const Icon(Icons.history_edu_outlined),
      title: Text(
        sv
            ? 'Du redigerar ett signerat avtal. Ändringen sparas i versionshistoriken.'
            : 'You are editing a signed contract. The change is kept in the version history.',
      ),
      subtitle: _reason == null
          ? null
          : Text('${sv ? 'Anledning' : 'Reason'}: $_reason'),
    ),
  );

  /// The contract this one extends and the drafts or contracts extending it.
  List<Widget> _links(Contract c, bool sv) {
    String span(DateTime from, DateTime? to) =>
        '${contractDate(from, sv)} – ${to == null ? (sv ? 'tills vidare' : 'open-ended') : contractDate(to, sv)}';
    return [
      if (c.extendedFrom != null)
        ListTile(
          key: const Key('contract-extended-from'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history),
          title: Text(
            sv ? 'Förlänger ett tidigare avtal' : 'Extends an earlier contract',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openOther(c.extendedFrom!),
        ),
      for (final e in c.extensions)
        ListTile(
          key: Key('contract-extension-${e.id}'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.update),
          title: Text(
            '${sv ? 'Förlängning' : 'Extension'} · '
            '${contractStatusLabel(e.state == 'draft' ? 'draft' : 'upcoming', sv)}',
          ),
          subtitle: Text(span(e.startsOn, e.endsOn)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openOther(e.id),
        ),
    ];
  }

  Widget _statusCard(Contract c, bool sv) {
    final editable = widget.club.canEdit && !_busy;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                contractStatusLabel(c.status, sv),
                if (c.signedOn != null)
                  '${sv ? 'signerat' : 'signed'} ${contractDate(c.signedOn!, sv)}',
                if (c.terminatedOn != null)
                  '${sv ? 'avslutat' : 'terminated'} ${contractDate(c.terminatedOn!, sv)}',
              ].join(' · '),
              key: const Key('contract-status'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (c.state != 'draft' && !c.hasSignedFile)
              Text(
                sv
                    ? 'Det signerade avtalet är inte uppladdat.'
                    : 'The signed contract is not uploaded.',
              ),
            Wrap(
              spacing: 8,
              children: [
                if (c.state == 'draft') ...[
                  FilledButton.tonal(
                    key: const Key('contract-sign'),
                    onPressed: editable ? () => _setState('signed') : null,
                    child: Text(sv ? 'Markera som signerat' : 'Mark signed'),
                  ),
                  TextButton(
                    key: const Key('contract-delete'),
                    onPressed: editable ? _delete : null,
                    child: Text(sv ? 'Ta bort utkast' : 'Delete draft'),
                  ),
                ],
                if (c.state == 'signed') ...[
                  if (c.canExtend)
                    FilledButton.tonal(
                      key: const Key('contract-extend'),
                      onPressed: editable ? _extend : null,
                      child: Text(sv ? 'Förläng' : 'Extend'),
                    ),
                  TextButton(
                    key: const Key('contract-terminate'),
                    onPressed: editable ? () => _setState('terminated') : null,
                    child: Text(sv ? 'Avsluta i förtid' : 'Terminate'),
                  ),
                  TextButton(
                    onPressed: editable ? () => _setState('draft') : null,
                    child: Text(sv ? 'Tillbaka till utkast' : 'Back to draft'),
                  ),
                ],
                if (c.state == 'terminated')
                  TextButton(
                    onPressed: editable ? () => _setState('signed') : null,
                    child: Text(sv ? 'Återaktivera' : 'Reactivate'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _fields(bool sv) {
    final edit = _canEdit && !_busy;
    final personLocked = _contract != null && _contract!.state != 'draft';
    final templates = widget.club.templates.where((t) => !t.archived).toList();
    const gap = SizedBox(height: 12);
    return [
      DropdownButtonFormField<String>(
        key: const Key('contract-person'),
        initialValue: _personId,
        isExpanded: true,
        decoration: InputDecoration(labelText: sv ? 'Person' : 'Person'),
        items: [
          for (final p in widget.club.people)
            DropdownMenuItem(
              value: p.personId,
              child: Text(
                '${p.name} · ${contractKindLabel(p.isLeader ? 'leader' : 'player', sv)}',
              ),
            ),
          if (_personId != null &&
              !widget.club.people.any((p) => p.personId == _personId))
            DropdownMenuItem(
              value: _personId,
              child: Text(_contract?.name ?? ''),
            ),
        ],
        onChanged: edit && !personLocked ? _pickPerson : null,
      ),
      gap,
      SegmentedButton<String>(
        segments: [
          for (final kind in const ['player', 'leader', 'other'])
            ButtonSegment(
              value: kind,
              label: Text(contractKindLabel(kind, sv)),
            ),
        ],
        selected: {_kind},
        onSelectionChanged: edit
            ? (value) => setState(() => _kind = value.single)
            : null,
      ),
      gap,
      TextField(
        key: const Key('contract-title'),
        controller: _title,
        enabled: edit,
        maxLength: 160,
        decoration: InputDecoration(labelText: sv ? 'Rubrik' : 'Title'),
      ),
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String?>(
              initialValue: _teamId,
              isExpanded: true,
              decoration: InputDecoration(labelText: sv ? 'Lag' : 'Team'),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(sv ? 'Inget lag' : 'No team'),
                ),
                for (final entry in widget.club.teams.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: edit ? (v) => setState(() => _teamId = v) : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              key: const Key('contract-role'),
              controller: _role,
              enabled: edit,
              decoration: InputDecoration(
                labelText: sv ? 'Roll' : 'Role',
                hintText: sv ? 'Huvudtränare, spelare …' : 'Head coach …',
              ),
            ),
          ),
        ],
      ),
      gap,
      Row(
        children: [
          Expanded(
            child: ListTile(
              key: const Key('contract-starts'),
              contentPadding: EdgeInsets.zero,
              title: Text(sv ? 'Från' : 'From'),
              subtitle: Text(contractDate(_startsOn, sv)),
              onTap: edit
                  ? () async {
                      final day = await _pickDay(_startsOn);
                      if (day != null) setState(() => _startsOn = day);
                    }
                  : null,
            ),
          ),
          Expanded(
            child: ListTile(
              key: const Key('contract-ends'),
              contentPadding: EdgeInsets.zero,
              title: Text(sv ? 'Till' : 'To'),
              subtitle: Text(
                _endsOn == null
                    ? (sv ? 'Tills vidare' : 'Until further notice')
                    : contractDate(_endsOn!, sv),
              ),
              trailing: _endsOn != null && edit
                  ? IconButton(
                      tooltip: sv ? 'Tills vidare' : 'Open-ended',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _endsOn = null),
                    )
                  : null,
              onTap: edit
                  ? () async {
                      final day = await _pickDay(
                        _endsOn ?? DateTime(_startsOn.year, 12, 31),
                      );
                      if (day != null) setState(() => _endsOn = day);
                    }
                  : null,
            ),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('contract-amount'),
              controller: _amount,
              enabled: edit,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: sv ? 'Ersättning (valfri)' : 'Pay (optional)',
                suffixText: 'kr',
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _period ?? 'month',
              isExpanded: true,
              decoration: InputDecoration(labelText: sv ? 'Period' : 'Period'),
              items: [
                for (final p in contractPeriods)
                  DropdownMenuItem(
                    value: p,
                    child: Text(contractPeriodLabel(p, sv)),
                  ),
              ],
              onChanged: edit ? (v) => setState(() => _period = v) : null,
            ),
          ),
        ],
      ),
      gap,
      ContractBenefitsEditor(
        benefits: _benefits,
        kind: _kind,
        enabled: edit,
        onChanged: (value) => setState(() => _benefits = value),
      ),
      gap,
      TextField(
        key: const Key('contract-terms'),
        controller: _terms,
        enabled: edit,
        maxLength: 4000,
        minLines: 2,
        maxLines: 6,
        decoration: InputDecoration(
          labelText: sv ? 'Övriga villkor' : 'Other terms',
          hintText: sv
              ? 'T.ex. träningstider, bonus, uppsägning'
              : 'E.g. training times, bonus, notice',
        ),
      ),
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String?>(
              key: const Key('contract-template'),
              initialValue: templates.any((t) => t.id == _templateId)
                  ? _templateId
                  : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: sv ? 'Mall' : 'Template'),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(sv ? 'Ingen mall' : 'No template'),
                ),
                for (final t in templates)
                  DropdownMenuItem(value: t.id, child: Text(t.title)),
              ],
              onChanged: edit ? (v) => setState(() => _templateId = v) : null,
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const Key('contract-fill'),
            onPressed: edit && _templateId != null ? _fillFromTemplate : null,
            child: Text(sv ? 'Fyll i från mall' : 'Fill from template'),
          ),
        ],
      ),
      gap,
      TextField(
        key: const Key('contract-body'),
        controller: _body,
        enabled: edit,
        maxLength: 30000,
        minLines: 6,
        maxLines: 24,
        decoration: InputDecoration(
          labelText: sv ? 'Avtalstext' : 'Contract text',
          alignLabelWithHint: true,
          border: const OutlineInputBorder(),
        ),
      ),
      gap,
      TextField(
        key: const Key('contract-notes'),
        controller: _notes,
        enabled: edit,
        maxLength: 4000,
        minLines: 1,
        maxLines: 4,
        decoration: InputDecoration(
          labelText: sv ? 'Interna anteckningar' : 'Internal notes',
          helperText: sv
              ? 'Syns bara för styrelsen, aldrig för personen.'
              : 'Only the board sees these, never the person.',
        ),
      ),
    ];
  }
}

/// Asks before a signed contract is edited, and why. Pops the reason ('' for
/// none) or null when cancelled.
class _EditSignedDialog extends StatefulWidget {
  const _EditSignedDialog({required this.swedish});
  final bool swedish;

  @override
  State<_EditSignedDialog> createState() => _EditSignedDialogState();
}

class _EditSignedDialogState extends State<_EditSignedDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    return AlertDialog(
      title: Text(
        sv ? 'Redigera ett signerat avtal?' : 'Edit a signed contract?',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sv
                ? 'Avtalet är redan påskrivet. Ändra bara det ni har kommit överens om. Ändringen sparas i versionshistoriken med ditt namn.'
                : 'The contract is already signed. Only change what you have agreed on. The change is kept in the version history with your name.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('contract-edit-reason'),
            controller: _reason,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: sv ? 'Anledning (valfri)' : 'Reason (optional)',
              hintText: sv
                  ? 'T.ex. förlängt efter samtal i maj'
                  : 'E.g. extended after a talk in May',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        FilledButton(
          key: const Key('contract-edit-confirm'),
          onPressed: () => Navigator.pop(context, _reason.text.trim()),
          child: Text(sv ? 'Redigera' : 'Edit'),
        ),
      ],
    );
  }
}

/// A picked PDF or image for a contract, at most 20 MB.
Future<({String name, String mimeType, Uint8List bytes})?> pickContractFile(
  BuildContext context,
) async {
  const types = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };
  final sv = AppStrings.of(context).isSwedish;
  final messenger = ScaffoldMessenger.maybeOf(context);
  FilePickerResult? pick;
  try {
    pick = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.custom,
      allowedExtensions: types.keys.toList(),
    );
  } catch (error) {
    AppErrors.caught('contract.pick_file', error);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          sv ? 'Filväljaren kunde inte öppnas.' : 'Could not open files.',
        ),
      ),
    );
    return null;
  }
  final file = pick?.files.singleOrNull;
  final bytes = file?.bytes;
  if (file == null || bytes == null) return null;
  final mime = types[file.extension?.toLowerCase()];
  if (mime == null || bytes.length > 20 * 1024 * 1024) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(const ContractException('invalid_file').message(sv)),
      ),
    );
    return null;
  }
  return (name: file.name, mimeType: mime, bytes: bytes);
}
