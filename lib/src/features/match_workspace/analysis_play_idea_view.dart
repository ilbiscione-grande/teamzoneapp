part of '../../app/teamzone_app.dart';

/// Opens the team's play idea (step 3d): base formation, formations per
/// phase, principles, commands and prepared moves. Those who decide
/// (match.plan) change and save it; others read it.
Future<void> _showPlayIdea(BuildContext context, AnalysisSync sync) =>
    showDialog<void>(
      context: context,
      builder: (context) =>
          Dialog.fullscreen(child: _PlayIdeaEditor(sync: sync)),
    );

class _PlayIdeaEditor extends StatefulWidget {
  const _PlayIdeaEditor({required this.sync});
  final AnalysisSync sync;

  @override
  State<_PlayIdeaEditor> createState() => _PlayIdeaEditorState();
}

class _PlayIdeaEditorState extends State<_PlayIdeaEditor> {
  late PlayIdea _idea = PlayIdea.fromProfile(widget.sync.analysis.profile);
  late final _base = TextEditingController(text: _idea.baseFormation);
  late final _guiding = TextEditingController(text: _idea.guidingPrinciple);
  late final _formation = {
    for (final phase in ourPhases)
      phase.key: TextEditingController(
        text: _idea.formations[phase.key]?.formation ?? '',
      ),
  };
  late final _note = {
    for (final phase in ourPhases)
      phase.key: TextEditingController(
        text: _idea.formations[phase.key]?.note ?? '',
      ),
  };
  var _saving = false, _fetching = false;

  bool get _canEdit =>
      widget.sync.analysis.canEdit && widget.sync.analysis.canDecide;

