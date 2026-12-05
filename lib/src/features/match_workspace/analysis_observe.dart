part of '../../app/teamzone_app.dart';

/// Which structure phases belong under an observation phase: the opponent's
/// formation where it shapes what is observed there.
const _analysisStructuresFor = {
  'opp_press': ['opp_high_press'],
  'opp_defence': ['opp_mid_block', 'opp_low_block'],
  'opp_attack': ['opp_build_up', 'opp_established'],
};

/// Observera: the phase of play, the opponent's structure in it, and one
/// large button per observation. One tap registers it at the match time;
/// a long press asks for details first. The last registration can be undone
/// or given details from the bar at the bottom.
class _AnalysisObserve extends StatefulWidget {
  const _AnalysisObserve({
    super.key,
    required this.sync,
    required this.match,
    required this.format,
  });
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;
  final String? format;

  @override
  State<_AnalysisObserve> createState() => _AnalysisObserveState();
}

class _AnalysisObserveState extends State<_AnalysisObserve> {
  String _phase = analysisPhases.first.key;

  /// The last registration made here, for Ångra and Detaljer.
  AnalysisItem? _last;

  AnalysisSync get _sync => widget.sync;
  MatchAnalysis get _analysis => _sync.analysis;
  AnalysisProfile get _profile => AnalysisProfile(_analysis.profile);
  bool get _canEdit => _analysis.canEdit;

  Future<void> _observe(
    ObservationDefinition definition, {
    Map<String, dynamic> detail = const {},
    AnalysisTime? time,
  }) async {
    unawaited(HapticFeedback.selectionClick());
    final item = await _sync.observe(
      definition,
      match: widget.match(),
      time: time,
      detail: detail,
    );
    if (mounted) setState(() => _last = item);
  }

  Future<void> _observeWithDetails(ObservationDefinition definition) async {
    final result = await _showAnalysisDetails(
      context,
      title: definition.label.of(swedish: AppStrings.of(context).isSwedish),
      setPieces: definition.phase.startsWith('set_pieces'),
      periodMinutes: widget.match()?.periodMinutes ?? const [45, 45],
      favorite: _analysis.canDecide
          ? _profile.isFavorite(definition.key)
          : null,
    );
    if (result == null || !mounted) return;
    if (result.favorite != null &&
        result.favorite != _profile.isFavorite(definition.key)) {
      await _saveProfile(
        _profile.withFavorite(definition.key, result.favorite!),
      );
    }
    if (result.register) {
      await _observe(definition, detail: result.detail, time: result.time);
    }
  }

  Future<void> _detailsForLast() async {
    final item = _analysis.items[_last?.id];
    if (item == null) return;
    await _editAnalysisItem(context, _sync, item, widget.match());
  }

  Future<void> _undoLast() async {
    final item = _analysis.items[_last?.id];
    if (item == null) return;
    await _sync.voidItem(item);
    if (mounted) setState(() => _last = null);
  }

  Future<void> _saveProfile(Map<String, dynamic> profile) async {
    final strings = AppStrings.of(context);
    try {
      await _sync.saveProfile(profile);
    } on AnalysisConflict {
      _snack(
        strings.pick(
          'Profilen ändrades samtidigt av någon annan. Försök igen.',
          'Someone else changed the profile at the same time. Try again.',
        ),
      );
    } catch (error) {
      AppErrors.caught('analysis_observe._saveProfile', error);
      _snack(
        strings.pick(
          'Kunde inte spara. Lagets profil kräver anslutning.',
          'Could not save. The team profile needs a connection.',
        ),
      );
    }
  }

