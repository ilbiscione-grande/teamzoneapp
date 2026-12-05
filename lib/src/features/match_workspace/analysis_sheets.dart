part of '../../app/teamzone_app.dart';

/// What the details sheet came to.
class _AnalysisDetailResult {
  const _AnalysisDetailResult({
    required this.detail,
    required this.time,
    required this.favorite,
    required this.register,
  });
  final Map<String, dynamic> detail;

  /// A minute typed in, or null to keep the match clock's (or the item's).
  final AnalysisTime? time;
  final bool? favorite;

  /// Register (or save) it; false when only the star changed.
  final bool register;
}

/// Everything optional about a registration, shown only when asked for:
/// the opponent's shirt number (never a name), side, outcome, priority,
/// how sure, the set-piece type, a note and the minute.
Future<_AnalysisDetailResult?> _showAnalysisDetails(
  BuildContext context, {
  required String title,
  required bool setPieces,
  required List<int> periodMinutes,
  bool? favorite,
  Map<String, dynamic> initial = const {},
  AnalysisItem? editing,
}) => showModalBottomSheet<_AnalysisDetailResult>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _AnalysisDetailSheet(
    title: title,
    setPieces: setPieces,
    periodMinutes: periodMinutes,
    favorite: favorite,
    initial: initial,
    editing: editing,
  ),
);

/// Opens the details of a registration already made and saves the change.
Future<void> _editAnalysisItem(
  BuildContext context,
  AnalysisSync sync,
  AnalysisItem item,
  MatchSnapshot? match,
) async {
  final strings = AppStrings.of(context);
  final result = await _showAnalysisDetails(
    context,
    title: item.label(swedish: strings.isSwedish),
    setPieces: item.phase?.startsWith('set_pieces') ?? false,
    periodMinutes: match?.periodMinutes ?? const [45, 45],
    initial: item.detail,
    editing: item,
  );
  if (result == null || !result.register) return;
  final time = result.time;
  await sync.update(item, {
    'detail': result.detail,
    if (time != null) ...{
      'period': time.period,
      'elapsed_seconds': time.elapsedSeconds,
      'display_minute': time.displayMinute,
    },
  });
}

class _AnalysisDetailSheet extends StatefulWidget {
  const _AnalysisDetailSheet({
    required this.title,
    required this.setPieces,
    required this.periodMinutes,
    required this.favorite,
    required this.initial,
    required this.editing,
  });
  final String title;
  final bool setPieces;
  final List<int> periodMinutes;
  final bool? favorite;
  final Map<String, dynamic> initial;
  final AnalysisItem? editing;

  @override
  State<_AnalysisDetailSheet> createState() => _AnalysisDetailSheetState();
}

class _AnalysisDetailSheetState extends State<_AnalysisDetailSheet> {
  late final _number = TextEditingController(
    text: '${widget.initial['shirt_number'] ?? ''}',
  );
  late final _note = TextEditingController(
    text: '${widget.initial['note'] ?? ''}',
  );
  late final _minute = TextEditingController(
    text: widget.editing?.elapsedSeconds == null
        ? ''
        : '${widget.editing!.elapsedSeconds! ~/ 60 + 1}',
  );
  late String? _side = widget.initial['side'] as String?;
  late String? _outcome = widget.initial['outcome'] as String?;
  late String? _priority = widget.initial['priority'] as String?;
  late String? _certainty = widget.initial['certainty'] as String?;
  late String? _setPiece = widget.initial['set_piece'] as String?;
  late int _period = widget.editing?.period ?? 1;
  late bool? _favorite = widget.favorite;

  @override
  void dispose() {
    _number.dispose();
    _note.dispose();
    _minute.dispose();
    super.dispose();
  }

  int? get _shirtNumber {
    final value = int.tryParse(_number.text.trim());
    return value != null && value >= 0 && value <= 99 ? value : null;
  }

