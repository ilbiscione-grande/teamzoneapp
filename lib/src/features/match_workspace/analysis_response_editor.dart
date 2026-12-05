part of '../../app/teamzone_app.dart';

/// The response bank: the team's, the club's and TeamZone's responses.
/// Leaders who prepare matches (match.plan) keep the team's; club admins
/// keep the club's. A general response is copied and adapted, never
/// changed. Saving needs the connection.
Future<void> _showResponseBank(
  BuildContext context,
  AnalysisSync sync, {
  MatchSnapshot? Function()? match,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.85,
    maxChildSize: 0.95,
    builder: (context, controller) => ListenableBuilder(
      listenable: sync,
      builder: (context, _) => _ResponseBankList(
        sync: sync,
        controller: controller,
        match: match ?? () => null,
      ),
    ),
  ),
);

class _ResponseBankList extends StatelessWidget {
  const _ResponseBankList({
    required this.sync,
    required this.controller,
    required this.match,
  });
  final AnalysisSync sync;
  final ScrollController controller;
  final MatchSnapshot? Function() match;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final analysis = sync.analysis;
    final profile = AnalysisProfile(analysis.profile);
    final bank = responsesFor(analysis);
    final canTeam = analysis.canDecide;
    final canClub = analysis.canManageClubResponses;
    Widget tile(TacticalResponse response) {
      final editable =
          (response.source == ResponseSource.team && canTeam) ||
          (response.source == ResponseSource.club && canClub);
      final copyable = !editable && (canTeam || canClub);
      return ListTile(
        key: Key('analysis-bank-${response.key}'),
        contentPadding: EdgeInsets.zero,
        // A tap uses it: a new adjustment from the bank.
        onTap: analysis.canEdit
            ? () => _newAdjustment(
                context,
                sync,
                match,
                _AdjustmentSeed.fromResponse(
                  response,
                  origin: AdjustmentOrigin.bank,
                  swedish: swedish,
                ),
              )
            : null,
        title: Text(
          [
            response.name.of(swedish: swedish),
            if (response.command case final command?)
              '“${command.of(swedish: swedish)}”',
          ].join('  '),
        ),
        subtitle: Text(
          response.triggers
              .map(
                (key) =>
                    profile.definition(key)?.label.of(swedish: swedish) ?? key,
              )
              .join(
                response.combination == ResponseCombination.any
                    ? strings.pick(' eller ', ' or ')
                    : ' + ',
              ),
        ),
        trailing: editable || copyable
            ? IconButton(
                key: Key('analysis-bank-edit-${response.key}'),
                tooltip: editable
                    ? strings.pick('Ändra', 'Edit')
                    : strings.pick('Kopiera och anpassa', 'Copy and adapt'),
                icon: Icon(
                  editable ? Icons.edit_outlined : Icons.copy_outlined,
                ),
                onPressed: () => _editResponse(context, sync, base: response),
              )
            : null,
      );
    }

    List<Widget> section(String source, String title) {
      final list = bank.where((r) => r.source == source).toList();
      if (list.isEmpty) return const [];
      return [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        for (final response in list) tile(response),
      ];
    }

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Text(
          strings.pick('Responsbank', 'Response bank'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          strings.pick(
            'Möjliga lösningar, inte färdiga beslut. En kopia ersätter '
                'originalet för laget; originalet ändras aldrig.',
            'Possible solutions, not decisions. A copy replaces the original '
                'for the team; the original never changes.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (canTeam || canClub)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                key: const Key('analysis-bank-new'),
                onPressed: () => _editResponse(context, sync),
                icon: const Icon(Icons.add),
                label: Text(strings.pick('Ny respons', 'New response')),
              ),
            ),
          ),
        ...section(ResponseSource.team, strings.pick('Lagets', "Team's")),
        ...section(ResponseSource.club, strings.pick('Klubbens', "Club's")),
        ...section(ResponseSource.general, 'TeamZone'),
      ],
    );
  }
}

