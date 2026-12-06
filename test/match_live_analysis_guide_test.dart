import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_guide.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';

var _ids = 0;

AnalysisItem _item(
  String kind,
  String phase, {
  String? key,
  Map<String, dynamic> detail = const {},
  String? status,
  String state = 'active',
}) => AnalysisItem(
  id: 'i${++_ids}',
  kind: kind,
  phase: phase,
  definitionKey: key,
  definitionSnapshot: const {'sv': 'x', 'en': 'x'},
  detail: detail,
  status: status,
  state: state,
  period: 1,
  elapsedSeconds: 60 * ++_ids,
  displayMinute: '$_ids',
  clockSource: AnalysisClockSource.matchClock,
  recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(minutes: _ids)),
);

AnalysisItem _seen(String key, {String state = 'active', bool guide = false}) =>
    _item(
      AnalysisKind.observation,
      key.split('.').first,
      key: key,
      state: state,
      detail: guide ? guideDetail : const {},
    );

MatchAnalysis _analysis(List<AnalysisItem> items) => MatchAnalysis(
  eventId: 'e1',
  canEdit: true,
  items: {for (final item in items) item.id: item},
);

void main() {
  test('every answer is an observation in the bank, and short', () {
    for (final question in guideQuestions) {
      expect(question.title.sv.split(' ').length, lessThanOrEqualTo(3));
      if (question.isFormation) {
        expect(
          analysisStructurePhases.map((p) => p.key),
          contains(question.formationPhase),
        );
        continue;
      }
      expect(question.answers.length, inInclusiveRange(2, 4));
      for (final answer in question.answers) {
        expect(guideObservation(answer), isNotNull, reason: answer.key);
        expect(answer.label.sv.length, lessThanOrEqualTo(16));
      }
    }
    expect(guideQuestions.map((q) => q.id).toSet(), hasLength(11));
  });

  test('the guide goes in order; answers on any device count', () {
    var progress = guideProgress(_analysis(const []));
    expect(progress.current!.id, 'formation');
    expect((progress.done, progress.total), (0, 11));

    final formation = _item(
      AnalysisKind.structure,
      'opp_build_up',
      key: 'formation:4-3-3',
      detail: const {'formation': '4-3-3'},
      status: 'current',
    );
    progress = guideProgress(
      _analysis([
        formation,
        _seen('opp_attack.long_build_up'),
        // A voided answer is no answer.
        _seen('opp_attack.seeks_striker', state: 'voided'),
      ]),
    );
    expect(progress.current!.id, 'build_up_target');
    expect(progress.done, 2);
  });

  test('Vet inte än asks again after the others; Hoppa över leaves it', () {
    final empty = _analysis(const []);
    final order = guideDefer(null, 'formation');
    expect(order.last, 'formation');
    expect(guideProgress(empty, order: order).current!.id, 'build_up');

    final skipped = {for (final q in guideQuestions) q.id}
      ..remove('press_type');
    final progress = guideProgress(empty, skipped: skipped);
    expect(progress.current!.id, 'press_type');
    expect(
      guideProgress(empty, skipped: {...skipped, 'press_type'}).finished,
      isTrue,
    );
  });

  test('the opponent picture lists answers with repeats', () {
    final picture = guidePicture(
      _analysis([
        _seen('opp_press.zonal'),
        _seen('opp_press.zonal'),
        _seen('opp_press.forces_wide'),
      ]),
    );
    expect(picture.map((a) => a.question.id), [
      'press_type',
      'press_direction',
    ]);
    final zonal = picture.first.labels.single;
    expect(
      (zonal.key, zonal.label.sv, zonal.count),
      ('opp_press.zonal', 'Zon', 2),
    );
  });

  test('a changed answer takes back only what the guide registered', () {
    final question = guideQuestions.firstWhere((q) => q.id == 'press_type');
    final guided = _seen('opp_press.man_oriented', guide: true);
    final observed = _seen('opp_press.man_oriented');
    final analysis = _analysis([guided, observed]);
    expect(guideSelected(question, analysis), {'opp_press.man_oriented'});

    var change = guideChoose(question, analysis, 'opp_press.zonal');
    expect(change.voided, [guided]);
    expect(change.add, isTrue);

    // The answer already given: nothing more.
    change = guideChoose(question, analysis, 'opp_press.man_oriented');
    expect(change.voided, isEmpty);
    expect(change.add, isFalse);

    change = guideChoose(
      question,
      analysis,
      'opp_press.man_oriented',
      remove: true,
    );
    expect(change.voided, [guided]);
    expect(change.add, isFalse);
  });
}
