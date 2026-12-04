part of '../../app/teamzone_app.dart';

/// Titles (for leaders) and playing positions (for players) per team.
/// Descriptive only: none of this changes what a person may do. Positions
/// come from the team sport's two-level catalog; teams can add own labels.

const _teamTitleLabels = <String, String>{
  'head_coach': 'Huvudtränare',
  'assistant_coach': 'Assisterande tränare',
  'team_manager': 'Lagledare',
  'contact_person': 'Kontaktperson',
  'goalkeeper_coach': 'Målvaktstränare',
  'fitness_coach': 'Fystränare',
  'equipment_manager': 'Materialansvarig',
  'medical_staff': 'Medicinskt ansvarig',
  'treasurer': 'Kassör',
  'administrator': 'Administratör',
};

const _playingPositionLabels = <String, String>{
  'goalkeeper': 'Målvakt',
  'defender': 'Försvarare',
  'midfielder': 'Mittfältare',
  'forward': 'Anfallare',
  'centre_back': 'Mittback',
  'left_back': 'Vänsterback',
  'right_back': 'Högerback',
  'wing_back': 'Wingback',
  'defensive_midfielder': 'Defensiv mittfältare',
  'central_midfielder': 'Central mittfältare',
  'attacking_midfielder': 'Offensiv mittfältare',
  'left_winger': 'Vänsterytter',
  'right_winger': 'Högerytter',
  'striker': 'Centralanfallare',
  'hb_backcourt': 'Nia',
  'hb_wing': 'Kant',
  'hb_pivot': 'Linjespelare',
  'hb_left_back': 'Vänsternia',
  'hb_centre_back': 'Mittnia',
  'hb_right_back': 'Högernia',
  'hb_left_wing': 'Vänstersexa',
  'hb_right_wing': 'Högersexa',
};

const _sportLabels = <String, String>{
  'football': 'Fotboll',
  'handball': 'Handboll',
  'other': 'Annan idrott',
};

String _titleLabel(AppStrings strings, String key) {
  final label = _teamTitleLabels[key];
  return label == null ? key : strings.feature(label);
}

String _positionLabel(AppStrings strings, String key) {
  final label = _playingPositionLabels[key];
  return label == null ? key : strings.feature(label);
}

String _sportLabel(AppStrings strings, String sport) =>
    strings.feature(_sportLabels[sport] ?? 'Annan idrott');

bool _isLeaderRole(String role) =>
    role == 'leader' || role == 'club_functionary';

/// A catalog key or own title as shown.
String _anyTitleLabel(AppStrings strings, String title) =>
    _teamTitleLabels.containsKey(title) ? _titleLabel(strings, title) : title;

/// The title shown for a leader in lists: the main title, else the first.
String? _leadTitleLabel(AppStrings strings, TeamRole? role) {
  if (role == null) return null;
  final title =
      role.mainTitle ??
      role.titles.firstOrNull ??
      role.customTitles.firstOrNull;
  return title == null ? null : _anyTitleLabel(strings, title);
}

/// "Huvudtränare (huvudtitel) · Kassör", or "Huvudtränare" alone.
String _titlesSummary(AppStrings strings, TeamRole role) {
  final main = role.mainTitle;
  final others = [
    ...role.titles,
    ...role.customTitles,
  ].where((title) => title != main).toList();
  if (main != null && others.isEmpty) return _anyTitleLabel(strings, main);
  return [
    if (main != null)
      '${_anyTitleLabel(strings, main)} (${strings.feature('huvudtitel')})',
    ...others.map((title) => _anyTitleLabel(strings, title)),
  ].join(' · ');
}

/// A catalog key or own position label as shown.
String _anyPositionLabel(AppStrings strings, String position) =>
    _playingPositionLabels.containsKey(position)
    ? _positionLabel(strings, position)
    : position;

String _captainLabel(AppStrings strings, String role) =>
    strings.feature(role == 'captain' ? 'Lagkapten' : 'Vice kapten');

