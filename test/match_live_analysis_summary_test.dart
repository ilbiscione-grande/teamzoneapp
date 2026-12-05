import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_response_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_summary.dart';

const _man = 'opp_press.man_oriented';
const _long = 'opp_attack.long_build_up';
const _striker = 'opp_attack.seeks_striker';
var _ids = 0;

AnalysisItem _seen(String key, {required int minute, int period = 1}) =>
    AnalysisItem(
      id: 'o${++_ids}',
      kind: AnalysisKind.observation,
      phase: key.split('.').first,
      definitionKey: key,
      definitionSnapshot: {'sv': 'sv $key', 'en': 'en $key'},
      period: period,
      elapsedSeconds: (minute - 1) * 60,
      displayMinute: '$minute',
      clockSource: AnalysisClockSource.matchClock,
      recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute)),
    );

AnalysisTime _at(int minute, {int period = 1}) => AnalysisTime(
  period: period,
  elapsedSeconds: (minute - 1) * 60,
  displayMinute: '$minute',
  clockSource: AnalysisClockSource.matchClock,
);

DateTime _now(int minute) =>
    DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute, seconds: 30));

MatchAnalysis _analysis(List<AnalysisItem> items) => MatchAnalysis(
  eventId: 'e',
  canEdit: true,
  canDecide: true,
  items: {for (final item in items) item.id: item},
);

MatchDigest _digest(List<AnalysisItem> items, SummaryScope scope) =>
    buildDigest(_analysis(items), generalResponses, scope);

void main() {
  test('the half-time picture uses the first half only', () {
    final items = [
      for (final minute in [5, 12, 20]) _seen(_man, minute: minute),
      for (final minute in [50, 55]) _seen(_long, minute: minute, period: 2),
      _seen(_striker, minute: 58, period: 2),
    ];
    final first = _digest(items, const SummaryScope.period(1));
    expect(first.observationCount, 3);
    expect(first.behaviours.map((p) => p.key), ['repeat:$_man']);
    expect(first.opportunities.map((s) => s.response.key), ['resp.press_man']);
    expect(first.threats, isEmpty);

    final second = _digest(items, const SummaryScope.period(2));
    expect(second.observationCount, 3);
    expect(second.behaviours.map((p) => p.key), contains('repeat:$_long'));
    expect(
      second.behaviours.map((p) => p.key),
      isNot(contains('repeat:$_man')),
    );
    expect(second.threats.map((s) => s.response.key), ['resp.long_to_striker']);

    final all = _digest(items, const SummaryScope.soFar());
    expect(all.observationCount, 6);
  });

  test('structures and adjustments of the period; instructions in force', () {
    final structure = AnalysisItem(
      id: 's1',
      kind: AnalysisKind.structure,
      phase: 'opp_build_up',
      definitionKey: 'structure.opp_build_up',
      definitionSnapshot: const {'sv': 'Struktur', 'en': 'Structure'},
      period: 1,
      elapsedSeconds: 60,
      displayMinute: '2',
      clockSource: AnalysisClockSource.matchClock,
      recordedAt: _now(2),
      detail: const {'formation': '4-4-2'},
      status: 'current',
    );
    final given = adjustmentItem(
      id: 'a1',
      instruction: 'Sex låg',
      origin: AdjustmentOrigin.manual,
      time: _at(20),
      now: _now(20),
      status: AdjustmentStatus.communicated,
    );
    final later = adjustmentItem(
      id: 'a2',
      instruction: 'Bakom',
      origin: AdjustmentOrigin.manual,
      time: _at(50, period: 2),
      now: _now(50),
      status: AdjustmentStatus.active,
    );
    final digest = _digest([
      structure,
      given,
      later,
    ], const SummaryScope.period(1));
    expect(
      digest.structures['opp_build_up']!.single.detail['formation'],
      '4-4-2',
    );
    expect(digest.adjustments.map((v) => v.item.id), ['a1']);
    expect(digest.activeInstructions.map((v) => v.item.id), ['a1', 'a2']);
  });

  test('the messages are suggested from evaluations and responses', () {
    final working = adjustmentItem(
      id: 'a1',
      instruction: 'Sex låg',
      origin: AdjustmentOrigin.manual,
      time: _at(10),
      now: _now(10),
      status: AdjustmentStatus.active,
    );
    final failing = adjustmentItem(
      id: 'a2',
      instruction: 'Press högt',
      origin: AdjustmentOrigin.manual,
      time: _at(15),
      now: _now(15),
      status: AdjustmentStatus.active,
    );
    final items = [
      working,
      failing,
      evaluationItem(
        id: 'e1',
        adjustment: working,
        result: EvaluationResult.working,
        time: _at(25),
        now: _now(25),
      ),
      evaluationItem(
        id: 'e2',
        adjustment: failing,
        result: EvaluationResult.notWorking,
        time: _at(26),
        now: _now(26),
      ),
      for (final minute in [5, 12]) _seen(_man, minute: minute),
      _seen(_long, minute: 20),
      _seen(_striker, minute: 21),
    ];
    final messages = suggestMessages(
      _digest(items, const SummaryScope.period(1)),
      swedish: true,
    );
    expect(messages[SummaryMessage.keep], ['Sex låg']);
    expect(messages[SummaryMessage.fix]!.first, 'Press högt');
    expect(
      messages[SummaryMessage.fix],
      contains('Organisera för första- och andraboll.'),
    );
    expect(
      messages[SummaryMessage.exploit]!.single,
      startsWith('Använd rotationer'),
    );
  });

  test('set aside by a leader, it stays out of the picture', () {
    final items = [
      for (final minute in [5, 9, 12]) _seen(_man, minute: minute),
    ];
    final pattern = detectPatterns(_analysis(items)).first;
    final dismissed = patternReviewItem(
      id: 'r1',
      pattern: pattern,
      verdict: PatternVerdict.dismissed,
      time: _at(13),
      now: _now(13),
    );
    final digest = _digest([...items, dismissed], const SummaryScope.period(1));
    expect(digest.behaviours, isEmpty);
    expect(digest.opportunities, isEmpty);
  });

  test('a summary is saved per period, with its messages', () {
    const scope = SummaryScope.period(1);
    final item = summaryItem(
      id: 'm1',
      scope: scope,
      messages: {
        SummaryMessage.keep: '  Sex låg ',
        SummaryMessage.fix: '',
        SummaryMessage.exploit: 'x' * 400,
      },
      time: _at(31),
      now: _now(31),
      title: const AnalysisLabel('Halvtid', 'Half-time'),
      observationCount: 7,
    );
    expect(item.kind, AnalysisKind.summary);
    expect(item.definitionKey, 'summary:period_1');
    expect(item.detail['keep'], 'Sex låg');
    expect(item.detail.containsKey('fix'), isFalse);
    expect((item.detail['exploit'] as String).length, 300);
    expect(item.detail['period'], 1);
    expect(item.detail['observations'], 7);
    final analysis = _analysis([item]);
    expect(savedSummary(analysis, scope)?.id, 'm1');
    expect(savedSummary(analysis, const SummaryScope.period(2)), isNull);
    expect(const SummaryScope.soFar().key, 'summary:so_far');
    expect(RegExp(r'^[a-z0-9_.:-]{1,80}$').hasMatch(scope.key), isTrue);
  });
}
