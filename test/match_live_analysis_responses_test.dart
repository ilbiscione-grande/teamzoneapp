import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_profile.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_response_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_responses.dart';

const _man = 'opp_press.man_oriented';
const _two = 'opp_press.first_line_two';
const _high = 'opp_defence.high_line';

var _ids = 0;

AnalysisItem _seen(
  String key, {
  required int minute,
  Map<String, dynamic> detail = const {},
}) => AnalysisItem(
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
  detail: detail,
);

MatchAnalysis _analysis(
  List<AnalysisItem> items, {
  Map<String, dynamic> profile = const {},
  List<Map<String, dynamic>> club = const [],
}) => MatchAnalysis(
  eventId: 'e',
  canEdit: true,
  items: {for (final item in items) item.id: item},
  profile: profile,
  clubResponses: club,
);

List<String> _keys(MatchAnalysis analysis, {int? now}) => [
  for (final s in suggestResponses(
    analysis,
    responsesFor(analysis),
    nowSeconds: now,
  ))
    if (s.open) s.response.key,
];

const _time = AnalysisTime(
  period: 1,
  elapsedSeconds: 1200,
  displayMinute: '21',
  clockSource: AnalysisClockSource.matchClock,
);

void main() {
  test('the general bank uses real observations and stable keys', () {
    final keys = <String>{};
    for (final response in generalResponses) {
      expect(keys.add(response.key), isTrue, reason: response.key);
      expect(
        RegExp(r'^[a-z0-9_.:-]{1,80}$').hasMatch(response.verdictKey),
        isTrue,
      );
      expect(response.name.sv, isNotEmpty);
      expect(response.action.en, isNotEmpty);
      for (final trigger in response.triggers) {
        expect(observationByKey(trigger), isNotNull, reason: trigger);
      }
    }
    expect(generalResponses.length, greaterThanOrEqualTo(13));
  });

  test('one observation suggests nothing; a repeat does, with its basis', () {
    expect(_keys(_analysis([_seen(_man, minute: 4)])), isEmpty);
    final s = suggestResponses(
      _analysis([_seen(_man, minute: 4), _seen(_man, minute: 11)]),
      generalResponses,
    ).single;
    expect(s.response.key, 'resp.press_man');
    expect(s.counts, {_man: 2});
    expect(s.minutes, ["4'", "11'"]);
    expect(s.response.insight, ResponseInsight.opportunity);
  });

  test('a combination needs all its observations', () {
    expect(
      _keys(_analysis([_seen(_two, minute: 3)])),
      isNot(contains('resp.press_two_man_six')),
    );
    expect(
      _keys(_analysis([_seen(_two, minute: 3), _seen(_man, minute: 5)])),
      contains('resp.press_two_man_six'),
    );
  });

  test('a high-priority observation is enough at once', () {
    expect(
      _keys(
        _analysis([
          _seen(_high, minute: 3, detail: const {'priority': 'high'}),
        ]),
      ),
      ['resp.high_line'],
    );
  });

  test('a window counts only the last minutes', () {
    const windowed = TacticalResponse(
      key: 'team:w',
      source: ResponseSource.team,
      triggers: [_man],
      name: AnalysisLabel('W', 'W'),
      action: AnalysisLabel('A', 'A'),
      windowMinutes: 10,
    );
    final items = [_seen(_man, minute: 5), _seen(_man, minute: 30)];
    expect(
      suggestResponses(_analysis(items), [windowed], nowSeconds: 31 * 60),
      isEmpty,
    );
    expect(
      suggestResponses(_analysis([...items, _seen(_man, minute: 33)]), [
        windowed,
      ], nowSeconds: 34 * 60).single.count,
      2,
    );
  });

  test('any: together at least the count', () {
    const any = TacticalResponse(
      key: 'team:any',
      source: ResponseSource.team,
      triggers: [_man, _two],
      combination: ResponseCombination.any,
      minCount: 2,
      name: AnalysisLabel('Any', 'Any'),
      action: AnalysisLabel('A', 'A'),
    );
    expect(
      suggestResponses(_analysis([_seen(_man, minute: 1)]), [any]),
      isEmpty,
    );
    expect(
      suggestResponses(
        _analysis([_seen(_man, minute: 1), _seen(_two, minute: 2)]),
        [any],
      ).single.counts,
      {_man: 1, _two: 1},
    );
  });

  test('"Inte nu" silences a suggestion until it happens again', () {
    final items = [_seen(_man, minute: 4), _seen(_man, minute: 11)];
    final s = suggestResponses(_analysis(items), generalResponses).single;
    final verdict = responseVerdictItem(
      id: 'v1',
      suggestion: s,
      status: 'dismissed',
      time: _time,
      now: DateTime.utc(2026, 12, 5, 18, 21),
      swedish: true,
    );
    expect(verdict.kind, AnalysisKind.insight);
    expect(verdict.definitionKey, 'response:resp.press_man');
    expect(verdict.detail, {'count': 2});
    expect(verdict.relatedIds, s.observationIds);
    expect(_keys(_analysis([...items, verdict])), isEmpty);
    final again = suggestResponses(
      _analysis([...items, verdict, _seen(_man, minute: 25)]),
      generalResponses,
    ).single;
    expect(again.open, isTrue);
    expect(again.newSinceVerdict, 1);
  });

  test('a pattern a leader dismissed leaves its responses out', () {
    final items = [
      for (final minute in [3, 6, 9]) _seen(_man, minute: minute),
    ];
    final pattern = detectPatterns(_analysis(items)).first;
    AnalysisItem review(String verdict) => patternReviewItem(
      id: 'p-$verdict',
      pattern: pattern,
      verdict: verdict,
      time: _time,
      now: DateTime.utc(2026, 12, 5, 18, 21),
    );
    expect(
      _keys(_analysis([...items, review(PatternVerdict.dismissed)])),
      isEmpty,
    );
    final confirmed = suggestResponses(
      _analysis([...items, review(PatternVerdict.confirmed)]),
      generalResponses,
    ).single;
    expect(confirmed.confirmedPatterns, [_man]);
  });

  test('a copy replaces its original; the team over the club', () {
    final club = {
      'id': 'c1',
      'revision': 1,
      'name': 'Klubbens rotation',
      'action': 'Rotera',
      'triggers': [_man],
      'source_key': 'resp.press_man',
    };
    final withClub = _analysis(
      [_seen(_man, minute: 1), _seen(_man, minute: 2)],
      club: [club],
    );
    expect(_keys(withClub), ['club:c1']);
    final profile = AnalysisProfile(const {}).withResponse({
      'key': 'team:t1',
      'name': 'Vår rotation',
      'action': 'Rotera',
      'triggers': [_man],
      'source_key': 'club:c1',
    });
    final withTeam = _analysis(
      withClub.items.values.toList(),
      club: [club],
      profile: profile,
    );
    final only = suggestResponses(withTeam, responsesFor(withTeam)).single;
    expect(only.response.key, 'team:t1');
    expect(only.response.name.sv, 'Vår rotation');
    // The team's own ranks above a general one seen as often.
    expect(only.response.source, ResponseSource.team);
    expect(
      AnalysisProfile(profile).withoutResponse('team:t1')['responses'],
      isEmpty,
    );
  });

  test('a response saved by a team reads back the same', () {
    final general = generalResponses.first;
    final json = general.toJson(swedish: true)..['key'] = 'team:x';
    final back = TacticalResponse.fromJson(json, source: ResponseSource.team);
    expect(back.key, 'team:x');
    expect(back.name.sv, general.name.sv);
    expect(back.triggers, general.triggers);
    expect(back.minCount, general.minCount);
    expect(back.insight, general.insight);
  });
}