  @override
  void dispose() {
    for (final controller in [
      _base,
      _guiding,
      ..._formation.values,
      ..._note.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// What the fields say now.
  PlayIdea get _current => _idea.copyWith(
    baseFormation: _base.text.trim(),
    guidingPrinciple: _guiding.text.trim(),
    formations: {
      for (final phase in ourPhases)
        phase.key: PhaseFormation(
          formation: _formation[phase.key]!.text.trim(),
          note: _note[phase.key]!.text.trim(),
        ),
    },
  );

  void _snack(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final strings = AppStrings.of(context);
    setState(() => _saving = true);
    try {
      await widget.sync.saveProfile(
        _current.into(widget.sync.analysis.profile),
      );
      if (!mounted) return;
      _snack(strings.pick('Spelidén är sparad.', 'Play idea saved.'));
      Navigator.pop(context);
    } on AnalysisConflict {
      _snack(
        strings.pick(
          'Profilen ändrades samtidigt av någon annan. Försök igen.',
          'Someone else changed the profile at the same time. Try again.',
        ),
      );
    } catch (error) {
      AppErrors.caught('analysis_play_idea.save', error);
      _snack(
        strings.pick(
          'Kunde inte spara. Lagets profil kräver anslutning.',
          'Could not save. The team profile needs a connection.',
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _fetchSeason() async {
    final strings = AppStrings.of(context);
    setState(() => _fetching = true);
    final season = await widget.sync.teamPrinciples();
    if (!mounted) return;
    setState(() {
      _fetching = false;
      if (season.isNotEmpty) _idea = _current.withSeasonPrinciples(season);
    });
    _snack(
      season.isEmpty
          ? strings.pick(
              'Säsongsplaneringen har inga spelprinciper att hämta.',
              'Season planning has no principles to fetch.',
            )
          : strings.pick(
              'Spelprinciperna från säsongsplaneringen är med. Spara för att '
                  'behålla dem.',
              "The season's principles are in. Save to keep them.",
            ),
    );
  }

  /// Asks for one or more texts; null when cancelled.
  Future<List<String>?> _ask(
    String title,
    List<(String label, String value)> fields,
  ) => showDialog<List<String>>(
    context: context,
    builder: (context) => _PlayIdeaAsk(title: title, fields: fields),
  );

  Future<void> _editPrinciple([PlayPrinciple? principle]) async {
    final strings = AppStrings.of(context);
    final answer = await _ask(strings.pick('Spelprincip', 'Principle'), [
      (strings.pick('Princip', 'Principle'), principle?.text ?? ''),
    ]);
    if (answer == null || answer.first.isEmpty) return;
    setState(() {
      final next = PlayPrinciple(
        id: principle?.id ?? newAnalysisId(),
        text: answer.first,
        area: principle?.area,
        teamPrincipleId: principle?.teamPrincipleId,
      );
      _idea = _current.copyWith(
        principles: principle == null
            ? [..._idea.principles, next]
            : [
                for (final item in _idea.principles)
                  item.id == principle.id ? next : item,
              ],
      );
    });
  }

  Future<void> _editCommand([TeamCommand? command]) async {
    final strings = AppStrings.of(context);
    final answer = await _ask(strings.pick('Kommando', 'Command'), [
      (strings.pick('Kommando, t.ex. Sex hög', 'Command'), command?.text ?? ''),
      (
        strings.pick('Vad det betyder', 'What it means'),
        command?.meaning ?? '',
      ),
    ]);
    if (answer == null || answer.first.isEmpty) return;
    setState(() {
      final next = TeamCommand(
        id: command?.id ?? newAnalysisId(),
        text: answer[0],
        meaning: answer[1],
      );
      _idea = _current.copyWith(
        commands: command == null
            ? [..._idea.commands, next]
            : [
                for (final item in _idea.commands)
                  item.id == command.id ? next : item,
              ],
      );
    });
  }

  Future<void> _editPrepared(String type, [PreparedMove? move]) async {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final answer = await _ask(PreparedType.labels[type]!.of(swedish: swedish), [
      (strings.pick('Namn', 'Name'), move?.name ?? ''),
      (
        strings.pick('Kommando (valfritt)', 'Command (optional)'),
        move?.command ?? '',
      ),
      (strings.pick('Så gör vi', 'How we do it'), move?.description ?? ''),
    ]);
    if (answer == null || answer.first.isEmpty) return;
    setState(() {
      final next = PreparedMove(
        id: move?.id ?? newAnalysisId(),
        type: type,
        name: answer[0],
        command: answer[1],
        description: answer[2],
        phase: move?.phase,
      );
      _idea = _current.copyWith(
        prepared: move == null
            ? [..._idea.prepared, next]
            : [
                for (final item in _idea.prepared)
                  item.id == move.id ? next : item,
              ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    final canEdit = _canEdit;
    final idea = _idea;

    Widget field(TextEditingController controller, String label, Key key) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(
            key: key,
            controller: controller,
            enabled: canEdit,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
            ),
          ),
        );

    Widget title(String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );

    Widget add(String key, VoidCallback onPressed) => IconButton(
      key: Key(key),
      tooltip: strings.pick('Lägg till', 'Add'),
      onPressed: canEdit ? onPressed : null,
      icon: const Icon(Icons.add),
    );

    Widget remove(VoidCallback onPressed) => IconButton(
      tooltip: strings.pick('Ta bort', 'Remove'),
      onPressed: canEdit ? onPressed : null,
      icon: const Icon(Icons.close, size: 18),
    );

    String areaLabel(String? key) => PrincipleArea.values
        .where((area) => area.key == key)
        .map((area) => area.label)
        .join();

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(key: Key('play-idea-close')),
        title: Text(strings.pick('Lagets spelidé', "The team's play idea")),
        actions: [
          if (canEdit)
            TextButton(
              key: const Key('play-idea-save'),
              onPressed: _saving ? null : _save,
              child: Text(strings.pick('Spara', 'Save')),
            ),
        ],
      ),
      body: ListView(
        key: const Key('play-idea'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            canEdit
                ? strings.pick(
                    'Lagets egen profil för analysen: formationer, principer, '
                        'kommandon och det ni har förberett. Gäller bara '
                        'det här laget.',
                    "The team's own profile for the analysis. It applies to "
                        'this team only.',
                  )
                : strings.pick(
                    'Den som beslutar om matchen ändrar spelidén.',
                    'Those who decide on the match change the play idea.',
                  ),
            style: theme.textTheme.bodySmall,
          ),
          title(strings.pick('Formation', 'Formation')),
          field(
            _base,
            strings.pick('Grundformation, t.ex. 1-4-3-3', 'Base formation'),
            const Key('play-idea-base'),
          ),
          for (final phase in ourPhases) ...[
            Text(
              phase.label.of(swedish: swedish),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 110,
                  child: field(
                    _formation[phase.key]!,
                    strings.pick('Formation', 'Formation'),
                    Key('play-idea-formation-${phase.key}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: field(
                    _note[phase.key]!,
                    strings.pick('Så spelar vi', 'How we play'),
                    Key('play-idea-note-${phase.key}'),
                  ),
                ),
              ],
            ),
          ],
          title(
            strings.pick('Spelprinciper', 'Principles'),
            action: add('play-idea-principle-add', _editPrinciple),
          ),
          field(
            _guiding,
            strings.pick('Vägledande princip', 'Guiding principle'),
            const Key('play-idea-guiding'),
          ),
          for (final item in idea.principles)
            ListTile(
              key: Key('play-idea-principle-${item.id}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                item.teamPrincipleId == null ? Icons.flag_outlined : Icons.link,
              ),
              title: Text(item.text),
              subtitle: item.area == null || areaLabel(item.area).isEmpty
                  ? null
                  : Text(areaLabel(item.area)),
              onTap: canEdit ? () => _editPrinciple(item) : null,
              trailing: remove(
                () => setState(
                  () => _idea = _current.copyWith(
                    principles: [
                      for (final p in _idea.principles)
                        if (p.id != item.id) p,
                    ],
                  ),
                ),
              ),
            ),
          if (canEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('play-idea-season'),
                onPressed: _fetching ? null : _fetchSeason,
                icon: const Icon(Icons.link),
                label: Text(
                  strings.pick(
                    'Hämta från Säsongsplanering',
                    'Fetch from season planning',
                  ),
                ),
              ),
            ),
          title(
            strings.pick('Kommandon', 'Commands'),
            action: add('play-idea-command-add', _editCommand),
          ),
          if (idea.commands.isEmpty)
            Text(
              strings.pick(
                'Lagets egna ord på planen, t.ex. Sex hög eller Fälla kant. '
                    'De kan väljas när en justering skrivs.',
                "The team's own words on the pitch. They can be picked when "
                    'an adjustment is written.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          for (final item in idea.commands)
            ListTile(
              key: Key('play-idea-command-${item.id}'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.campaign_outlined),
              title: Text(item.text),
              subtitle: item.meaning.isEmpty ? null : Text(item.meaning),
              onTap: canEdit ? () => _editCommand(item) : null,
              trailing: remove(
                () => setState(
                  () => _idea = _current.copyWith(
                    commands: [
                      for (final c in _idea.commands)
                        if (c.id != item.id) c,
                    ],
                  ),
                ),
              ),
            ),
          for (final type in PreparedType.all) ...[
            title(
              PreparedType.plural[type]!.of(swedish: swedish),
              action: add(
                'play-idea-prepared-add-$type',
                () => _editPrepared(type),
              ),
            ),
            for (final item in idea.preparedOf(type))
              ListTile(
                key: Key('play-idea-prepared-${item.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  [
                    item.name,
                    if (item.command.isNotEmpty) '«${item.command}»',
                  ].join(' '),
                ),
                subtitle: item.description.isEmpty
                    ? null
                    : Text(item.description),
                onTap: canEdit ? () => _editPrepared(type, item) : null,
                trailing: remove(
                  () => setState(
                    () => _idea = _current.copyWith(
                      prepared: [
                        for (final p in _idea.prepared)
                          if (p.id != item.id) p,
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// On Taktik: what the team has prepared, each a tap away from being given
/// as an instruction, and the way to the play idea.
List<Widget> _preparedSection(
  BuildContext context,
  AnalysisSync sync,
  MatchSnapshot? Function() match,
) {
  final strings = AppStrings.of(context);
  final swedish = strings.isSwedish;
  final analysis = sync.analysis;
  final idea = PlayIdea.fromProfile(analysis.profile);
  if (idea.prepared.isEmpty) return const [];
  return [
    _AnalysisSectionTitle(
      icon: Icons.bookmark_outline,
      text: strings.pick('Förberett', 'Prepared'),
    ),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final move in idea.prepared)
          ActionChip(
            key: Key('analysis-prepared-${move.id}'),
            avatar: Icon(switch (move.type) {
              PreparedType.pressTrap => Icons.call_merge,
              PreparedType.attackPattern => Icons.trending_up,
              _ => Icons.alt_route,
            }, size: 18),
            tooltip: PreparedType.labels[move.type]?.of(swedish: swedish),
            label: Text(
              move.command.isEmpty
                  ? move.name
                  : '${move.name} · ${move.command}',
            ),
            onPressed: analysis.canEdit
                ? () => _newAdjustment(
                    context,
                    sync,
                    match,
                    _AdjustmentSeed(
                      origin: AdjustmentOrigin.manual,
                      instruction: move.instruction,
                      phase: move.phase,
                    ),
                  )
                : null,
          ),
      ],
    ),
  ];
}

/// A few texts to fill in. Owns its fields, so they live as long as the
/// dialog does (also while it closes).
class _PlayIdeaAsk extends StatefulWidget {
  const _PlayIdeaAsk({required this.title, required this.fields});
  final String title;
  final List<(String label, String value)> fields;

  @override
  State<_PlayIdeaAsk> createState() => _PlayIdeaAskState();
}

class _PlayIdeaAskState extends State<_PlayIdeaAsk> {
  late final _controllers = [
    for (final field in widget.fields) TextEditingController(text: field.$2),
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, field) in widget.fields.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                key: Key('play-idea-ask-$index'),
                controller: _controllers[index],
                autofocus: index == 0,
                minLines: 1,
                maxLines: index == 0 ? 1 : 3,
                decoration: InputDecoration(
                  labelText: field.$1,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(AppStrings.of(context).pick('Avbryt', 'Cancel')),
      ),
      FilledButton(
        key: const Key('play-idea-ask-ok'),
        onPressed: () => Navigator.pop(context, [
          for (final controller in _controllers) controller.text.trim(),
        ]),
        child: const Text('OK'),
      ),
    ],
  );
}
