/// The Live Analysis 2.0 workspace (step 1d): one question at a time, the
/// match picture as answers to tap and change, and Problem, Möjlighet,
/// Övrigt, Fast situation and Ångra always in reach. Phone: one column;
/// tablet and desktop: the question beside the picture. Shown in place of
/// the old Analys when [LiveAnalysis2.enabled].
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_question.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_solutions.dart';

class LiveAnalysisWorkspace extends StatefulWidget {
  const LiveAnalysisWorkspace({
    super.key,
    required this.sync,
    required this.loadMatch,
    required this.matchChanges,
    this.loadContent,
  });

  final AnalysisSync sync;

  /// The match clock and score, read again when [matchChanges] signals.
  final Future<MatchSnapshot?> Function() loadMatch;
  final Stream<void> matchChanges;

  /// Stand-in for tests; else the match's package (see
  /// [loadLiveAnalysisContent]).
  final Future<AnalysisContent> Function()? loadContent;

  @override
  State<LiveAnalysisWorkspace> createState() => _LiveAnalysisWorkspaceState();
}

class _LiveAnalysisWorkspaceState extends State<LiveAnalysisWorkspace> {
  LiveWorkspaceController? _controller;
  MatchSnapshot? _match;
  Timer? _ticker, _debounce;
  StreamSubscription<void>? _changes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
    unawaited(_loadMatch());
    _changes = widget.matchChanges.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(
        const Duration(milliseconds: 300),
        () => unawaited(_loadMatch()),
      );
    });
    // The minute moves the block; a coarse tick is enough.
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) => _setMatch());
  }

  Future<void> _open() async {
    try {
      final content =
          await (widget.loadContent?.call() ??
              loadLiveAnalysisContent(widget.sync.eventId));
      if (!mounted) return;
      final controller = LiveWorkspaceController(
        sync: widget.sync,
        content: content,
        clock: () => analysisTimeNow(_match),
      );
      setState(() => _controller = controller);
      _setMatch();
    } catch (error) {
      AppErrors.caught('live_workspace.open', error);
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _loadMatch() async {
    try {
      final match = await widget.loadMatch();
      if (!mounted || match == null) return;
      _match = match;
      _setMatch();
    } catch (error) {
      AppErrors.caught('live_workspace.loadMatch', error);
    }
  }

  void _setMatch() {
    final controller = _controller;
    if (controller == null) return;
    final time = analysisTimeNow(_match);
    final seconds = time.elapsedSeconds;
    final next = WorkspaceMatch(
      period: time.period,
      minute: seconds == null ? null : seconds ~/ 60,
      us: _match?.scoreUs ?? 0,
      them: _match?.scoreOpponent ?? 0,
    );
    final now = controller.match;
    if (now.period != next.period ||
        now.minute != next.minute ||
        now.us != next.us ||
        now.them != next.them) {
      controller.match = next;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _debounce?.cancel();
    unawaited(_changes?.cancel());
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final swedish = AppStrings.of(context).isSwedish;
    if (controller == null) {
      return Center(
        child: _failed
            ? Text(
                swedish
                    ? 'Analysen kunde inte öppnas.'
                    : 'The analysis could not be opened.',
              )
            : const CircularProgressIndicator(),
      );
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _Workspace(controller: controller),
    );
  }
}

class _Workspace extends StatelessWidget {
  const _Workspace({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        final question = _QuestionPane(controller: controller);
        final side = [
          LiveSolutions(controller: controller),
          OwnInstructionButton(controller: controller),
          _Picture(controller: controller),
          _Flags(controller: controller),
          _Ahead(controller: controller),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(controller: controller),
            _Blocks(controller: controller),
            ActiveInstructions(controller: controller),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: SingleChildScrollView(child: question),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          flex: 2,
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: side,
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      children: [
                        question,
                        _Flags(controller: controller),
                        LiveSolutions(controller: controller),
                        OwnInstructionButton(controller: controller),
                        const SizedBox(height: 16),
                        _Picture(controller: controller),
                      ],
                    ),
            ),
            _Actions(controller: controller),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final match = controller.match;
    final (icon, text) = switch (controller.sync.state) {
      AnalysisSyncState.synced => (
        Icons.cloud_done_outlined,
        swedish ? 'Synkat' : 'Synced',
      ),
      AnalysisSyncState.pending => (Icons.cloud_upload_outlined, '…'),
      AnalysisSyncState.offline => (
        Icons.cloud_off_outlined,
        swedish ? 'Offline' : 'Offline',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          // Narrow phones: the score and minute shrink, never overflow.
          Expanded(
            child: Text(
              [
                '${match.us}–${match.them}',
                if (match.minute != null) "${match.minute! + 1}'",
                if (match.period != null)
                  swedish
                      ? '${match.period}:a halvlek'
                      : 'Half ${match.period}',
              ].join(' · '),
              key: const Key('live2-header'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          // Step 4a: the half-time picture with the three messages.
          IconButton(
            key: const Key('live2-picture'),
            tooltip: swedish ? 'Matchbild och budskap' : 'Match picture',
            icon: const Icon(Icons.summarize_outlined),
            onPressed: () => unawaited(
              showMatchPicture(
                context,
                controller,
                PictureScope.halfTime(match.period ?? 1),
              ),
            ),
          ),
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(text, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// The blocks, with how far each has come; a tap goes there.
class _Blocks extends StatelessWidget {
  const _Blocks({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final progress = {
      for (final item in controller.result.progress) item.block.id: item,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SegmentedButton<String>(
        key: const Key('live2-blocks'),
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          for (final block in controller.content.blocks)
            ButtonSegment(
              value: block.id,
              label: Text(
                _blockText(block, progress[block.id], swedish),
                key: Key('live2-block-${block.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        selected: {?controller.block},
        emptySelectionAllowed: true,
        onSelectionChanged: (value) {
          if (value.isNotEmpty) controller.chooseBlock(value.first);
        },
      ),
    );
  }

  String _blockText(ContentBlock block, BlockProgress? progress, bool sv) {
    final label = block.label.of(swedish: sv);
    if (progress == null || progress.relevant == 0) return label;
    return '$label ${progress.answered}/${progress.relevant}';
  }
}

class _QuestionPane extends StatelessWidget {
  const _QuestionPane({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final question = controller.current;
    if (question == null && controller.shareTaken) {
      // The block's share is asked (step 4c): rest, more is one tap away.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          key: const Key('live2-share-taken'),
          children: [
            Text(
              swedish
                  ? 'Det räcker för det här blocket. Titta på matchen.'
                  : 'That is enough for this block. Watch the match.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('live2-more'),
              onPressed: controller.askMore,
              child: Text(swedish ? 'Fler frågor' : 'More questions'),
            ),
          ],
        ),
      );
    }
    if (question == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(
          swedish
              ? 'Inget mer föreslaget här. Gå vidare, eller välj i Övrigt.'
              : 'Nothing more suggested here. Move on, or pick in Other.',
          key: const Key('live2-empty'),
          textAlign: TextAlign.center,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: LiveQuestionCard(
        key: ValueKey('live2-card-${question.id}'),
        question: question,
        heading: QuestionHeading(
          content: controller.content,
          question: question,
        ),
        why: controller.why(question),
        enabled: controller.canEdit,
        onAnswer: (values) => unawaited(controller.answer(question, values)),
        onSkip: () => controller.skip(question),
      ),
    );
  }
}

/// Matchbilden: the current answers, a tap to change. An answer to verify
/// is marked.
class _Picture extends StatelessWidget {
  const _Picture({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final answers = controller.answers;
    final standing = controller.result.standing;
    // Grouped by area, in the package's order, under its situation.
    final groups = <String, List<Widget>>{};
    for (final question in controller.content.questions) {
      if (answers[question.id] == null ||
          standing[question.id] == AnswerStanding.historical) {
        continue;
      }
      groups
          .putIfAbsent(question.area, () => [])
          .add(
            ActionChip(
              key: Key('live2-picture-${question.id}'),
              avatar: standing[question.id] == AnswerStanding.stale
                  ? const Icon(Icons.error_outline, size: 18)
                  : null,
              label: Text(
                _pictureText(
                  question,
                  answerValues(answers[question.id]!),
                  swedish,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () => unawaited(
                showLiveQuestionSheet(context, controller, question),
              ),
            ),
          );
    }
    if (groups.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final area in controller.content.areas)
          if (groups[area.id] != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SituationTag(
                    content: controller.content,
                    area: area.id,
                    compact: true,
                  ),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 6, children: groups[area.id]!),
                ],
              ),
            ),
      ],
    );
  }

  /// With its short name when the package gives one ("Uppspelsform:
  /// 3+2"); a formation or named answer otherwise stands alone; a yes/no
  /// always says what it answers.
  String _pictureText(ContentQuestion question, Set<String> values, bool sv) {
    final text = answerText(question, values, swedish: sv);
    final short = question.short;
    if (short != null) return '${short.of(swedish: sv)}: $text';
    if (!standardAnswerTypes.contains(question.type) ||
        question.type == 'formation') {
      return text;
    }
    final name = question.label.of(swedish: sv);
    final cut = name.length > 22 ? '${name.substring(0, 21)}…' : name;
    return '$cut: $text';
  }
}

/// Open Problem/Möjlighet; the tick marks one dealt with.
class _Flags extends StatelessWidget {
  const _Flags({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final flags = controller.flags;
    if (flags.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final flag in flags)
            InputChip(
              key: Key('live2-flag-${flag.id}'),
              avatar: Icon(
                flag.detail['type'] == 'problem'
                    ? Icons.report_problem_outlined
                    : Icons.lightbulb_outline,
                size: 18,
              ),
              label: Text(flag.label(swedish: swedish)),
              deleteIcon: const Icon(Icons.check, size: 18),
              deleteButtonTooltipMessage: swedish ? 'Klart' : 'Dealt with',
              onDeleted: controller.canEdit
                  ? () => unawaited(controller.resolve(flag))
                  : null,
            ),
        ],
      ),
    );
  }
}

/// What comes next: a tap takes it now.
class _Ahead extends StatelessWidget {
  const _Ahead({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final ahead = controller.upcoming();
    if (ahead.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            swedish ? 'Sedan' : 'Then',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          for (final suggestion in ahead)
            ListTile(
              key: Key('live2-ahead-${suggestion.question.id}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                suggestion.question.label.of(swedish: swedish),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => controller.show(suggestion.question),
            ),
        ],
      ),
    );
  }
}

/// Always in reach, at the thumb.
class _Actions extends StatelessWidget {
  const _Actions({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final edit = controller.canEdit;
    Widget action(
      String key,
      IconData icon,
      String label,
      VoidCallback? onPressed,
    ) => Expanded(
      child: TextButton(
        key: Key('live2-$key'),
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 2),
        ),
        onPressed: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
    return Material(
      elevation: 3,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            action(
              'problem',
              Icons.report_problem_outlined,
              'Problem',
              edit
                  ? () => unawaited(
                      showLiveFlagSheet(context, controller, 'problem'),
                    )
                  : null,
            ),
            action(
              'opportunity',
              Icons.lightbulb_outline,
              swedish ? 'Möjlighet' : 'Opportunity',
              edit
                  ? () => unawaited(
                      showLiveFlagSheet(context, controller, 'opportunity'),
                    )
                  : null,
            ),
            action(
              'set-piece',
              Icons.flag_outlined,
              swedish ? 'Fast sit.' : 'Set piece',
              edit
                  ? () => unawaited(showLiveSetPieceSheet(context, controller))
                  : null,
            ),
            action(
              'other',
              Icons.list_alt_outlined,
              swedish ? 'Övrigt' : 'Other',
              () => unawaited(showLiveOtherSheet(context, controller)),
            ),
            action(
              'undo',
              Icons.undo,
              swedish ? 'Ångra' : 'Undo',
              controller.canUndo ? () => unawaited(controller.undo()) : null,
            ),
          ],
        ),
      ),
    );
  }
}