  void _done({required bool register}) {
    // Keys this sheet does not show (a zone, later steps) are kept.
    final detail = <String, dynamic>{...widget.initial}
      ..removeWhere(
        (key, _) => const {
          'shirt_number',
          'side',
          'outcome',
          'priority',
          'certainty',
          'set_piece',
          'note',
        }.contains(key),
      );
    final number = _shirtNumber;
    final note = _note.text.trim();
    if (number != null) detail['shirt_number'] = number;
    if (_side != null) detail['side'] = _side;
    if (_outcome != null) detail['outcome'] = _outcome;
    if (_priority != null) detail['priority'] = _priority;
    if (_certainty != null) detail['certainty'] = _certainty;
    if (widget.setPieces && _setPiece != null) detail['set_piece'] = _setPiece;
    if (note.isNotEmpty) detail['note'] = note;
    final minute = int.tryParse(_minute.text.trim());
    final originalMinute = widget.editing?.elapsedSeconds == null
        ? null
        : widget.editing!.elapsedSeconds! ~/ 60 + 1;
    final timeChanged =
        minute != null &&
        (minute != originalMinute || _period != (widget.editing?.period ?? 1));
    Navigator.of(context).pop(
      _AnalysisDetailResult(
        detail: detail,
        time: timeChanged
            ? AnalysisTime.manual(
                period: _period,
                minute: minute,
                periodMinutes: widget.periodMinutes,
              )
            : null,
        favorite: _favorite,
        register: register,
      ),
    );
  }

