part of '../../app/teamzone_app.dart';

/// Logg: every registration in the match, newest first, filtered by kind
/// and leader. A registration is corrected from its details or undone; an
/// undone one stays, struck through, as does a replaced structure.
class _AnalysisLog extends StatefulWidget {
  const _AnalysisLog({super.key, required this.sync, required this.match});
  final AnalysisSync sync;
  final MatchSnapshot? Function() match;

  @override
  State<_AnalysisLog> createState() => _AnalysisLogState();
}

class _AnalysisLogState extends State<_AnalysisLog> {
  /// null = all kinds.
  String? _kind;

  /// null = every leader.
  String? _leader;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final analysis = widget.sync.analysis;
    final timeline = analysis.timeline.reversed.toList();
    final leaders = {
      for (final item in timeline)
        if (item.createdByName != null) item.createdByName!,
    }.toList()..sort();
    final shown = timeline
        .where(
          (item) =>
              (_kind == null || item.kind == _kind) &&
              (_leader == null || item.createdByName == _leader),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (kind, label) in [
                (null, strings.pick('Alla', 'All')),
                (
                  AnalysisKind.observation,
                  strings.pick('Observationer', 'Observations'),
                ),
                (
                  AnalysisKind.structure,
                  strings.pick('Strukturer', 'Structures'),
                ),
                (
                  AnalysisKind.adjustment,
                  strings.pick('Justeringar', 'Adjustments'),
                ),
                (
                  AnalysisKind.evaluation,
                  strings.pick('Utvärderingar', 'Evaluations'),
                ),
              ])
                ChoiceChip(
                  key: Key('analysis-log-kind-${kind ?? 'all'}'),
                  label: Text(label),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
              if (leaders.length > 1)
                DropdownButton<String?>(
                  key: const Key('analysis-log-leader'),
                  value: _leader,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(strings.pick('Alla ledare', 'All leaders')),
                    ),
                    for (final leader in leaders)
                      DropdownMenuItem(value: leader, child: Text(leader)),
                  ],
                  onChanged: (value) => setState(() => _leader = value),
                ),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      strings.pick(
                        'Inget registrerat än.',
                        'Nothing registered yet.',
                      ),
                      key: const Key('analysis-log-empty'),
                    ),
                  ),
                )
              : ListView.separated(
                  key: const Key('analysis-log'),
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) => _AnalysisLogTile(
                    item: shown[index],
                    canEdit: analysis.canEdit,
                    // Observations and structures have details to edit;
                    // adjustments are handled on Taktik.
                    onEdit:
                        shown[index].kind == AnalysisKind.observation ||
                            shown[index].kind == AnalysisKind.structure
                        ? () => _editAnalysisItem(
                            context,
                            widget.sync,
                            shown[index],
                            widget.match(),
                          )
                        : null,
                    onAdjust:
                        shown[index].kind == AnalysisKind.observation &&
                            analysis.canEdit
                        ? () => _newAdjustment(
                            context,
                            widget.sync,
                            widget.match,
                            _AdjustmentSeed(
                              origin: AdjustmentOrigin.observation,
                              phase: shown[index].phase,
                              definitionKey: shown[index].definitionKey,
                              relatedIds: [shown[index].id],
                              highPriority:
                                  shown[index].detail['priority'] == 'high',
                            ),
                          )
                        : null,
                    onUndo: () => widget.sync.voidItem(shown[index]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _AnalysisLogTile extends StatelessWidget {
  const _AnalysisLogTile({
    required this.item,
    required this.canEdit,
    required this.onEdit,
    required this.onUndo,
    this.onAdjust,
  });
  final AnalysisItem item;
  final bool canEdit;
  final VoidCallback? onEdit, onAdjust;
  final VoidCallback onUndo;

  static String _phaseLabel(String? key, bool swedish) {
    for (final phase in [...analysisPhases, ...analysisStructurePhases]) {
      if (phase.key == key) return phase.label.of(swedish: swedish);
    }
    return '';
  }

  /// "#9 · Vänster · Hörna · anteckningen": the details that were given.
  static String _details(Map<String, dynamic> detail, AppStrings strings) {
    final swedish = strings.isSwedish;
    return [
      if (detail['shirt_number'] != null) '#${detail['shirt_number']}',
      switch (detail['side']) {
        'left' => strings.pick('Vänster', 'Left'),
        'centre' => strings.pick('Centralt', 'Centre'),
        'right' => strings.pick('Höger', 'Right'),
        _ => null,
      },
      switch (detail['outcome']) {
        'success' => strings.pick('Lyckades', 'Worked'),
        'failure' => strings.pick('Misslyckades', 'Failed'),
        _ => null,
      },
      if (detail['priority'] == 'high')
        strings.pick('Hög prioritet', 'High priority'),
      if (detail['certainty'] == 'unsure') strings.pick('Osäker', 'Unsure'),
      analysisSetPieceTypes[detail['set_piece']]?.of(swedish: swedish),
      if (detail['note'] is String) detail['note'] as String,
    ].whereType<String>().join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final swedish = strings.isSwedish;
    final replaced =
        item.kind == AnalysisKind.structure && item.status == 'replaced';
    final struck = !item.isActive;
    final details = _details(item.detail, strings);
    final title = item.kind == AnalysisKind.structure
        ? '${_phaseLabel(item.phase, swedish)}: ${item.detail['formation'] ?? item.label(swedish: swedish)}'
        : item.label(swedish: swedish);
    final subtitle = [
      if (item.kind == AnalysisKind.observation)
        _phaseLabel(item.phase, swedish),
      if (item.kind == AnalysisKind.adjustment)
        strings.pick('Justering', 'Adjustment'),
      if (item.kind == AnalysisKind.adjustment)
        AdjustmentStatus.labels[item.status]?.of(swedish: swedish) ?? '',
      if (item.kind == AnalysisKind.evaluation)
        strings.pick('Utvärdering', 'Evaluation'),
      if (item.kind == AnalysisKind.evaluation)
        EvaluationResult.labels[item.status]?.of(swedish: swedish) ?? '',
      ?item.createdByName,
      if (struck) strings.pick('Ångrad', 'Undone'),
      if (replaced) strings.pick('Ersatt', 'Replaced'),
      if (item.clockSource == AnalysisClockSource.manual)
        strings.pick('Tid ändrad', 'Time edited'),
      if (details.isNotEmpty) details,
    ].where((part) => part.isNotEmpty).join(' · ');
    return ListTile(
      key: Key('analysis-log-${item.id}'),
      leading: SizedBox(
        width: 52,
        child: Text(
          item.displayMinute == null ? '–' : "${item.displayMinute}'",
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        title,
        style: struck || replaced
            ? TextStyle(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      onTap: canEdit && !struck ? onEdit : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.pending)
            Tooltip(
              message: strings.pick(
                'Väntar på att skickas',
                'Waiting to be sent',
              ),
              child: const Icon(Icons.cloud_upload_outlined, size: 18),
            ),
          if (onAdjust != null && !struck)
            IconButton(
              key: Key('analysis-log-adjust-${item.id}'),
              tooltip: strings.pick('Gör en justering', 'Make an adjustment'),
              onPressed: onAdjust,
              icon: const Icon(Icons.flag_outlined),
            ),
          if (canEdit && !struck)
            IconButton(
              key: Key('analysis-log-undo-${item.id}'),
              tooltip: strings.pick('Ångra', 'Undo'),
              onPressed: onUndo,
              icon: const Icon(Icons.undo),
            ),
        ],
      ),
    );
  }
}