/// For the squad list: the shirt number, the armband and the main position,
/// else the first one chosen; null without any.
String? _listPositionLabel(AppStrings strings, TeamRole? role) {
  if (role == null) return null;
  final key =
      role.mainPosition ??
      role.positions.firstOrNull ??
      role.customPositions.firstOrNull;
  final parts = [
    if (role.jerseyNumber != null) '#${role.jerseyNumber}',
    if (role.captainRole case final armband?) _captainLabel(strings, armband),
    if (key != null) _anyPositionLabel(strings, key),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Positions in catalog order and then own labels; a general position is
/// left out when one of its detailed positions is also chosen, since it is
/// implied.
List<String> _orderedPositions(TeamRole role, List<SportPosition> catalog) {
  final order = {for (var i = 0; i < catalog.length; i++) catalog[i].key: i};
  final implied = {
    for (final entry in catalog)
      if (!entry.isGeneral && role.positions.contains(entry.key)) entry.parent,
  };
  final keys = role.positions.where((key) => !implied.contains(key)).toList()
    ..sort((a, b) => (order[a] ?? 99).compareTo(order[b] ?? 99));
  return [...keys, ...role.customPositions];
}

/// "Centralanfallare (huvudposition) · Central mittfältare · Vänsterytter",
/// or "Mittback · Libero" without a main position.
String _positionsSummary(
  AppStrings strings,
  TeamRole role,
  List<SportPosition> catalog,
) {
  final main = role.mainPosition;
  final others = _orderedPositions(
    role,
    catalog,
  ).where((position) => position != main).toList();
  // The marker only matters next to alternatives.
  if (main != null && others.isEmpty) return _anyPositionLabel(strings, main);
  return [
    if (main != null)
      '${_anyPositionLabel(strings, main)} (${strings.feature('huvudposition')})',
    ...others.map((position) => _anyPositionLabel(strings, position)),
  ].join(' · ');
}

/// Summary for a person given all their role rows in the team: titles when
/// they lead, positions when they play.
String _personDetailsSummary(
  AppStrings strings,
  TeamRoles data,
  String personId,
) {
  final rows = data.roles.where((role) => role.personId == personId).toList();
  if (rows.isEmpty) return '';
  final roles = rows.map((row) => row.role).toSet();
  return [
    if (roles.any(_isLeaderRole)) _titlesSummary(strings, rows.first),
    if (roles.contains('player'))
      _positionsSummary(strings, rows.first, data.positionCatalog),
    if (roles.contains('player'))
      if (rows.first.captainRole case final armband?)
        _captainLabel(strings, armband),
    if (roles.contains('player') && rows.first.playerCouncil)
      strings.feature('Spelarrådet'),
  ].where((part) => part.isNotEmpty).join(' · ');
}

Future<bool> _editTeamPersonDetails(
  BuildContext context, {
  required RosterServices roster,
  required String clubId,
  required String teamId,
  required TeamRoles data,
  required String personId,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TeamPersonDetailsEditor(
        roster: roster,
        clubId: clubId,
        teamId: teamId,
        data: data,
        personId: personId,
      ),
    ) ??
    false;

class _TeamPersonDetailsEditor extends StatefulWidget {
  const _TeamPersonDetailsEditor({
    required this.roster,
    required this.clubId,
    required this.teamId,
    required this.data,
    required this.personId,
  });
  final RosterServices roster;
  final String clubId, teamId, personId;
  final TeamRoles data;
  @override
  State<_TeamPersonDetailsEditor> createState() =>
      _TeamPersonDetailsEditorState();
}

class _TeamPersonDetailsEditorState extends State<_TeamPersonDetailsEditor> {
  late TeamRoles _data = widget.data;
  late TeamRole _person = _rowFor(_data)!;
  late Set<String> _titles = _person.titles.toSet();
  late Set<String> _positions = _person.positions.toSet();
  late List<String> _customTitles = [..._person.customTitles];
  late List<String> _customPositions = [..._person.customPositions];
  late String? _main = _person.mainPosition;
  late String? _mainTitle = _person.mainTitle;
  late String? _captain = _person.captainRole;
  late bool _council = _person.playerCouncil;
  late int _revision = _person.detailsRevision;
  late final _number = TextEditingController(
    text: _person.jerseyNumber?.toString() ?? '',
  );
  final _customTitle = TextEditingController();
  final _customPosition = TextEditingController();
  // A new key per distinct selection; a retry of the same selection reuses it.
  String _key = _newUuid();
  String? _error;
  bool _busy = false;
  bool _stale = false;

  TeamRole? _rowFor(TeamRoles data) =>
      data.roles.where((role) => role.personId == widget.personId).firstOrNull;
  Set<String> get _roles => _data.rolesOf(widget.personId).toSet();
  bool get _isLeader => _roles.any(_isLeaderRole);
  bool get _isPlayer => _roles.contains('player');

  @override
  void dispose() {
    _number.dispose();
    _customTitle.dispose();
    _customPosition.dispose();
    super.dispose();
  }

  void _changed(VoidCallback change) {
    if (_busy || _stale) return;
    setState(() {
      change();
      // The main position must stay one of the chosen positions; the first
      // chosen position becomes the main one until another is picked.
      final chosen = _chosenPositions;
      if (_main != null && !chosen.contains(_main)) _main = null;
      if (_main == null && chosen.isNotEmpty) _main = chosen.first;
      final titles = _chosenTitles;
      if (_mainTitle != null && !titles.contains(_mainTitle)) _mainTitle = null;
      if (_mainTitle == null && titles.isNotEmpty) _mainTitle = titles.first;
      _key = _newUuid();
      _error = null;
    });
  }

  /// Chosen titles in catalog order, then own titles.
  List<String> get _chosenTitles => [
    for (final key in _teamTitleLabels.keys)
      if (_titles.contains(key)) key,
    ..._customTitles,
  ];

  /// Chosen positions in catalog order, then own labels. A general position
  /// implied by a chosen detailed one is left out, as in the summary.
  List<String> get _chosenPositions {
    final implied = {
      for (final entry in _data.positionCatalog)
        if (!entry.isGeneral && _positions.contains(entry.key)) entry.parent,
    };
    return [
      for (final entry in _data.positionCatalog)
        if (_positions.contains(entry.key) && !implied.contains(entry.key))
          entry.key,
      ..._customPositions,
    ];
  }

  void _addCustom(TextEditingController controller, List<String> target) {
    final value = controller.text.trim();
    if (value.isEmpty || value.length > 40 || target.length >= 5) return;
    if (target.any((item) => item.toLowerCase() == value.toLowerCase())) {
      controller.clear();
      return;
    }
    _changed(() => target.add(value));
    controller.clear();
  }

  Future<void> _reload() async {
    final strings = AppStrings.of(context);
    setState(() => _busy = true);
    try {
      final data = await widget.roster.listTeamRoles(
        clubId: widget.clubId,
        teamId: widget.teamId,
      );
      final person = _rowFor(data);
      if (!data.canEditDetails || person == null) throw StateError('not_found');
      if (mounted) {
        setState(() {
          _data = data;
          _person = person;
          _titles = person.titles.toSet();
          _positions = person.positions.toSet();
          _customTitles = [...person.customTitles];
          _customPositions = [...person.customPositions];
          _main = person.mainPosition;
          _mainTitle = person.mainTitle;
          _number.text = person.jerseyNumber?.toString() ?? '';
          _captain = person.captainRole;
          _council = person.playerCouncil;
          _revision = person.detailsRevision;
          _key = _newUuid();
          _error = null;
          _stale = false;
        });
      }
    } catch (error) {
      AppErrors.caught('team_person_details._reload', error);

      if (mounted) {
        setState(
          () => _error = strings.feature(
            'Uppgifterna kunde inte hämtas. Kontrollera din behörighet och försök igen.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The shirt number written, null when empty; invalid stays invalid.
  ({int? value, bool valid}) get _jerseyNumber {
    final text = _number.text.trim();
    if (text.isEmpty) return (value: null, valid: true);
    final value = int.tryParse(text);
    return (value: value, valid: value != null && value >= 0 && value <= 999);
  }

  Future<void> _save() async {
    if (_busy || _stale) return;
    final strings = AppStrings.of(context);
    final number = _jerseyNumber;
    if (_isPlayer && !number.valid) {
      setState(
        () => _error = strings.feature('Tröjnumret är ett heltal 0–999.'),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.roster
          .setTeamPersonDetails(
            clubId: widget.clubId,
            teamId: widget.teamId,
            personId: widget.personId,
            titles: _isLeader ? (_titles.toList()..sort()) : const [],
            positions: _isPlayer ? (_positions.toList()..sort()) : const [],
            customTitles: _isLeader ? _customTitles : const [],
            customPositions: _isPlayer ? _customPositions : const [],
            mainPosition: _isPlayer ? _main : null,
            mainTitle: _isLeader ? _mainTitle : null,
            jerseyNumber: _isPlayer ? number.value : null,
            captainRole: _isPlayer ? _captain : null,
            playerCouncil: _isPlayer && _council,
            expectedRevision: _revision,
            idempotencyKey: _key,
          )
          .timeout(const Duration(seconds: 20));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          // PT409 since 20270213090000; 40001 before.
          _stale =
              error is PostgrestException &&
              (error.code == 'PT409' || error.code == '40001');
          _error = strings.feature(
            _stale
                ? 'Uppgifterna har ändrats av någon annan. Hämta senaste uppgifter innan du sparar.'
                : error.toString().contains('jersey_number_taken')
                ? 'Tröjnumret används redan av en annan spelare i laget.'
                : 'Kunde inte spara. Kontrollera anslutningen och din behörighet och försök igen.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _title {
    final strings = AppStrings.of(context);
    if (_isLeader && _isPlayer) return strings.feature('Titel och position');
    return strings.feature(_isLeader ? 'Titel' : 'Position');
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _chips(
    Iterable<String> keys,
    Set<String> selected,
    String Function(String) label,
  ) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final key in keys)
        FilterChip(
          label: Text(label(key)),
          selected: selected.contains(key),
          onSelected: _busy || _stale
              ? null
              : (value) => _changed(
                  () => value ? selected.add(key) : selected.remove(key),
                ),
        ),
    ],
  );

  Widget _customEditor(
    List<String> values,
    TextEditingController controller,
    String hint,
  ) {
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (values.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final value in values)
                  InputChip(
                    label: Text(value),
                    onDeleted: _busy || _stale
                        ? null
                        : () => _changed(() => values.remove(value)),
                    deleteButtonTooltipMessage:
                        '${strings.feature('Ta bort')} $value',
                  ),
              ],
            ),
          ),
        if (values.length < 5)
          TextField(
            controller: controller,
            enabled: !_busy && !_stale,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _addCustom(controller, values),
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              counterText: '',
              suffixIcon: IconButton(
                tooltip: strings.feature('Lägg till'),
                onPressed: () => _addCustom(controller, values),
                icon: const Icon(Icons.add),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final catalog = _data.positionCatalog;
    final general = catalog.where((entry) => entry.isGeneral).toList();
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(_title),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _person.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  // Since decision package 14 (ROL-02) a leader title gives
                  // its permission template, unless they are customised.
                  strings.feature(
                    _isLeader
                        ? 'Gäller i detta lag. Titeln ger behörigheter enligt sin mall, om de inte är anpassade.'
                        : 'Gäller i detta lag och ändrar inte personens behörigheter.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_isLeader) ...[
                  _heading(strings.feature('Titel')),
                  _chips(
                    _teamTitleLabels.keys,
                    _titles,
                    (key) => _titleLabel(strings, key),
                  ),
                  _customEditor(
                    _customTitles,
                    _customTitle,
                    strings.feature('Egen titel'),
                  ),
                  if (_chosenTitles.length > 1) ...[
                    _heading(strings.feature('Huvudtitel')),
                    Text(
                      strings.feature(
                        'Visas i trupplistan och lagväljaren i stället för rollen.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      key: const ValueKey('main-title'),
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final title in _chosenTitles)
                          ChoiceChip(
                            key: ValueKey('main-title-$title'),
                            avatar: _mainTitle == title
                                ? const Icon(Icons.star, size: 18)
                                : null,
                            label: Text(_anyTitleLabel(strings, title)),
                            selected: _mainTitle == title,
                            onSelected: _busy || _stale
                                ? null
                                : (_) => _changed(() => _mainTitle = title),
                          ),
                      ],
                    ),
                  ],
                ],
                if (_isPlayer) ...[
                  _heading(strings.feature('Tröjnummer')),
                  SizedBox(
                    width: 120,
                    child: TextField(
                      key: const ValueKey('jersey-number'),
                      controller: _number,
                      enabled: !_busy && !_stale,
                      keyboardType: TextInputType.number,
                      maxLength: 3,
                      onChanged: (_) => _changed(() {}),
                      decoration: const InputDecoration(
                        isDense: true,
                        counterText: '',
                        prefixText: '# ',
                      ),
                    ),
                  ),
                  _heading(strings.feature('Lagkapten')),
                  Wrap(
                    key: const ValueKey('captain-role'),
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final (value, label) in const [
                        (null, 'Ingen'),
                        ('captain', 'Lagkapten'),
                        ('vice_captain', 'Vice kapten'),
                      ])
                        ChoiceChip(
                          key: ValueKey('captain-role-${value ?? 'none'}'),
                          label: Text(strings.feature(label)),
                          selected: _captain == value,
                          onSelected: _busy || _stale
                              ? null
                              : (_) => _changed(() => _captain = value),
                        ),
                    ],
                  ),
                  if (_captain != null && _captain != _person.captainRole)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        strings.feature(
                          'Laget har en lagkapten och en vice kapten. Har någon annan rollen flyttas den hit.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  SwitchListTile(
                    key: const ValueKey('player-council'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.feature('Med i spelarrådet')),
                    subtitle: Text(
                      strings.feature(
                        'Spelarrådet har en egen chatt, Spelarråd, tillsammans med lagets ledare.',
                      ),
                    ),
                    value: _council,
                    onChanged: _busy || _stale
                        ? null
                        : (value) => _changed(() => _council = value),
                  ),
                  _heading(
                    '${strings.feature('Position')} · ${_sportLabel(strings, _data.sport)}',
                  ),
                  if (general.isNotEmpty) ...[
                    _chips(
                      general.map((entry) => entry.key),
                      _positions,
                      (key) => _positionLabel(strings, key),
                    ),
                    for (final parent in general)
                      if (catalog.any((entry) => entry.parent == parent.key))
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_positionLabel(strings, parent.key)} – ${strings.feature('detaljerat')}',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                              const SizedBox(height: 4),
                              _chips(
                                catalog
                                    .where(
                                      (entry) => entry.parent == parent.key,
                                    )
                                    .map((entry) => entry.key),
                                _positions,
                                (key) => _positionLabel(strings, key),
                              ),
                            ],
                          ),
                        ),
                  ],
                  const SizedBox(height: 6),
                  _customEditor(
                    _customPositions,
                    _customPosition,
                    strings.feature('Egen position'),
                  ),
                  if (_chosenPositions.isNotEmpty) ...[
                    _heading(strings.feature('Huvudposition')),
                    Text(
                      strings.feature(
                        'Övriga valda positioner är alternativa positioner.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      key: const ValueKey('main-position'),
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final position in _chosenPositions)
                          ChoiceChip(
                            key: ValueKey('main-position-$position'),
                            avatar: _main == position
                                ? const Icon(Icons.star, size: 18)
                                : null,
                            label: Text(_anyPositionLabel(strings, position)),
                            selected: _main == position,
                            onSelected: _busy || _stale
                                ? null
                                : (_) => _changed(() => _main = position),
                          ),
                      ],
                    ),
                  ],
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (_stale)
                  TextButton(
                    onPressed: _busy ? null : _reload,
                    child: Text(strings.feature('Hämta senaste uppgifter')),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: Text(strings.feature('Avbryt')),
          ),
          FilledButton(
            key: const ValueKey('save-team-person-details'),
            onPressed: _busy || _stale ? null : _save,
            child: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(strings.feature('Spara')),
          ),
        ],
      ),
    );
  }
}