  Widget _choices(
    String key,
    Map<String, String> options,
    String? value,
    ValueChanged<String?> onChanged,
  ) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final entry in options.entries)
        ChoiceChip(
          key: Key('analysis-detail-$key-${entry.key}'),
          label: Text(entry.value),
          selected: value == entry.key,
          onSelected: (selected) =>
              setState(() => onChanged(selected ? entry.key : null)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final swedish = strings.isSwedish;
    final theme = Theme.of(context);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(text, style: theme.textTheme.labelLarge),
    );
    final periods = widget.periodMinutes.isEmpty
        ? 2
        : widget.periodMinutes.length.clamp(1, 6);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.title, style: theme.textTheme.titleLarge),
                ),
                if (_favorite != null)
                  IconButton(
                    key: const Key('analysis-detail-favorite'),
                    tooltip: strings.pick(
                      'Favorit för laget',
                      'Team favourite',
                    ),
                    onPressed: () => setState(() => _favorite = !_favorite!),
                    icon: Icon(_favorite! ? Icons.star : Icons.star_border),
                  ),
              ],
            ),
            label(
              strings.pick(
                'Motståndarens tröjnummer',
                "Opponent's shirt number",
              ),
            ),
            TextField(
              key: const Key('analysis-detail-number'),
              controller: _number,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              decoration: InputDecoration(
                hintText: strings.pick(
                  'Bara nummer, aldrig namn',
                  'Number only, never a name',
                ),
              ),
            ),
            label(strings.pick('Sida', 'Side')),
            _choices(
              'side',
              {
                'left': strings.pick('Vänster', 'Left'),
                'centre': strings.pick('Centralt', 'Centre'),
                'right': strings.pick('Höger', 'Right'),
              },
              _side,
              (value) => _side = value,
            ),
            label(strings.pick('Utfall för dem', 'Outcome for them')),
            _choices(
              'outcome',
              {
                'success': strings.pick('Lyckades', 'Worked'),
                'failure': strings.pick('Misslyckades', 'Failed'),
              },
              _outcome,
              (value) => _outcome = value,
            ),
            label(strings.pick('Prioritet', 'Priority')),
            _choices(
              'priority',
              {
                'high': strings.pick('Hög', 'High'),
                'normal': strings.pick('Normal', 'Normal'),
              },
              _priority,
              (value) => _priority = value,
            ),
            label(strings.pick('Säkerhet', 'Certainty')),
            _choices(
              'certainty',
              {
                'sure': strings.pick('Säker', 'Sure'),
                'unsure': strings.pick('Osäker', 'Unsure'),
              },
              _certainty,
              (value) => _certainty = value,
            ),
            if (widget.setPieces) ...[
              label(strings.pick('Fast situation', 'Set piece')),
              _choices(
                'set_piece',
                {
                  for (final entry in analysisSetPieceTypes.entries)
                    entry.key: entry.value.of(swedish: swedish),
                },
                _setPiece,
                (value) => _setPiece = value,
              ),
            ],
            label(strings.pick('Minut', 'Minute')),
            Row(
              children: [
                if (periods > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: DropdownButton<int>(
                      key: const Key('analysis-detail-period'),
                      value: _period.clamp(1, periods),
                      items: [
                        for (var period = 1; period <= periods; period++)
                          DropdownMenuItem(
                            value: period,
                            child: Text(
                              _LiveScoreboard._period(period, periods, strings),
                            ),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _period = value ?? 1),
                    ),
                  ),
                Expanded(
                  child: TextField(
                    key: const Key('analysis-detail-minute'),
                    controller: _minute,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    decoration: InputDecoration(
                      hintText: strings.pick(
                        'Tomt = matchklockan',
                        'Empty = the match clock',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            label(strings.pick('Anteckning', 'Note')),
            TextField(
              key: const Key('analysis-detail-note'),
              controller: _note,
              maxLength: 280,
              maxLines: 3,
              minLines: 1,
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('analysis-detail-save'),
              onPressed: () => _done(register: true),
              child: Text(
                widget.editing == null
                    ? strings.pick('Registrera', 'Register')
                    : strings.pick('Spara', 'Save'),
              ),
            ),
            if (widget.editing == null && _favorite != widget.favorite)
              TextButton(
                key: const Key('analysis-detail-star-only'),
                onPressed: () => _done(register: false),
                child: Text(
                  strings.pick(
                    'Spara bara favoriten',
                    'Save the favourite only',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The opponent's formation: one of the format's, or free text. Replaces
/// what is in force, or (when the opponent varies) is added beside it.
Future<({String formation, bool replace})?> _showStructurePicker(
  BuildContext context, {
  required String title,
  required List<String> formations,
  required bool hasCurrent,
}) => showDialog<({String formation, bool replace})>(
  context: context,
  builder: (_) => _StructurePicker(
    title: title,
    formations: formations,
    hasCurrent: hasCurrent,
  ),
);

class _StructurePicker extends StatefulWidget {
  const _StructurePicker({
    required this.title,
    required this.formations,
    required this.hasCurrent,
  });
  final String title;
  final List<String> formations;
  final bool hasCurrent;

  @override
  State<_StructurePicker> createState() => _StructurePickerState();
}

class _StructurePickerState extends State<_StructurePicker> {
  final _free = TextEditingController();
  bool _varies = false;

  @override
  void dispose() {
    _free.dispose();
    super.dispose();
  }

  void _pick(String formation) {
    final text = formation.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop((formation: text, replace: !_varies));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final formation in widget.formations)
                  ActionChip(
                    key: Key('analysis-formation-$formation'),
                    label: Text(formation),
                    onPressed: () => _pick(formation),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('analysis-formation-free'),
              controller: _free,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: strings.pick('Egen formation', 'Own formation'),
              ),
              onSubmitted: _pick,
            ),
            if (widget.hasCurrent)
              SwitchListTile(
                key: const Key('analysis-formation-varies'),
                contentPadding: EdgeInsets.zero,
                value: _varies,
                onChanged: (value) => setState(() => _varies = value),
                title: Text(
                  strings.pick(
                    'Varierar – lägg till, ersätt inte',
                    'Varies – add, do not replace',
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.pick('Avbryt', 'Cancel')),
        ),
        FilledButton(
          key: const Key('analysis-formation-save'),
          onPressed: () => _pick(_free.text),
          child: Text(strings.pick('Spara', 'Save')),
        ),
      ],
    );
  }
}

/// One line of text, e.g. an own observation.
Future<String?> _askAnalysisText(
  BuildContext context, {
  required String title,
  required String hint,
}) => showDialog<String>(
  context: context,
  builder: (_) => _AnalysisTextDialog(title: title, hint: hint),
);

class _AnalysisTextDialog extends StatefulWidget {
  const _AnalysisTextDialog({required this.title, required this.hint});
  final String title, hint;

  @override
  State<_AnalysisTextDialog> createState() => _AnalysisTextDialogState();
}

class _AnalysisTextDialogState extends State<_AnalysisTextDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('analysis-text'),
        controller: _text,
        autofocus: true,
        maxLength: 80,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.pick('Avbryt', 'Cancel')),
        ),
        FilledButton(
          key: const Key('analysis-text-save'),
          onPressed: () => Navigator.of(context).pop(_text.text),
          child: Text(strings.pick('Spara', 'Save')),
        ),
      ],
    );
  }
}
