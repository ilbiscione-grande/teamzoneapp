/// After the match (Live Analysis 2.0, step 4a, spec §23): finish the
/// evaluations left open, the match picture with its three messages, the
/// half-time messages, and the whole match in order – answers, Problem and
/// Möjlighet, decisions, evaluations, set pieces and experiences.
///
/// A match analysed the old way shows [fallback] (its review) instead, so
/// historical analyses keep their view.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences_view.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_draft.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solution_editing.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_controller.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_decide.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_evaluate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_picture.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_records.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_sheets.dart';

const _kinds = {
  LiveKind.answer,
  LiveKind.flag,
  LiveKind.decision,
  LiveKind.evaluation,
  LiveKind.setPiece,
  AnalysisKind.summary,
};

const _resultText = {
  'working': ContentLabel('Fungerar', 'Working'),
  'partly': ContentLabel('Delvis', 'Partly'),
  'not_working': ContentLabel('Fungerar inte', 'Not working'),
  'too_early': ContentLabel('För tidigt', 'Too early'),
};

class LiveAnalysisReview extends StatefulWidget {
  const LiveAnalysisReview({
    super.key,
    required this.eventId,
    required this.services,
    required this.fallback,
    this.store = const SharedPreferencesAnalysisStore(),
    this.loadContent,
  });

  final String eventId;
  final MatchAnalysisServices services;
  final Widget fallback;
  final AnalysisLocalStore store;
  final Future<AnalysisContent> Function()? loadContent;

  @override
  State<LiveAnalysisReview> createState() => _LiveAnalysisReviewState();
}

class _LiveAnalysisReviewState extends State<LiveAnalysisReview> {
  late final AnalysisSync _sync;
  LiveWorkspaceController? _controller;

  @override
  void initState() {
    super.initState();
    _sync = AnalysisSync(
      eventId: widget.eventId,
      services: widget.services,
      store: widget.store,
    )..addListener(_changed);
    unawaited(
      _sync.open().catchError(
        (Object error) => AppErrors.caught('live_review.open', error),
      ),
    );
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final content =
          await (widget.loadContent ??
              () => loadLiveAnalysisContent(widget.eventId))();
      if (!mounted) return;
      setState(
        () => _controller = LiveWorkspaceController(
          sync: _sync,
          content: content,
          store: widget.store,
          // After the match there is no clock: the minute is unknown.
          clock: () => const AnalysisTime(
            period: null,
            elapsedSeconds: null,
            displayMinute: null,
            clockSource: 'device',
          ),
        )..addListener(_changed),
      );
    } catch (error) {
      AppErrors.caught('live_review.content', error);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller
      ?..removeListener(_changed)
      ..dispose();
    _sync
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_sync.available) return const SizedBox.shrink();
    final items = [
      for (final item in _sync.analysis.items.values)
        if (item.isActive && _kinds.contains(item.kind)) item,
    ];
    final decisions = {
      for (final item in items)
        if (item.kind == LiveKind.decision) item.id,
    };
    // The old flow also makes `evaluation` and `summary` items: only those
    // tied to the new decisions and pictures belong here.
    items.removeWhere(
      (item) =>
          (item.kind == LiveKind.evaluation &&
              !item.relatedIds.any(decisions.contains)) ||
          (item.kind == AnalysisKind.summary &&
              !'${item.definitionKey}'.startsWith('live2.')),
    );
    final newFlow = items.isNotEmpty;
    if (_sync.loaded && !newFlow) return widget.fallback;
    final controller = _controller;
    if (controller == null || !newFlow) return const SizedBox.shrink();
    return _Review(controller: controller, items: items);
  }
}