/// Titles/positions in a person's profile.
class _PersonTeamDetailsTile extends StatefulWidget {
  const _PersonTeamDetailsTile({
    required this.roster,
    required this.clubId,
    required this.teamId,
    required this.personId,
    this.roles,
    this.interactive = true,
  });
  final RosterServices roster;
  final String clubId, teamId, personId;
  final bool interactive;

  /// Already loaded team roles, shared with the other profile tiles.
  final Future<TeamRoles>? roles;
  @override
  State<_PersonTeamDetailsTile> createState() => _PersonTeamDetailsTileState();
}

class _PersonTeamDetailsTileState extends State<_PersonTeamDetailsTile> {
  late Future<TeamRoles> _future = widget.roles ?? _load();
  Future<TeamRoles> _load() => widget.roster
      .listTeamRoles(clubId: widget.clubId, teamId: widget.teamId)
      .timeout(const Duration(seconds: 15));

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return FutureBuilder<TeamRoles>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListTile(
            title: Text(strings.feature('Titel och position')),
            subtitle: Text(strings.feature('Kunde inte hämta uppgifterna')),
            trailing: IconButton(
              tooltip: strings.feature('Försök igen'),
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() {
                _future = _load();
              }),
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return ListTile(
            title: Text(strings.feature('Titel och position')),
            subtitle: Text(strings.feature('Hämtar uppgifter…')),
          );
        }
        final roles = data.rolesOf(widget.personId).toSet();
        if (roles.isEmpty) return const SizedBox.shrink();
        final leader = roles.any(_isLeaderRole);
        final player = roles.contains('player');
        final summary = _personDetailsSummary(strings, data, widget.personId);
        return ListTile(
          key: const ValueKey('person-team-details'),
          leading: const Icon(Icons.assignment_ind_outlined),
          title: Text(
            strings.feature(
              leader && player
                  ? 'Titel och position'
                  : leader
                  ? 'Titel'
                  : 'Position',
            ),
          ),
          subtitle: Text(
            summary.isEmpty ? strings.feature('Inga valda') : summary,
          ),
          trailing: data.canEditDetails && widget.interactive
              ? const Icon(Icons.chevron_right)
              : null,
          onTap: !data.canEditDetails || !widget.interactive
              ? null
              : () async {
                  final saved = await _editTeamPersonDetails(
                    context,
                    roster: widget.roster,
                    clubId: widget.clubId,
                    teamId: widget.teamId,
                    data: data,
                    personId: widget.personId,
                  );
                  if (saved && mounted) {
                    setState(() {
                      _future = _load();
                    });
                  }
                },
        );
      },
    );
  }
}
