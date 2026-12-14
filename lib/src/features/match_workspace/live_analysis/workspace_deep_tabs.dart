/// Fördjupat's tabs (2026-12-14, replaces the block menu): **Föreslaget**
/// – what the analysis suggests now – and the tactical areas, so a coach
/// with time can go deeper by hand, free of the order the engine picks.
/// A tab lists its questions by level with what is answered; a tap puts
/// one on screen, to answer or correct.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

/// The suggested tab: what the engine asks for now.
const suggestedTab = 'suggested';

/// The tactical areas, in the order they stand, with their names.
const deepTabs = <String, ContentLabel>{
  suggestedTab: ContentLabel('Föreslaget', 'Suggested'),
  'press': ContentLabel('Press', 'Press'),
  'build_up': ContentLabel('Speluppbyggnad', 'Build-up'),
  'defence': ContentLabel('Försvar', 'Defence'),
  'transitions': ContentLabel('Omställningar', 'Transitions'),
  'set_pieces': ContentLabel('Fasta', 'Set pieces'),
};

/// The tab [area] belongs to, from its phase of play: their ball is
/// their build-up; ours is their press – or their defence, further up;
/// their win and loss of the ball are transitions; their shape goes with
/// defence. A package's own areas land by the same rule.
String tabOf(ContentArea area) {
  final situation = area.situation;
  if (area.id == 'set_pieces' || situation == 'set_piece') return 'set_pieces';
  return switch (situation) {
    'their_ball' => 'build_up',
    'they_win' || 'they_lose' => 'transitions',
    'our_ball' =>
      area.id == 'press' || area.id == 'our_build_up' ? 'press' : 'defence',
    _ => 'defence',
  };
}

/// The tabs the package has areas for, Föreslaget first.
List<String> usedTabs(AnalysisContent content) {
  final used = {for (final area in content.areas) tabOf(area)};
  return [
    for (final tab in deepTabs.keys)
      if (tab == suggestedTab || used.contains(tab)) tab,
  ];
}

/// On a phone: one button in the top bar where the block menu stood, so
/// the question keeps its room.
class DeepTabMenu extends StatelessWidget {
  const DeepTabMenu({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final label = deepTabs[controller.deepTab]!.of(swedish: swedish);
    return PopupMenuButton<String>(
      key: const Key('live2-tabs'),
      tooltip: swedish ? 'Område' : 'Area',
      initialValue: controller.deepTab,
      onSelected: (tab) => controller.deepTab = tab,
      itemBuilder: (context) => [
        for (final tab in usedTabs(controller.content))
          PopupMenuItem(
            key: Key('live2-tab-$tab'),
            value: tab,
            child: Text(deepTabs[tab]!.of(swedish: swedish)),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}

/// On a wide screen: the tabs in a row.
class DeepTabs extends StatelessWidget {
  const DeepTabs({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final used = usedTabs(controller.content).toSet();
    return SingleChildScrollView(
      key: const Key('live2-tabs'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final entry in deepTabs.entries)
            if (entry.key == suggestedTab || used.contains(entry.key))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: Key('live2-tab-${entry.key}'),
                  visualDensity: VisualDensity.compact,
                  showCheckmark: false,
                  label: Text(entry.value.of(swedish: swedish)),
                  selected: controller.deepTab == entry.key,
                  onSelected: (_) => controller.deepTab = entry.key,
                ),
              ),
        ],
      ),
    );
  }
}

/// A tab's questions by level, each with its answer if any.
class DeepAreaList extends StatelessWidget {
  const DeepAreaList({super.key, required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final content = controller.content;
    final tab = controller.deepTab;
    final areas = {
      for (final area in content.areas)
        if (tabOf(area) == tab) area.id,
    };
    final questions = [
      for (final question in content.questions)
        if (areas.contains(question.area)) question,
    ];
    final levels = <int, List<ContentQuestion>>{};
    for (final question in questions) {
      (levels[levelOf(content, question)] ??= []).add(question);
    }
    final suggested = {
      for (final suggestion in controller.result.suggestions)
        suggestion.question.id,
    };
    final shown = controller.current?.id;
    return Column(
      key: Key('live2-area-list-$tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final level in levels.keys.toList()..sort()) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              level < content.blocks.length
                  ? stageText(
                      content,
                      content.blocks[level].id,
                      swedish: swedish,
                    )
                  : '',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final question in levels[level]!)
            ListTile(
              key: Key('live2-area-q-${question.id}'),
              dense: true,
              selected: question.id == shown,
              title: Text(question.label.of(swedish: swedish)),
              subtitle: _answer(question, swedish),
              trailing: suggested.contains(question.id)
                  ? Icon(
                      Icons.circle,
                      size: 8,
                      color: theme.colorScheme.primary,
                      semanticLabel: swedish ? 'Föreslagen' : 'Suggested',
                    )
                  : null,
              onTap: () => controller.show(question),
            ),
        ],
      ],
    );
  }

  Widget? _answer(ContentQuestion question, bool swedish) {
    final answer = controller.state.answers[question.id];
    if (answer == null) return null;
    return Text(
      [
        for (final option in question.allAnswers)
          if (answer.values.contains(option.id))
            option.label.of(swedish: swedish),
      ].join(', '),
    );
  }
}
