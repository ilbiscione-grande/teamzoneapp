/// Deciding in the workspace (Live Analysis 2.0, step 2b): choose, adapt
/// or save a solution; the coach's own instruction; the instructions in
/// force as a strip at the top, each one tap from its next step and its
/// evaluation (2c).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_evaluate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

const _statusText = {
  'suggested': ContentLabel('Sparad', 'Saved'),
  'chosen': ContentLabel('Vald', 'Chosen'),
  'communicated': ContentLabel('Kommunicerad', 'Communicated'),
  'active': ContentLabel('Aktiv', 'Active'),
  'evaluated': ContentLabel('Utvärderad', 'Evaluated'),
  'adjusted': ContentLabel('Justerad', 'Adjusted'),
  'closed': ContentLabel('Avslutad', 'Closed'),
  'replaced': ContentLabel('Ersatt', 'Replaced'),
};

/// The button that takes a decision to [status].
const _stepText = {
  'communicated': ContentLabel('Kommunicerad', 'Communicated'),
  'active': ContentLabel('Aktivera', 'Activate'),
};

String statusText(String? status, {required bool swedish}) =>
    _statusText[status]?.of(swedish: swedish) ?? status ?? '';

/// Before a decision in [area]: what is already in force there. Null:
/// called off; empty: keep both; else replace these.
Future<List<AnalysisItem>?> confirmConflicts(
  BuildContext context,
  LiveWorkspaceController controller,
  String area,
) async {
  final conflicts = controller.conflicts(area);
  if (conflicts.isEmpty) return const [];
  final swedish = AppStrings.of(context).isSwedish;
  final names = conflicts
      .map((item) => decisionCommand(item, swedish: swedish))
      .join(', ');
  final answer = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('live2-conflict'),
      title: Text(swedish ? 'Redan i kraft här' : 'Already in force here'),
      content: Text(
        swedish
            ? '$names gäller i samma område. Ersätt, eller behåll båda?'
            : '$names applies in the same area. Replace it, or keep both?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(swedish ? 'Avbryt' : 'Cancel'),
        ),
        TextButton(
          key: const Key('live2-conflict-keep'),
          onPressed: () => Navigator.of(dialogContext).pop('keep'),
          child: Text(swedish ? 'Behåll båda' : 'Keep both'),
        ),
        FilledButton(
          key: const Key('live2-conflict-replace'),
          onPressed: () => Navigator.of(dialogContext).pop('replace'),
          child: Text(swedish ? 'Ersätt' : 'Replace'),
        ),
      ],
    ),
  );
  return switch (answer) {
    'replace' => conflicts,
    'keep' => const [],
    _ => null,
  };
}

/// The buttons under a solution: Välj, Anpassa, Spara till senare. Pops
/// [sheetContext] when done.
class SolutionActions extends StatelessWidget {
  const SolutionActions({
    super.key,
    required this.controller,
    required this.solution,
    required this.sheetContext,
  });

  final LiveWorkspaceController controller;
  final SolutionSuggestion solution;
  final BuildContext sheetContext;

  Future<void> _decide(BuildContext context, {String? instruction}) async {
    final replaces = await confirmConflicts(
      context,
      controller,
      solution.response.area,
    );
    if (replaces == null || !sheetContext.mounted) return;
    Navigator.of(sheetContext).pop();
    await controller.decideSolution(
      solution,
      decide: true,
      instruction: instruction,
      replaces: replaces,
    );
  }

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    if (!controller.canEdit) return const SizedBox.shrink();
    final decide = controller.canDecide;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (decide) ...[
            FilledButton(
              key: const Key('live2-choose'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => unawaited(_decide(context)),
              child: Text(swedish ? 'Välj' : 'Choose'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('live2-adapt'),
              onPressed: () async {
                final text = await showInstructionSheet(
                  context,
                  command: solution.response.command.of(swedish: swedish),
                  instruction: solution.response.instruction.of(
                    swedish: swedish,
                  ),
                );
                if (text != null && context.mounted) {
                  await _decide(context, instruction: text.instruction);
                }
              },
              child: Text(swedish ? 'Anpassa och välj' : 'Adapt and choose'),
            ),
          ] else
            Text(
              swedish
                  ? 'Att välja en lösning kräver rätt att planera matchen.'
                  : 'Choosing a solution needs the right to plan the match.',
            ),
          TextButton(
            key: const Key('live2-save'),
            onPressed: () {
              Navigator.of(sheetContext).pop();
              unawaited(controller.decideSolution(solution, decide: false));
            },
            child: Text(swedish ? 'Spara till senare' : 'Save for later'),
          ),
        ],
      ),
    );
  }
}

/// A command and an instruction to write (own) or adapt (given).
Future<({String command, String instruction})?> showInstructionSheet(
  BuildContext context, {
  String command = '',
  String instruction = '',
  bool own = false,
}) => showModalBottomSheet<({String command, String instruction})>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (sheetContext) =>
      _InstructionForm(command: command, instruction: instruction, own: own),
);

class _InstructionForm extends StatefulWidget {
  const _InstructionForm({
    required this.command,
    required this.instruction,
    required this.own,
  });
  final String command, instruction;
  final bool own;

  @override
  State<_InstructionForm> createState() => _InstructionFormState();
}

class _InstructionFormState extends State<_InstructionForm> {
  late final _command = TextEditingController(text: widget.command);
  late final _instruction = TextEditingController(text: widget.instruction);

