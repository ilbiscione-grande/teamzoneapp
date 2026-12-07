/// The match picture on screen (Live Analysis 2.0, step 4a): at half-time
/// in a sheet from the workspace, after the match in the review. Short
/// enough for the dressing room; the three messages are suggested and
/// edited, then saved by those who may plan the match.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';

const _resultText = {
  'working': ContentLabel('fungerar', 'working'),
  'partly': ContentLabel('fungerar delvis', 'partly working'),
  'not_working': ContentLabel('fungerar inte', 'not working'),
  'too_early': ContentLabel('för tidigt', 'too early'),
};

/// The half-time picture in a sheet.
Future<void> showMatchPicture(
  BuildContext context,
  LiveWorkspaceController controller,
  PictureScope scope,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (sheetContext) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.9,
    maxChildSize: 0.95,
    builder: (_, scroll) => ListView(
      key: const Key('live2-picture-sheet'),
      controller: scroll,
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      children: [
        MatchPictureView(
          controller: controller,
          scope: scope,
          onSaved: () => Navigator.of(sheetContext).pop(),
        ),
      ],
    ),
  ),
);

class MatchPictureView extends StatefulWidget {
  const MatchPictureView({
    super.key,
    required this.controller,
    required this.scope,
    this.onSaved,
  });

  final LiveWorkspaceController controller;
  final PictureScope scope;
  final VoidCallback? onSaved;

  @override
  State<MatchPictureView> createState() => _MatchPictureViewState();
}

class _MatchPictureViewState extends State<MatchPictureView> {
  Map<String, TextEditingController>? _text;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _text ??= {
      for (final entry
          in widget.controller
              .messages(widget.scope, swedish: AppStrings.of(context).isSwedish)
              .entries)
        entry.key: TextEditingController(text: entry.value),
    };
  }

  @override
  void dispose() {
    for (final text in _text!.values) {
      text.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final picture = controller.picture(widget.scope);
    final content = controller.content;
    String answer(PictureAnswer a) =>
        '${a.question.label.of(swedish: swedish)}: '
        '${answerText(a.question, a.values, swedish: swedish)}';
    String area(AnalysisItem flag) =>
        content.areas
            .where((a) => a.id == flag.detail['area'])
            .firstOrNull
            ?.label
            .of(swedish: swedish) ??
        '${flag.detail['area']}';
    String decision(PictureDecision d) => [
      decisionCommand(d.item, swedish: swedish),
      if (d.item.displayMinute != null) "${d.item.displayMinute}'",
      statusText(d.item.status, swedish: swedish).toLowerCase(),
      if (d.latest != null) _resultText[d.latest]?.of(swedish: swedish) ?? '',
    ].join(' · ');
    Widget section(String key, String title, List<String> lines) =>
        lines.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            key: Key('live2-picture-$key'),
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                for (final line in lines) Text('• $line'),
              ],
            ),
          );
    final edit = controller.canDecide;
    return Column(
      key: Key('live2-picture-${widget.scope.key}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.scope.after
              ? (swedish ? 'Matchbilden efter matchen' : 'The match picture')
              : (swedish
                    ? 'Halvtidsbild – ${widget.scope.period}:a halvlek'
                    : 'Half-time picture – half ${widget.scope.period}'),
          style: theme.textTheme.titleLarge,
        ),
        if (picture.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              swedish ? 'Inget registrerat än.' : 'Nothing registered yet.',
            ),
          ),
        // The team's own principles, from its package (step 4b).
        section('principles', swedish ? 'Vår spelidé' : 'Our playing idea', [
          for (final principle in content.principles)
            principle.label.of(swedish: swedish),
        ]),
        section('structure', swedish ? 'Grundstruktur' : 'Basic structure', [
          for (final a in picture.structure) answer(a),
        ]),
        for (final entry in picture.behaviours.entries)
          section(
            'behaviour-${entry.key}',
            situationLabel(entry.key).of(swedish: swedish),
            [for (final a in entry.value) answer(a)],
          ),
        section('threats', swedish ? 'Hot' : 'Threats', [
          for (final f in picture.threats)
            area(f) +
                (f.status == 'resolved'
                    ? (swedish ? ' (åtgärdat)' : ' (dealt with)')
                    : ''),
        ]),
        section('opportunities', swedish ? 'Möjligheter' : 'Opportunities', [
          for (final f in picture.opportunities) area(f),
        ]),
        section(
          'active',
          swedish ? 'Aktiva instruktioner' : 'Instructions in force',
          [for (final d in picture.active) decision(d)],
        ),
        section(
          'changes',
          swedish ? 'Genomförda förändringar' : 'Changes made',
          [
            for (final d in picture.changes)
              if (!picture.active.contains(d)) decision(d),
          ],
        ),
        section(
          'unclear',
          swedish ? 'Kvarstående frågetecken' : 'Still unclear',
          [
            for (final a in picture.unclear)
              a.question.label.of(swedish: swedish),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          swedish ? 'Tre budskap' : 'Three messages',
          style: theme.textTheme.titleMedium,
        ),
        for (final key in PictureMessage.all)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              key: Key('live2-message-$key'),
              controller: _text![key],
              readOnly: !edit,
              minLines: 1,
              maxLines: 3,
              maxLength: PictureMessage.maxLength,
              decoration: InputDecoration(
                labelText: PictureMessage.labels[key]!.of(swedish: swedish),
              ),
            ),
          ),
        if (edit)
          FilledButton(
            key: const Key('live2-picture-save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () {
              widget.onSaved?.call();
              unawaited(
                controller.savePicture(widget.scope, {
                  for (final entry in _text!.entries)
                    entry.key: entry.value.text,
                }),
              );
            },
            child: Text(
              controller.isSaved(widget.scope)
                  ? (swedish ? 'Spara ändringarna' : 'Save the changes')
                  : (swedish ? 'Spara budskapen' : 'Save the messages'),
            ),
          )
        else
          Text(
            swedish
                ? 'Budskapen sparas av den som får planera matchen.'
                : 'The messages are saved by whoever plans the match.',
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