/// Opens the editor: a new response, a change to the team's or club's
/// own, or a copy of [base] to adapt.
Future<void> _editResponse(
  BuildContext context,
  AnalysisSync sync, {
  TacticalResponse? base,
}) => showDialog<void>(
  context: context,
  builder: (context) => Dialog.fullscreen(
    child: _ResponseEditor(sync: sync, base: base),
  ),
);

class _ResponseEditor extends StatefulWidget {
  const _ResponseEditor({required this.sync, this.base});
  final AnalysisSync sync;
  final TacticalResponse? base;

  @override
  State<_ResponseEditor> createState() => _ResponseEditorState();
}

class _ResponseEditorState extends State<_ResponseEditor> {
  static const _fields = [
    'name',
    'command',
    'action',
    'description',
    'positions',
    'effect',
    'risks',
    'evaluate',
  ];
  final _text = {for (final field in _fields) field: TextEditingController()};
  var _triggers = <String>[];
  var _insight = ResponseInsight.opportunity;
  var _combination = ResponseCombination.all;
  var _minCount = 2;
  int? _window;
  late String? _principle = widget.base?.principle;
  late String _target;
  var _saving = false;

  MatchAnalysis get _analysis => widget.sync.analysis;
  TacticalResponse? get _base => widget.base;

  /// Changing the team's or club's own; anything else is a new response
  /// or a copy.
  bool get _editing =>
      (_base?.source == ResponseSource.team && _analysis.canDecide) ||
      (_base?.source == ResponseSource.club &&
          _analysis.canManageClubResponses);

  @override
  void initState() {
    super.initState();
    _target =
        _base?.source == ResponseSource.club && _analysis.canManageClubResponses
        ? ResponseSource.club
        : _analysis.canDecide
        ? ResponseSource.team
        : ResponseSource.club;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final base = _base;
    if (base == null || _text['name']!.text.isNotEmpty) return;
    final swedish = AppStrings.of(context).isSwedish;
    final values = {
      'name': base.name,
      'command': base.command,
      'action': base.action,
      'description': base.description,
      'positions': base.positions,
      'effect': base.effect,
      'risks': base.risks,
      'evaluate': base.evaluate,
    };
    for (final field in _fields) {
      _text[field]!.text = values[field]?.of(swedish: swedish) ?? '';
    }
    _triggers = [...base.triggers];
    _insight = base.insight;
    _combination = base.combination;
    _minCount = base.minCount;
    _window = base.windowMinutes;
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _valid =>
      _text['name']!.text.trim().isNotEmpty &&
      _text['action']!.text.trim().isNotEmpty &&
      _triggers.isNotEmpty;

  Map<String, dynamic> _json() {
    final base = _base;
    final sourceKey = _editing ? base?.sourceKey : base?.key;
    return {
      for (final field in _fields)
        if (_text[field]!.text.trim().isNotEmpty)
          field: _text[field]!.text.trim(),
      'triggers': _triggers,
      'combination': _combination,
      'min_count': _minCount,
      if (_window != null) 'window_minutes': _window,
      'phase': _triggers.first.split('.').first,
      'insight': _insight,
      'source_key': ?sourceKey,
      // A team's principle means nothing in the club's bank.
      'principle': ?(_target == ResponseSource.team ? _principle : null),
    };
  }

  Future<void> _save() async {
    final strings = AppStrings.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _saving = true);
    try {
      final json = _json();
      final base = _base;
      if (_target == ResponseSource.team) {
        final key = _editing
            ? base!.key
            : 'team:${newAnalysisId().replaceAll('-', '').substring(0, 12)}';
        await widget.sync.saveProfile(
          AnalysisProfile(
            _analysis.profile,
          ).withResponse({...json, 'key': key}),
        );
      } else {
        await widget.sync.saveClubResponse(
          _editing ? base!.id! : newAnalysisId(),
          json,
          _editing ? base!.revision : 0,
        );
      }
      navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger?.showSnackBar(
        SnackBar(content: Text(_failure(error, strings))),
      );
    }
  }

