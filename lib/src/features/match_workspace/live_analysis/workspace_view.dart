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
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/core_match_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/live_layout.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_mode_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_answers.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_deep_tabs.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_focus.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_question.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_situation.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_solutions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_top.dart';

class LiveAnalysisWorkspace extends StatefulWidget {
  const LiveAnalysisWorkspace({
    super.key,
    required this.sync,
    required this.loadMatch,
    required this.matchChanges,
    this.loadContent,
    this.onController,
  });

  final AnalysisSync sync;

  /// The controller once it is ready: Rapportering's analysis row (M5)
  /// reads the same one.
  final ValueChanged<LiveWorkspaceController>? onController;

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

  /// The tactical core's Matchläge (T3), for a match analysed with it.
  CoreMatchController? _core;

  /// The match's content could not be read by this build (D2): said, and
  /// no other package used in its place.
  MatchContent? _refused;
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
      final given = widget.loadContent;
      MatchContent? result;
      AnalysisContent content;
      if (given != null) {
        content = await given();
      } else {
        // A new analysis uses the core; one begun the old way keeps its
        // version (§14). A locked match follows its lock whatever is
        // asked (D2).
        final method = analysedWithOldMethod(widget.sync.analysis)
            ? 'levels'
            : 'core';
        result = await loadMatchContent(
          widget.sync.eventId,
          method: method,
          fetch: LiveAnalysisContentFeature.source.answer,
        );
        final found = result.content;
        if (found != null && result.usable) {
          content = found;
        } else if ((result.method ?? method) == 'levels') {
          // The old view always opened, on the app's package if need be.
          content = await loadBundledLiveAnalysisContent();
        } else {
          if (mounted) setState(() => _refused = result);
          return;
        }
      }
      if (!mounted) return;
      final controller = LiveWorkspaceController(
        sync: widget.sync,
        content: content,
        clock: () => analysisTimeNow(_match),
      );
      final core = content.isCore
          ? CoreMatchController(
              controller,
              unconfirmed: result?.status == MatchContentStatus.unconfirmed,
            )
          : null;
      setState(() {
        _controller = controller;
        _core = core;
        _refused = null;
      });
      _setMatch();
      // Rapportering's analysis row reads the old engine: only for a
      // match analysed the old way.
      if (core == null) widget.onController?.call(controller);
      // D4: the match's own content is here – registrations parked under
      // another version are brought in line and sent again, same ids.
      final locked = result?.locked;
      if (core != null &&
          result?.status == MatchContentStatus.ready &&
          locked != null &&
          widget.sync.parked.isNotEmpty) {
        await widget.sync.resendParked(
          locked,
          compatible: (item) => meansTheSameIn(content, item),
        );
      }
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

  /// Hämta igen (D4): the content read again, the view rebuilt on it.
  void _reload() {
    final core = _core, controller = _controller;
    setState(() {
      _core = null;
      _controller = null;
      _refused = null;
    });
    core?.dispose();
    controller?.dispose();
    unawaited(_open());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _debounce?.cancel();
    unawaited(_changes?.cancel());
    _core?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final swedish = AppStrings.of(context).isSwedish;
    final refused = _refused;
    if (refused != null) {
      return _Refused(result: refused, onReload: _reload);
    }
    final core = _core;
    if (core != null) {
      return CoreMatchBody(controller: core, onReload: _reload);
    }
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
    // Matchläge, the default (2026-12-13): the same analysis, simpler.
    if (controller.matchMode) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiveTopBar(controller: controller),
          Expanded(
            child: MatchModeBody(
              controller: controller,
              bar: _Actions(controller: controller),
            ),
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        // A tab of its own (2026-12-14): the question picked there, then
        // the area's questions by level.
        final question = controller.deepTab == suggestedTab
            ? _QuestionPane(controller: controller)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_inTab(controller)) _QuestionPane(controller: controller),
                  DeepAreaList(controller: controller),
                ],
              );
        final side = [
          LiveSolutions(controller: controller),
          OwnInstructionButton(controller: controller),
          LiveAnswers(controller: controller, alwaysOpen: true),
          _Ahead(controller: controller),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Narrow: the area tabs as a menu in the top bar.
            LiveTopBar(controller: controller, deepMenu: !wide),
            if (controller.focus != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: FocusBand(controller: controller),
              ),
            ActiveInstructions(controller: controller),
            if (wide) DeepTabs(controller: controller),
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
                        LiveSolutions(controller: controller),
                        OwnInstructionButton(controller: controller),
                        const SizedBox(height: 16),
                        LiveAnswers(controller: controller),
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

/// The question on screen belongs to the open tab.
bool _inTab(LiveWorkspaceController controller) {
  final question = controller.current;
  if (question == null) return false;
  final area = controller.content.areas
      .where((a) => a.id == question.area)
      .firstOrNull;
  return area != null && tabOf(area) == controller.deepTab;
}

class _QuestionPane extends StatelessWidget {
  const _QuestionPane({required this.controller});
  final LiveWorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final question = controller.current;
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
    // A lying phone (responsive R2): one line, the icon beside the word,
    // so the questions keep the height. Still 48 px to tap.
    final low =
        MediaQuery.sizeOf(context).height <
        shortBelowHeight * textScaleOf(context);
    Widget action(
      String key,
      IconData icon,
      String label,
      VoidCallback? onPressed,
    ) {
      final text = Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall,
      );
      return Expanded(
        child: TextButton(
          key: Key('live2-$key'),
          style: TextButton.styleFrom(
            minimumSize: Size.fromHeight(low ? 48 : 56),
            padding: const EdgeInsets.symmetric(horizontal: 2),
          ),
          onPressed: onPressed,
          child: low
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 20),
                    const SizedBox(width: 4),
                    Flexible(child: text),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [Icon(icon), text],
                ),
        ),
      );
    }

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

/// The match's content cannot be read by this build (D2): said plainly,
/// with what to do; no other package is used instead.
class _Refused extends StatelessWidget {
  const _Refused({required this.result, required this.onReload});
  final MatchContent result;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final offline = result.status == MatchContentStatus.unavailable;
    return Center(
      key: const Key('core-refused'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.update, size: 40, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(
              offline
                  ? (swedish
                        ? 'Matchens analysinnehåll kunde inte hämtas.'
                        : 'The match\'s analysis content could not be read.')
                  : (swedish
                        ? 'Matchen analyseras med innehåll som den här '
                              'versionen av appen inte kan läsa. Uppdatera '
                              'appen. Inget annat innehåll används i stället.'
                        : 'The match is analysed with content this version '
                              'of the app cannot read. Update the app. No '
                              'other content is used instead.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            if (result.problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '(${result.problem})',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('core-refused-reload'),
              onPressed: onReload,
              child: Text(swedish ? 'Försök igen' : 'Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
