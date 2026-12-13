/// Match → Erfarenheter (Live Analysis 2.0, step 3c, spec §17): the team's
/// tactical experiences, searchable and filtered by solution, class and
/// half, with the recurring execution problems that may be training needs.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experience_match.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/experiences.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/workspace_content.dart';

const classText = {
  'positive': ContentLabel('Positiv', 'Positive'),
  'adjust': ContentLabel('Justera', 'Adjust'),
  'reconsider': ContentLabel('Ompröva', 'Reconsider'),
  'insufficiently_tested': ContentLabel(
    'Otillräckligt testad',
    'Not fully tested',
  ),
  'not_fair_test': ContentLabel('Ej rättvisande test', 'Not a fair test'),
  'insufficient_data': ContentLabel('För lite underlag', 'Too little to go on'),
  'preliminary': ContentLabel('Preliminär', 'Preliminary'),
};

const _resultText = {
  'working': ContentLabel('Fungerade', 'Worked'),
  'partly': ContentLabel('Fungerade delvis', 'Partly'),
  'not_working': ContentLabel('Fungerade inte', 'Did not work'),
  'too_early': ContentLabel('För tidigt', 'Too early'),
};

const _executionText = {
  'good': ContentLabel('genomförande bra', 'carried out well'),
  'partly': ContentLabel('genomförande delvis', 'carried out partly'),
  'poor': ContentLabel('genomförande brast', 'carried out poorly'),
};

/// The spec's examples of what to train (§25); the package names them by
/// id only.
const _trainingText = {
  'press_triggers': ContentLabel('Pressutlösare', 'Pressing triggers'),
  'press_angles': ContentLabel('Pressvinklar', 'Pressing angles'),
  'support': ContentLabel('Understöd', 'Support'),
  'central_cover': ContentLabel('Central täckning', 'Central cover'),
  'rest_defence': ContentLabel('Restförsvar', 'Rest defence'),
};

class TacticalExperiencesView extends StatefulWidget {
  const TacticalExperiencesView({
    super.key,
    required this.teamId,
    this.source,
    this.loadContent,
  });

  final String teamId;
  final TacticalExperienceSource? source;
  final Future<AnalysisContent> Function()? loadContent;

  @override
  State<TacticalExperiencesView> createState() =>
      _TacticalExperiencesViewState();
}