  Future<void> _remove() async {
    final strings = AppStrings.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final base = _base!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.pick('Ta bort responsen?', 'Remove the response?')),
        content: Text(
          strings.pick(
            'Den försvinner ur banken. Det som redan registrerats behåller '
                'sin text.',
            'It leaves the bank. What was already registered keeps its text.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.pick('Avbryt', 'Cancel')),
          ),
          FilledButton(
            key: const Key('analysis-response-remove-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.pick('Ta bort', 'Remove')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _saving = true);
    try {
      if (base.source == ResponseSource.team) {
        await widget.sync.saveProfile(
          AnalysisProfile(_analysis.profile).withoutResponse(base.key),
        );
      } else {
        await widget.sync.archiveClubResponse(base.id!);
      }
      navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger?.showSnackBar(
        SnackBar(content: Text(_failure(error, strings))),
      );
    }
  }

  static String _failure(Object error, AppStrings strings) => switch (error) {
    AnalysisConflict() => strings.pick(
      'Någon annan ändrade samtidigt. Försök igen.',
      'Someone else changed it at the same time. Try again.',
    ),
    AnalysisRejected(reason: 'not_allowed') => strings.pick(
      'Du saknar rätt att ändra den här banken.',
      'You do not have the right to change this bank.',
    ),
    AnalysisRejected() => strings.pick(
      'Responsen kunde inte sparas.',
      'The response could not be saved.',
    ),
    _ => strings.pick(
      'Ingen anslutning. Responsbanken sparas bara med nät.',
      'No connection. The response bank is only saved online.',
    ),
  };

  Future<void> _pickTriggers() async {
    final picked = await showDialog<List<String>>(
      context: context,
      builder: (context) => _TriggerPicker(
        profile: AnalysisProfile(_analysis.profile),
        selected: _triggers,
      ),
    );
    if (picked != null && mounted) setState(() => _triggers = picked);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final profile = AnalysisProfile(_analysis.profile);
    final title = _editing
        ? strings.pick('Ändra respons', 'Edit response')
        : _base != null
        ? strings.pick('Anpassa respons', 'Adapt response')
        : strings.pick('Ny respons', 'New response');
    Widget field(String key, String label, {int lines = 1}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('analysis-response-field-$key'),
        controller: _text[key],
        minLines: lines,
        maxLines: lines == 1 ? 1 : 5,
        maxLength: key == 'name' || key == 'command' ? 120 : 600,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(key: Key('analysis-response-close')),
        title: Text(title),
        actions: [
          TextButton(
            key: const Key('analysis-response-save'),
            onPressed: _saving || !_valid ? null : _save,
            child: Text(strings.pick('Spara', 'Save')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!_editing &&
              _analysis.canDecide &&
              _analysis.canManageClubResponses)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SegmentedButton<String>(
                key: const Key('analysis-response-target'),
                segments: [
                  ButtonSegment(
                    value: ResponseSource.team,
                    label: Text(strings.pick('Lagets', "Team's")),
                  ),
                  ButtonSegment(
                    value: ResponseSource.club,
                    label: Text(strings.pick('Klubbens', "Club's")),
                  ),
                ],
                selected: {_target},
                onSelectionChanged: (value) =>
                    setState(() => _target = value.first),
              ),
            ),
          field('name', strings.pick('Namn *', 'Name *')),
          field('command', strings.pick('Kort kommando', 'Short command')),
          field(
            'action',
            strings.pick('Föreslagen åtgärd *', 'Suggested action *'),
            lines: 2,
          ),
          Text(
            strings.pick('Utlöses av *', 'Triggered by *'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final key in _triggers)
                InputChip(
                  label: Text(
                    profile.definition(key)?.label.of(swedish: swedish) ?? key,
                  ),
                  onDeleted: () =>
                      setState(() => _triggers = [..._triggers]..remove(key)),
                ),
              ActionChip(
                key: const Key('analysis-response-triggers'),
                avatar: const Icon(Icons.add, size: 18),
                label: Text(strings.pick('Observation', 'Observation')),
                onPressed: _pickTriggers,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_triggers.length > 1)
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: ResponseCombination.all,
                      label: Text(strings.pick('Alla', 'All')),
                    ),
                    ButtonSegment(
                      value: ResponseCombination.any,
                      label: Text(strings.pick('Någon', 'Any')),
                    ),
                  ],
                  selected: {_combination},
                  onSelectionChanged: (value) =>
                      setState(() => _combination = value.first),
                ),
              DropdownButton<int>(
                value: _minCount,
                items: [
                  for (final n in [1, 2, 3, 4, 5])
                    DropdownMenuItem(
                      value: n,
                      child: Text(
                        strings.pick('Minst $n gånger', 'At least $n times'),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _minCount = value ?? 2),
              ),
              DropdownButton<int?>(
                value: _window,
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(strings.pick('Hela matchen', 'Whole match')),
                  ),
                  for (final n in [10, 15, 20, 30])
                    DropdownMenuItem(
                      value: n,
                      child: Text(
                        strings.pick('Senaste $n min', 'Last $n min'),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _window = value),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: ResponseInsight.opportunity,
                label: Text(strings.pick('Möjlighet', 'Opportunity')),
              ),
              ButtonSegment(
                value: ResponseInsight.threat,
                label: Text(strings.pick('Hot', 'Threat')),
              ),
            ],
            selected: {_insight},
            onSelectionChanged: (value) =>
                setState(() => _insight = value.first),
          ),
          const SizedBox(height: 16),
          field(
            'description',
            strings.pick('Beskrivning', 'Description'),
            lines: 2,
          ),
          field(
            'positions',
            strings.pick(
              'Berörda positioner eller spelare',
              'Positions or players',
            ),
          ),
          field('effect', strings.pick('Förväntad effekt', 'Expected effect')),
          field(
            'risks',
            strings.pick('Risker och förutsättningar', 'Risks and conditions'),
            lines: 2,
          ),
          field(
            'evaluate',
            strings.pick('Hur effekten utvärderas', 'How to evaluate it'),
          ),
          // The team's principle it serves, from its play idea (step 3d).
          if (PlayIdea.fromProfile(_analysis.profile).principles
              case final principles when principles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String?>(
                key: const Key('analysis-response-principle'),
                initialValue: principles.any((item) => item.id == _principle)
                    ? _principle
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: strings.pick(
                    'Lagets spelprincip',
                    "The team's principle",
                  ),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(strings.pick('Ingen', 'None')),
                  ),
                  for (final item in principles)
                    DropdownMenuItem(
                      value: item.id,
                      child: Text(item.text, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => _principle = value),
              ),
            ),
          if (_editing)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('analysis-response-remove'),
                onPressed: _saving ? null : _remove,
                icon: const Icon(Icons.delete_outline),
                label: Text(strings.pick('Ta bort', 'Remove')),
              ),
            ),
        ],
      ),
    );
  }
}