  void _snack(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _addOwn() async {
    final strings = AppStrings.of(context);
    final text = await _askAnalysisText(
      context,
      title: strings.pick('Egen observation', 'Own observation'),
      hint: strings.pick(
        'T.ex. Nummer 10 söker ytan bakom vår 6:a',
        'E.g. Number 10 looks for the space behind our 6',
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    await _saveProfile(
      _profile.withOwnObservation(_phase, text, newAnalysisId()),
    );
  }

  Future<void> _removeOwn(ObservationDefinition definition) async {
    await _saveProfile(_profile.withoutOwnObservation(definition.key));
  }

  Future<void> _pickStructure(String phase) async {
    final strings = AppStrings.of(context);
    final current = _analysis.currentStructures[phase] ?? const [];
    final result = await _showStructurePicker(
      context,
      title: analysisStructurePhases
          .firstWhere((item) => item.key == phase)
          .label
          .of(swedish: strings.isSwedish),
      formations: analysisFormationsFor(widget.format),
      hasCurrent: current.isNotEmpty,
    );
    if (result == null) return;
    final item = await _sync.recordStructure(
      phase,
      result.formation,
      match: widget.match(),
      replace: result.replace,
    );
    if (mounted) setState(() => _last = item);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final phase = analysisPhases.firstWhere((item) => item.key == _phase);
    final counts = _analysis.observationCounts(phase: _phase);
    final all = _profile.observationsIn(_phase);
    final favorites = [
      for (final key in _profile.favorites)
        ?all.where((item) => item.key == key).firstOrNull,
    ];
    final recent = _recentIn(_phase, all, exclude: favorites);
    final last = _analysis.items[_last?.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            key: const Key('analysis-phases'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            children: [
              for (final item in analysisPhases)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('analysis-phase-${item.key}'),
                    label: Text(item.label.of(swedish: swedish)),
                    tooltip: item.ours.of(swedish: swedish),
                    selected: item.key == _phase,
                    onSelected: (_) => setState(() => _phase = item.key),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              Text(
                phase.ours.of(swedish: swedish),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              for (final structure in _analysisStructuresFor[_phase] ?? [])
                _AnalysisStructureRow(
                  phase: structure,
                  current: _analysis.currentStructures[structure] ?? const [],
                  onTap: _canEdit ? () => _pickStructure(structure) : null,
                ),
              _AnalysisWindows(
                sync: _sync,
                match: widget.match,
                phase: _phase,
                alternatives: all,
                onObserve: (definition) => unawaited(_observe(definition)),
                onPhase: (phase) => setState(() => _phase = phase),
              ),
              if (favorites.isNotEmpty) ...[
                _AnalysisSectionTitle(
                  icon: Icons.star,
                  text: strings.pick('Favoriter', 'Favourites'),
                ),
                _buttons(favorites, counts, section: 'favorite'),
              ],
              if (recent.isNotEmpty) ...[
                _AnalysisSectionTitle(
                  icon: Icons.history,
                  text: strings.pick('Senast använda', 'Recently used'),
                ),
                _buttons(recent, counts, section: 'recent'),
              ],
              _AnalysisSectionTitle(
                icon: Icons.visibility_outlined,
                text: strings.pick('Observationer', 'Observations'),
              ),
              _buttons(all, counts, section: 'observe'),
              if (_analysis.canDecide && _canEdit)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('analysis-own-add'),
                    onPressed: _addOwn,
                    icon: const Icon(Icons.add),
                    label: Text(
                      strings.pick('Egen observation', 'Own observation'),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (last != null && last.isActive)
          _AnalysisLastBar(
            item: last,
            onDetails: _canEdit ? _detailsForLast : null,
            onUndo: _canEdit ? _undoLast : null,
          ),
      ],
    );
  }

  /// The latest distinct observations registered in [phase] in this match,
  /// by any leader: what is going on right now.
  List<ObservationDefinition> _recentIn(
    String phase,
    List<ObservationDefinition> all, {
    required List<ObservationDefinition> exclude,
  }) {
    final seen = <String>{for (final item in exclude) item.key};
    final recent = <ObservationDefinition>[];
    for (final item in _analysis.timeline.reversed) {
      if (recent.length == 4) break;
      if (!item.isActive ||
          item.kind != AnalysisKind.observation ||
          item.phase != phase) {
        continue;
      }
      final key = item.definitionKey;
      if (key == null || !seen.add(key)) continue;
      final definition = all.where((entry) => entry.key == key).firstOrNull;
      if (definition != null) recent.add(definition);
    }
    return recent;
  }

  /// [section] keeps the keys apart where one observation shows twice
  /// (a favourite, recently used, and in the full list).
  Widget _buttons(
    List<ObservationDefinition> items,
    Map<String, int> counts, {
    required String section,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 900
          ? 4
          : constraints.maxWidth >= 560
          ? 3
          : 2;
      const gap = 8.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in items)
            SizedBox(
              width: width,
              child: _AnalysisObservationButton(
                definition: item,
                section: section,
                count: counts[item.key] ?? 0,
                onTap: _canEdit ? () => _observe(item) : null,
                onLongPress: _canEdit ? () => _observeWithDetails(item) : null,
                onRemove:
                    item.source == 'team' && _analysis.canDecide && _canEdit
                    ? () => _removeOwn(item)
                    : null,
              ),
            ),
        ],
      );
    },
  );
}

class _AnalysisSectionTitle extends StatelessWidget {
  const _AnalysisSectionTitle({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}

/// One observation: large, high contrast, its count in bold.
class _AnalysisObservationButton extends StatelessWidget {
  const _AnalysisObservationButton({
    required this.definition,
    required this.section,
    required this.count,
    required this.onTap,
    required this.onLongPress,
    this.onRemove,
  });
  final ObservationDefinition definition;
  final String section;
  final int count;
  final VoidCallback? onTap, onLongPress, onRemove;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final label = definition.label.of(swedish: strings.isSwedish);
    return Semantics(
      button: true,
      label: '$label, $count',
      child: Material(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('analysis-$section-${definition.key}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (count > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(
                        '$count',
                        key: Key('analysis-$section-count-${definition.key}'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: strings.pick('Ta bort', 'Remove'),
                      onPressed: onRemove,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The opponent's formation in one structure phase: what is in force (all
/// of them when it varies), tapped to change.
class _AnalysisStructureRow extends StatelessWidget {
  const _AnalysisStructureRow({
    required this.phase,
    required this.current,
    required this.onTap,
  });
  final String phase;
  final List<AnalysisItem> current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final label = analysisStructurePhases
        .firstWhere((item) => item.key == phase)
        .label
        .of(swedish: strings.isSwedish);
    final formations = current
        .map(
          (item) => '${item.detail['formation'] ?? item.label(swedish: true)}',
        )
        .join(' / ');
    return ListTile(
      key: Key('analysis-structure-$phase'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.grid_view_outlined),
      title: Text(label),
      subtitle: Text(
        formations.isEmpty
            ? strings.pick('Inte angiven', 'Not set')
            : formations,
      ),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// "Manorienterad press · 34'" with Detaljer and Ångra.
class _AnalysisLastBar extends StatelessWidget {
  const _AnalysisLastBar({
    required this.item,
    required this.onDetails,
    required this.onUndo,
  });
  final AnalysisItem item;
  final VoidCallback? onDetails, onUndo;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final minute = item.displayMinute == null
        ? ''
        : " · ${item.displayMinute}'";
    return Material(
      key: const Key('analysis-last'),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${item.label(swedish: strings.isSwedish)}$minute',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                key: const Key('analysis-last-details'),
                onPressed: onDetails,
                child: Text(strings.pick('Detaljer', 'Details')),
              ),
              TextButton(
                key: const Key('analysis-last-undo'),
                onPressed: onUndo,
                child: Text(strings.pick('Ångra', 'Undo')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
