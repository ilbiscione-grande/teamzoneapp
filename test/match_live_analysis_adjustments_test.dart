import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_response_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';

const _man = 'opp_press.man_oriented';
var _ids = 0;

AnalysisItem _seen(String key, {required int minute}) => AnalysisItem(
  id: 'o${++_ids}',
  kind: AnalysisKind.observation,
  phase: key.split('.').first,
  definitionKey: key,
  definitionSnapshot: {'sv': key, 'en': key},
  period: 1,
  elapsedSeconds: (minute - 1) * 60,
  displayMinute: '$minute',
  clockSource: AnalysisClockSource.matchClock,
  recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute)),
);

AnalysisTime _at(int minute) => AnalysisTime(
  period: 1,
  elapsedSeconds: (minute - 1) * 60,
  displayMinute: '$minute',
  clockSource: AnalysisClockSource.matchClock,
);

DateTime _now(int minute) =>
    DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: minute, seconds: 30));

MatchAnalysis _analysis(List<AnalysisItem> items) => MatchAnalysis(
  eventId: 'e',
  canEdit: true,
  items: {for (final item in items) item.id: item},
);

AnalysisItem _with(AnalysisItem item, Map<String, dynamic> changes) =>
    AnalysisItem.fromJson({...item.toJson(), ...changes});

void main() {
  test('an adjustment keeps its instruction, basis and status', () {
    final proposed = adjustmentItem(
      id: 'a1',
      instruction: '  Sex låg  ',
      origin: AdjustmentOrigin.manual,
      time: _at(20),
      now: _now(20),
      relatedIds: const ['o1', 'o2'],
      responsible: 'Anna',
      positions: ' ',
      highPriority: true,
    );
    expect(proposed.kind, AnalysisKind.adjustment);
    expect(proposed.status, AdjustmentStatus.proposed);
    expect(proposed.detail, {
      'instruction': 'Sex låg',
      'responsible': 'Anna',
      'priority': 'high',
    });
    expect(proposed.definitionSnapshot['sv'], 'Sex låg');
    expect(proposed.relatedIds, ['o1', 'o2']);

    final given = adjustmentItem(
      id: 'a2',
      instruction: 'Sex hög',
      origin: AdjustmentOrigin.manual,
      time: _at(30),
      now: _now(30),
      status: AdjustmentStatus.communicated,
    );
    expect(given.detail['started_seconds'], 29 * 60);
    expect(given.detail['started_minute'], '30');
  });

  test('it starts applying when communicated, once', () {
    final proposed = adjustmentItem(
      id: 'a1',
      instruction: 'Sex låg',
      origin: AdjustmentOrigin.manual,
      time: _at(20),
      now: _now(20),
    );
    final change = statusChange(
      proposed,
      AdjustmentStatus.communicated,
      _at(25),
    );
    expect(change['status'], AdjustmentStatus.communicated);
    expect((change['detail'] as Map)['started_minute'], '25');
    expect(statusChange(proposed, AdjustmentStatus.decided, _at(25)), {
      'status': AdjustmentStatus.decided,
    });
    final started = _with(proposed, {'detail': change['detail']});
    expect(
      statusChange(
        started,
        AdjustmentStatus.active,
        _at(40),
      ).containsKey('detail'),
      isFalse,
    );
  });

  test('evaluations belong to their adjustment; undone ones do not', () {
    final adjustment = adjustmentItem(
      id: 'a1',
      instruction: 'Sex låg',
      origin: AdjustmentOrigin.manual,
      time: _at(20),
      now: _now(20),
      status: AdjustmentStatus.active,
    );
    final first = evaluationItem(
      id: 'e1',
      adjustment: adjustment,
      result: EvaluationResult.tooEarly,
      time: _at(24),
      now: _now(24),
    );
    final second = evaluationItem(
      id: 'e2',
      adjustment: adjustment,
      result: EvaluationResult.partly,
      time: _at(35),
      now: _now(35),
      note: ' Bättre ',
      decision: EvaluationDecision.keep,
      unwanted: true,
    );
    expect(second.relatedIds, ['a1']);
    expect(second.status, 'partly');
    expect(second.detail, {
      'note': 'Bättre',
      'decision': 'keep',
      'unwanted': true,
    });
    final undone = _with(
      evaluationItem(
        id: 'e3',
        adjustment: adjustment,
        result: EvaluationResult.notWorking,
        time: _at(40),
        now: _now(40),
      ),
      {'state': 'voided'},
    );
    final views = adjustmentsOf(_analysis([adjustment, first, second, undone]));
    expect(views.single.evaluations.map((e) => e.id), ['e1', 'e2']);
    expect(views.single.latest?.status, EvaluationResult.partly);
    expect(views.single.instruction, 'Sex låg');
  });

  test('before and after count registrations, with the periods', () {
    final items = [
      for (final minute in [12, 18, 22, 28]) _seen(_man, minute: minute),
      _seen(_man, minute: 33),
    ];
    final adjustment = adjustmentItem(
      id: 'a1',
      instruction: 'Rotera',
      origin: AdjustmentOrigin.observation,
      time: _at(30),
      now: _now(30),
      relatedIds: [items.first.id],
      status: AdjustmentStatus.communicated,
    );
    final analysis = _analysis([...items, adjustment]);
    final compare = compareAround(
      analysis,
      adjustmentsOf(analysis).single,
      nowSeconds: 36 * 60,
    )!;
    expect(compare.keys, [_man]);
    // The 15 minutes before minute 30: 18', 22' and 28', not 12'.
    expect(compare.before, 3);
    expect(compare.after, 1);
    expect(compare.beforeMinutes, 15);
    expect(compare.afterMinutes, 7);
    expect(compare.uncertain, isTrue);
    // Not yet applying: nothing to compare.
    final proposed = _with(adjustment, {'status': 'proposed', 'detail': {}});
    final early = _analysis([...items, proposed]);
    expect(
      compareAround(early, adjustmentsOf(early).single, nowSeconds: 29 * 60),
      isNull,
    );
  });

  test('a suggestion made an adjustment leaves the suggestions', () {
    final items = [_seen(_man, minute: 4), _seen(_man, minute: 11)];
    final response = generalResponses.firstWhere(
      (r) => r.key == 'resp.press_man',
    );
    final adjustment = adjustmentItem(
      id: 'a1',
      instruction: response.action.sv,
      origin: AdjustmentOrigin.suggestion,
      time: _at(12),
      now: _now(12),
      definitionKey: response.key,
      response: response,
      relatedIds: [for (final item in items) item.id],
      status: AdjustmentStatus.communicated,
    );
    expect(adjustment.definitionSnapshot['response'], response.name.sv);
    List<ResponseSuggestion> run(List<AnalysisItem> list) =>
        suggestResponses(_analysis(list), generalResponses);
    final adopted = run([...items, adjustment]).single;
    expect(adopted.open, isFalse);
    expect(adopted.adjustment?.id, 'a1');
    // Still applying: more of the same does not bring it back.
    expect(
      run([...items, adjustment, _seen(_man, minute: 20)]).single.open,
      isFalse,
    );
    // Closed, and it keeps happening: suggested again.
    final closed = _with(adjustment, {'status': 'closed'});
    expect(run([...items, closed]).single.open, isFalse);
    final again = run([...items, closed, _seen(_man, minute: 20)]).single;
    expect(again.open, isTrue);
    expect(again.newSinceAdjustment, 1);
  });
}