/// Picks the observations that trigger a response, phase by phase.
class _TriggerPicker extends StatefulWidget {
  const _TriggerPicker({required this.profile, required this.selected});
  final AnalysisProfile profile;
  final List<String> selected;

  @override
  State<_TriggerPicker> createState() => _TriggerPickerState();
}

class _TriggerPickerState extends State<_TriggerPicker> {
  late final _picked = [...widget.selected];

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    return AlertDialog(
      title: Text(strings.pick('Utlöses av', 'Triggered by')),
      content: SizedBox(
        width: 480,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final phase in analysisPhases) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  phase.label.of(swedish: swedish),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final item in widget.profile.observationsIn(phase.key))
                CheckboxListTile(
                  key: Key('analysis-trigger-${item.key}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _picked.contains(item.key),
                  title: Text(item.label.of(swedish: swedish)),
                  onChanged: _picked.length >= 12 && !_picked.contains(item.key)
                      ? null
                      : (on) => setState(() {
                          _picked.remove(item.key);
                          if (on == true) _picked.add(item.key);
                        }),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.pick('Avbryt', 'Cancel')),
        ),
        FilledButton(
          key: const Key('analysis-trigger-done'),
          onPressed: () => Navigator.pop(context, _picked),
          child: Text(strings.pick('Klar', 'Done')),
        ),
      ],
    );
  }
}