class _TacticalExperiencesViewState extends State<TacticalExperiencesView> {
  AnalysisContent? _content;
  List<Experience>? _all;
  String? _problem;
  final _query = TextEditingController();
  String? _response, _class;
  int? _period;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final content =
          await (widget.loadContent ?? loadBundledLiveAnalysisContent)();
      final rows = await (widget.source ?? TacticalExperienceFeature.source)
          .list(widget.teamId);
      if (!mounted) return;
      setState(() {
        _content = content;
        _all = [for (final row in rows) Experience.fromJson(row)];
        _problem = null;
      });
    } on AnalysisRejected {
      if (mounted) setState(() => _problem = 'denied');
    } catch (_) {
      if (mounted) setState(() => _problem = 'offline');
    }
  }

  String _name(Experience experience, bool swedish) {
    final response = _content?.response(experience.responseKey);
    if (response != null) return response.command.of(swedish: swedish);
    final own = experience.instruction;
    return own != null && own.isNotEmpty ? own : experience.responseKey;
  }

  List<Experience> _shown(bool swedish) {
    final query = _query.text.trim().toLowerCase();
    return [
      for (final experience in _all ?? const <Experience>[])
        if ((_response == null || experience.responseKey == _response) &&
            (_class == null || experience.classification == _class) &&
            (_period == null || experience.period == _period) &&
            (query.isEmpty ||
                [
                  experience.opponent,
                  experience.comment,
                  experience.instruction,
                  _name(experience, swedish),
                ].any((text) => (text ?? '').toLowerCase().contains(query))))
          experience,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final swedish = AppStrings.of(context).isSwedish;
    final theme = Theme.of(context);
    final all = _all;
    if (_problem != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _problem == 'denied'
                ? (swedish
                      ? 'Erfarenheterna visas för lagets analytiker och '
                            'klubbens sportansvarig.'
                      : 'Experiences are shown to the team\'s analysts and '
                            'the club\'s head of football.')
                : (swedish
                      ? 'Kunde inte hämta erfarenheterna. Försök igen med nät.'
                      : 'Could not load the experiences. Try again online.'),
            key: const Key('experiences-problem'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (all == null) return const Center(child: CircularProgressIndicator());
    final shown = _shown(swedish);
    final keys = {for (final e in all) e.responseKey}.toList()..sort();
    final problems = _recurring(all);
    return ListView(
      key: const Key('experiences-list'),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          swedish ? 'Taktiska erfarenheter' : 'Tactical experiences',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          swedish
              ? 'Från fördjupade utvärderingar i liveanalysen.'
              : 'From deep evaluations in the live analysis.',
          style: theme.textTheme.bodySmall,
        ),
        if (all.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              swedish
                  ? 'Inga erfarenheter än. De kommer när en instruktion '
                        'utvärderas fördjupat under en match.'
                  : 'No experiences yet. They come when an instruction is '
                        'evaluated in depth during a match.',
              key: const Key('experiences-empty'),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          TextField(
            key: const Key('experiences-search'),
            controller: _query,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: swedish
                  ? 'Sök motståndare, lösning, kommentar'
                  : 'Search opponent, solution, comment',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<String?>(
                key: const Key('experiences-response'),
                value: _response,
                hint: Text(swedish ? 'Alla lösningar' : 'All solutions'),
                items: [
                  DropdownMenuItem<String?>(
                    child: Text(swedish ? 'Alla lösningar' : 'All solutions'),
                  ),
                  for (final key in keys)
                    DropdownMenuItem<String?>(
                      value: key,
                      child: Text(
                        _name(
                          all.firstWhere((e) => e.responseKey == key),
                          swedish,
                        ),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _response = value),
              ),
              for (final period in [1, 2])
                FilterChip(
                  key: Key('experiences-period-$period'),
                  label: Text(swedish ? '$period:a halvlek' : 'Half $period'),
                  selected: _period == period,
                  onSelected: (on) =>
                      setState(() => _period = on ? period : null),
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in classText.entries)
                ChoiceChip(
                  key: Key('experiences-class-${entry.key}'),
                  label: Text(entry.value.of(swedish: swedish)),
                  selected: _class == entry.key,
                  onSelected: (on) =>
                      setState(() => _class = on ? entry.key : null),
                ),
            ],
          ),
          if (problems.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              swedish
                  ? 'Återkommande genomförandeproblem'
                  : 'Recurring execution problems',
              style: theme.textTheme.titleSmall,
            ),
            for (final problem in problems)
              ListTile(
                key: Key('experiences-training-${problem.key}'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.fitness_center),
                title: Text(_name(problem.example, swedish)),
                subtitle: Text(
                  [
                    swedish
                        ? 'Brast ${problem.count} av ${problem.total} gånger'
                        : 'Fell short ${problem.count} of ${problem.total} times',
                    if (_needs(problem.key).isNotEmpty)
                      (swedish ? 'träna: ' : 'train: ') +
                          _needs(
                            problem.key,
                          ).map((id) => _trainingName(id, swedish)).join(', '),
                  ].join(' · '),
                ),
              ),
          ],
          const SizedBox(height: 16),
          for (final experience in shown) _tile(experience, swedish, theme),
          if (shown.isEmpty)
            Text(
              swedish ? 'Inget matchar filtret.' : 'Nothing matches.',
              key: const Key('experiences-none'),
            ),
        ],
      ],
    );
  }

  List<String> _needs(String key) =>
      _content?.response(key)?.trainingNeeds ?? const [];

  String _trainingName(String id, bool swedish) =>
      _trainingText[id]?.of(swedish: swedish) ?? id.replaceAll('_', ' ');

  Widget _tile(Experience experience, bool swedish, ThemeData theme) {
    final date = experience.date;
    return Card(
      key: Key('experience-${experience.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _name(experience, swedish),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  classText[experience.classification]?.of(swedish: swedish) ??
                      experience.classification,
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
            Text(
              [
                ?experience.opponent,
                if (date != null)
                  '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                      '${date.day.toString().padLeft(2, '0')}',
                if (experience.minute != null) "${experience.minute}'",
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            Text(
              [
                _resultText[experience.result]?.of(swedish: swedish) ??
                    experience.result,
                if (experience.execution != null)
                  _executionText[experience.execution]?.of(swedish: swedish) ??
                      '',
                if (experience.situations != null)
                  swedish
                      ? '${experience.situations} situationer'
                      : '${experience.situations} situations',
              ].join(' · '),
            ),
            if ((experience.comment ?? '').isNotEmpty)
              Text(
                experience.comment!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Recurring {
  const _Recurring(this.key, this.example, this.count, this.total);
  final String key;
  final Experience example;
  final int count, total;
}

/// Solutions carried out poorly or partly at least twice (§17, §25).
List<_Recurring> _recurring(List<Experience> all) {
  final byKey = <String, List<Experience>>{};
  for (final experience in all) {
    byKey.putIfAbsent(experience.responseKey, () => []).add(experience);
  }
  return [
    for (final entry in byKey.entries)
      if (entry.value.where((e) => e.executionProblem).length >= 2)
        _Recurring(
          entry.key,
          entry.value.first,
          entry.value.where((e) => e.executionProblem).length,
          entry.value.length,
        ),
  ]..sort((a, b) => b.count.compareTo(a.count));
}