class _Review extends StatelessWidget {
  const _Review({required this.controller, required this.items});
  final LiveWorkspaceController controller;
  final List<AnalysisItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final open = [
      for (final decision in decisionItems(controller.analysis))
        if (controller.canEvaluate(decision) &&
            controller.evaluationsOf(decision).isEmpty)
          decision,
    ];
    final halves = [
      for (final period in [1, 2, 3, 4])
        if (savedPicture(controller.analysis, PictureScope.halfTime(period))
            case final AnalysisItem saved)
          (period, saved),
    ];
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    return Card(
      key: const Key('live2-review'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              swedish ? 'Taktisk efteranalys' : 'Tactical review',
              style: theme.textTheme.titleLarge,
            ),
            if (open.isNotEmpty) ...[
              heading(
                swedish ? 'Slutför utvärderingarna' : 'Finish the evaluations',
              ),
              for (final decision in open)
                _OpenEvaluation(controller: controller, decision: decision),
            ],
            const SizedBox(height: 12),
            MatchPictureView(
              controller: controller,
              scope: const PictureScope.after(),
            ),
            if (halves.isNotEmpty) ...[
              heading(swedish ? 'Budskap i halvtid' : 'Half-time messages'),
              for (final (period, saved) in halves)
                Padding(
                  key: Key('live2-review-half-$period'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    [
                      swedish
                          ? 'Efter $period:a halvlek'
                          : 'After half $period',
                      for (final key in PictureMessage.all)
                        if ('${saved.detail[key] ?? ''}'.isNotEmpty)
                          '${PictureMessage.labels[key]!.of(swedish: swedish)}: '
                              '${saved.detail[key]}',
                    ].join('\n'),
                  ),
                ),
            ],
            heading(swedish ? 'Matchen i ordning' : 'The match in order'),
            ..._chronology(context, swedish),
          ],
        ),
      ),
    );
  }

  List<Widget> _chronology(BuildContext context, bool swedish) {
    final theme = Theme.of(context);
    final content = controller.content;
    final sorted = [...items]
      ..sort((a, b) {
        final byPeriod = (a.period ?? 99).compareTo(b.period ?? 99);
        if (byPeriod != 0) return byPeriod;
        final bySecond = (a.elapsedSeconds ?? 1 << 30).compareTo(
          b.elapsedSeconds ?? 1 << 30,
        );
        if (bySecond != 0) return bySecond;
        return a.recordedAt.compareTo(b.recordedAt);
      });
    String areaName(Object? id) =>
        content.areas
            .where((a) => a.id == id)
            .firstOrNull
            ?.label
            .of(swedish: swedish) ??
        '$id';
    String text(AnalysisItem item) {
      switch (item.kind) {
        case LiveKind.answer:
          final question = content.question('${item.definitionKey}');
          final values = answerValues(item);
          return [
                question?.label.of(swedish: swedish) ?? '${item.definitionKey}',
                if (question != null)
                  answerText(question, values, swedish: swedish)
                else
                  values.join(', '),
              ].join(': ') +
              (item.relatedIds.isNotEmpty
                  ? (swedish ? ' (ändrat)' : ' (changed)')
                  : '');
        case LiveKind.flag when item.detail['type'] == changeFlag:
          return '${swedish ? 'De har ändrat sig' : 'They changed'}: '
              '${areaName(item.detail['area'])}';
        case LiveKind.flag:
          return '${item.detail['type'] == 'problem' ? 'Problem' : (swedish ? 'Möjlighet' : 'Opportunity')}: '
              '${areaName(item.detail['area'])}'
              '${item.status == 'resolved' ? (swedish ? ' (åtgärdat)' : ' (dealt with)') : ''}';
        case LiveKind.decision:
          return '${swedish ? 'Beslut' : 'Decision'}: '
              '${decisionCommand(item, swedish: swedish)} · '
              '${statusText(item.status, swedish: swedish).toLowerCase()}';
        case LiveKind.evaluation:
          return '${swedish ? 'Utvärdering' : 'Evaluation'}: '
              '${decisionCommand(item, swedish: swedish)} · '
              '${_resultText[item.status]?.of(swedish: swedish) ?? item.status}'
              '${item.detail['type'] == 'deep' ? (swedish ? ' (fördjupad)' : ' (deep)') : ''}';
        case LiveKind.setPiece:
          final type = setPieceTypes
              .where((t) => t.id == item.detail['type'])
              .firstOrNull;
          return '${swedish ? 'Fast situation' : 'Set piece'}: '
              '${type?.label.of(swedish: swedish) ?? item.detail['type']}'
              ' (${setPieceSides[item.detail['side']]?.of(swedish: swedish) ?? ''})';
        default:
          return '${swedish ? 'Budskap' : 'Messages'}: ${item.label(swedish: swedish)}';
      }
    }

    final experiences = [
      for (final experience in controller.bank)
        if (experience.eventId == controller.sync.eventId) experience,
    ];
    return [
      for (final item in sorted)
        Padding(
          key: Key('live2-review-item-${item.id}'),
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  [
                    if (item.period != null) '${item.period}:',
                    if (item.displayMinute != null) "${item.displayMinute}'",
                  ].join(' '),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Expanded(child: Text(text(item))),
              if (_savable(item))
                TextButton(
                  key: Key('live2-review-save-${item.id}'),
                  onPressed: () => unawaited(_saveAsSolution(context, item)),
                  child: Text(
                    swedish ? 'Spara som lösning' : 'Save as solution',
                  ),
                ),
            ],
          ),
        ),
      for (final experience in experiences)
        Padding(
          key: Key('live2-review-experience-${experience.id}'),
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${swedish ? 'Erfarenhet' : 'Experience'}: '
            '${content.response(experience.responseKey)?.command.of(swedish: swedish) ?? experience.responseKey}'
            ' · ${classText[experience.classification]?.of(swedish: swedish) ?? experience.classification}',
          ),
        ),
    ];
  }
}

/// E5: an own instruction can become one of the team's solutions.
extension on _Review {
  bool _savable(AnalysisItem item) =>
      item.kind == LiveKind.decision &&
      item.definitionKey == ownResponse &&
      controller.canDecide &&
      controller.analysis.teamId != null;

  /// The form, filled with the instruction's area, text and the answers
  /// given when it was decided (as Bygger på).
  Future<void> _saveAsSolution(BuildContext context, AnalysisItem item) =>
      editTeamSolution(
        context,
        teamId: controller.analysis.teamId!,
        start: (store) => draftFromOwn(
          area: '${item.detail['area'] ?? ''}',
          command: decisionCommand(item, swedish: true),
          instruction: '${item.detail['instruction'] ?? ''}',
          answers: switch (item.detail['context']) {
            {'answers': final Map<String, dynamic> answers} => answers,
            _ => const {},
          },
          content: store.content,
        ),
      );
}

/// A decision that was on the pitch but never evaluated: one tap, or the
/// deep evaluation.
class _OpenEvaluation extends StatelessWidget {
  const _OpenEvaluation({required this.controller, required this.decision});
  final LiveWorkspaceController controller;
  final AnalysisItem decision;

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    return Padding(
      key: Key('live2-review-open-${decision.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            decisionCommand(decision, swedish: swedish),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final result in evaluationResults)
                FilledButton.tonal(
                  key: Key('live2-review-eval-${decision.id}-$result'),
                  onPressed: () =>
                      unawaited(controller.evaluateQuick(decision, result)),
                  child: Text(_resultText[result]!.of(swedish: swedish)),
                ),
              TextButton(
                key: Key('live2-review-deep-${decision.id}'),
                onPressed: () => unawaited(
                  showDeepEvaluation(context, controller, decision),
                ),
                child: Text(swedish ? 'Fördjupad' : 'Deep'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