  @override
  void dispose() {
    _command.dispose();
    _instruction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.own)
            TextField(
              key: const Key('live2-own-command'),
              controller: _command,
              autofocus: true,
              maxLength: 40,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: swedish ? 'Kommando' : 'Command',
              ),
              onChanged: (_) => setState(() {}),
            ),
          TextField(
            key: const Key('live2-instruction'),
            controller: _instruction,
            maxLines: 5,
            minLines: 3,
            maxLength: maxInstructionLength,
            decoration: InputDecoration(
              labelText: swedish ? 'Instruktion' : 'Instruction',
            ),
          ),
          FilledButton(
            key: const Key('live2-instruction-done'),
            onPressed: _command.text.trim().isEmpty && widget.own
                ? null
                : () => Navigator.of(context).pop((
                    command: _command.text.trim(),
                    instruction: _instruction.text.trim(),
                  )),
            child: Text(swedish ? 'Välj' : 'Choose'),
          ),
        ],
      ),
    );
  }
}

/// The coach's own instruction: area, then command and text.
Future<void> decideOwnInstruction(
  BuildContext context,
  LiveWorkspaceController controller,
) async {
  final swedish = AppStrings.of(context).isSwedish;
  final area = await showModalBottomSheet<ContentArea>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Text(
          swedish ? 'Egen instruktion – var?' : 'Own instruction – where?',
          style: Theme.of(sheetContext).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        for (final area in controller.content.areas.where((a) => a.flaggable))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.tonal(
              key: Key('live2-own-area-${area.id}'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => Navigator.of(sheetContext).pop(area),
              child: Text(area.label.of(swedish: swedish)),
            ),
          ),
      ],
    ),
  );
  if (area == null || !context.mounted) return;
  final text = await showInstructionSheet(context, own: true);
  if (text == null || !context.mounted) return;
  final replaces = await confirmConflicts(context, controller, area.id);
  if (replaces == null) return;
  await controller.decideOwn(
    text.command,
    text.instruction,
    area,
    replaces: replaces,
  );
}

/// The instructions in force and those saved, at the top: one tap opens
/// one, with its next step.
class ActiveInstructions extends StatelessWidget {
  const ActiveInstructions({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final items = [...controller.inForce, ...controller.saved];
    if (items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 48,
      child: ListView(
        key: const Key('live2-active'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                key: Key('live2-decision-${item.id}'),
                // A quiet reminder: on the pitch a while, not evaluated.
                avatar: controller.needsEvaluation(item)
                    ? Icon(
                        Icons.rate_review_outlined,
                        key: Key('live2-remind-${item.id}'),
                        size: 18,
                        color: Theme.of(context).colorScheme.tertiary,
                      )
                    : Icon(
                        item.status == 'active'
                            ? Icons.play_arrow
                            : item.status == 'suggested'
                            ? Icons.bookmark_border
                            : Icons.check,
                        size: 18,
                      ),
                // The icon tells the status, the word is in the tooltip
                // (2026-12-12: less to read at the top).
                tooltip: statusText(item.status, swedish: swedish),
                label: Text(decisionCommand(item, swedish: swedish)),
                onPressed: () =>
                    unawaited(_showDecisionSheet(context, controller, item)),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _showDecisionSheet(
  BuildContext context,
  LiveWorkspaceController controller,
  AnalysisItem item,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (sheetContext) {
    final theme = Theme.of(sheetContext);
    final swedish = AppStrings.of(sheetContext).isSwedish;
    final next = controller.nextStep(item);
    final decide = controller.canDecide;
    void act(Future<void> Function() action) {
      Navigator.of(sheetContext).pop();
      unawaited(action());
    }

    final context_ = item.detail['context'];
    final minute = context_ is Map ? context_['minute'] : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        key: const Key('live2-decision-sheet'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SituationTag(
            content: controller.content,
            area: '${item.detail['area']}',
          ),
          const SizedBox(height: 8),
          Text(
            decisionCommand(item, swedish: swedish),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            [
              statusText(item.status, swedish: swedish),
              if (minute != null) "$minute'",
              if (item.detail['own'] == true) swedish ? 'egen' : 'own',
              if (item.detail['adapted'] == true)
                swedish ? 'anpassad' : 'adapted',
            ].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if ('${item.detail['instruction'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '${item.detail['instruction']}',
              style: theme.textTheme.bodyLarge,
            ),
          ],
          const SizedBox(height: 16),
          if (decide && item.status == 'suggested')
            FilledButton(
              key: const Key('live2-decide-saved'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => act(() => controller.decideSaved(item)),
              child: Text(swedish ? 'Välj' : 'Choose'),
            ),
          if (decide && next != null)
            FilledButton(
              key: const Key('live2-next-step'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => act(() => controller.advance(item)),
              child: Text(_stepText[next]!.of(swedish: swedish)),
            ),
          DecisionEvaluation(
            controller: controller,
            item: item,
            sheetContext: sheetContext,
            outer: context,
          ),
          if (decide && item.status != 'suggested')
            TextButton(
              key: const Key('live2-close'),
              onPressed: () => act(() => controller.close(item)),
              child: Text(swedish ? 'Avsluta' : 'Close'),
            ),
        ],
      ),
    );
  },
);

/// Opens the coach's own instruction; only for those who may decide.
class OwnInstructionButton extends StatelessWidget {
  const OwnInstructionButton({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    if (!controller.canDecide) return const SizedBox.shrink();
    final swedish = AppStrings.of(context).isSwedish;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        key: const Key('live2-own'),
        icon: const Icon(Icons.edit_note),
        label: Text(swedish ? 'Egen instruktion' : 'Own instruction'),
        onPressed: () => unawaited(decideOwnInstruction(context, controller)),
      ),
    );
  }
}
