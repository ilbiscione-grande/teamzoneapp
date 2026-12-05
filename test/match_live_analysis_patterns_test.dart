import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_patterns.dart';

const _press = 'opp_press.man_oriented';
const _two = 'opp_press.first_line_two';

var _ids = 0;

AnalysisItem _seen(
  String key, {
  required int minute,
  int period = 1,
  Map<String, dynamic> detail = const {},
  String state = 'active',
}) => AnalysisItem(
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
  detail: detail,
  state: state,
);

MatchAnalysis _analysis(
  List<AnalysisItem> items, {
  Map<String, dynamic> profile = const {},
}) => MatchAnalysis(
  eventId: 'e',
  canEdit: true,
  items: {for (final item in items) item.id: item},
  profile: profile,
);

DetectedPattern _find(List<DetectedPattern> found, String key) =>
    found.singleWhere((pattern) => pattern.key == key);

void main() {
  test('one, two, three: single, possibly recurring, pattern to verify', () {
    final items = <AnalysisItem>[];
    final levels = <PatternLevel>[];
    for (final minute in [5, 12, 20]) {
      items.add(_seen(_press, minute: minute));
      levels.add(
        _find(detectPatterns(_analysis(items)), 'repeat:$_press').level,
      );
    }
    expect(levels, [
      PatternLevel.single,
      PatternLevel.possible,
      PatternLevel.pattern,
    ]);
    final pattern = _find(detectPatterns(_analysis(items)), 'repeat:$_press');
    expect(pattern.count, 3);
    expect(pattern.minutes, ["5'", "12'", "20'"]);
    expect(pattern.needsReview, isTrue);
    expect(pattern.label.sv, 'sv $_press');
  });

  test('undone observations do not count', () {
    final found = detectPatterns(
      _analysis([
        _seen(_press, minute: 5),
        _seen(_press, minute: 6, state: 'voided'),
        _seen(_press, minute: 7, state: 'voided'),
      ]),
    );
    expect(_find(found, 'repeat:$_press').count, 1);
  });

  test('the team sets its own thresholds', () {
    final found = detectPatterns(
      _analysis(
        [_seen(_press, minute: 5), _seen(_press, minute: 9)],
        profile: const {
          'pattern_thresholds': {'possible': 2, 'pattern': 2},
        },
      ),
    );
    expect(_find(found, 'repeat:$_press').level, PatternLevel.pattern);
  });

  test('a high-priority observation needs a look at once', () {
    final pattern = _find(
      detectPatterns(
        _analysis([
          _seen(_press, minute: 5, detail: const {'priority': 'high'}),
        ]),
      ),
      'repeat:$_press',
    );
    expect(pattern.level, PatternLevel.single);
    expect(pattern.needsReview, isTrue);
  });

  test('counts per period and in the recent window', () {
    final pattern = _find(
      detectPatterns(
        _analysis([
          _seen(_press, minute: 10),
          _seen(_press, minute: 50, period: 2),
          _seen(_press, minute: 60, period: 2),
        ]),
        nowSeconds: 62 * 60,
      ),
      'repeat:$_press',
    );
    expect(pattern.byPeriod, {1: 1, 2: 2});
    expect(pattern.recentCount, 2);
  });

  test('related observations together make a combination', () {
    final found = detectPatterns(
      _analysis([
        _seen(_two, minute: 3),
        _seen(_two, minute: 8),
        _seen(_press, minute: 9),
      ]),
    );
    final combination = _find(found, 'combo:press_two_man');
    expect(combination.combination, isTrue);
    expect(combination.count, 3);
    // As strong as its least seen part: man-oriented press once.
    expect(combination.level, PatternLevel.single);
    expect(
      detectPatterns(_analysis([_seen(_two, minute: 3)])).map((p) => p.key),
      isNot(contains('combo:press_two_man')),
    );
  });

  test('a dismissed pattern steps aside until it happens again', () {
    final items = [
      for (final minute in [5, 10, 15]) _seen(_press, minute: minute),
    ];
    final pattern = _find(detectPatterns(_analysis(items)), 'repeat:$_press');
    final review = patternReviewItem(
      id: 'r1',
      pattern: pattern,
      verdict: PatternVerdict.dismissed,
      time: const AnalysisTime(
        period: 1,
        elapsedSeconds: 900,
        displayMinute: '16',
        clockSource: AnalysisClockSource.matchClock,
      ),
      now: DateTime.utc(2026, 12, 5, 18, 16),
    );
    expect(review.kind, AnalysisKind.patternReview);
    expect(review.definitionKey, 'repeat:$_press');
    expect(review.status, 'dismissed');
    expect(review.detail, {'count': 3});
    expect(review.relatedIds, pattern.observationIds);

    final dismissed = _find(
      detectPatterns(_analysis([...items, review])),
      'repeat:$_press',
    );
    expect(dismissed.open, isFalse);
    expect(dismissed.needsReview, isFalse);

    final again = _find(
      detectPatterns(_analysis([...items, review, _seen(_press, minute: 30)])),
      'repeat:$_press',
    );
    expect(again.newSinceVerdict, 1);
    expect(again.open, isTrue);
    expect(again.needsReview, isTrue);
  });

  test('a confirmed pattern stays; undoing the verdict reopens it', () {
    final items = [
      for (final minute in [5, 10, 15]) _seen(_press, minute: minute),
    ];
    final pattern = _find(detectPatterns(_analysis(items)), 'repeat:$_press');
    final review = patternReviewItem(
      id: 'r1',
      pattern: pattern,
      verdict: PatternVerdict.confirmed,
      time: const AnalysisTime(
        period: 1,
        elapsedSeconds: 900,
        displayMinute: '16',
        clockSource: AnalysisClockSource.matchClock,
      ),
      now: DateTime.utc(2026, 12, 5, 18, 16),
    );
    final confirmed = _find(
      detectPatterns(_analysis([...items, review])),
      'repeat:$_press',
    );
    expect(confirmed.verdict, PatternVerdict.confirmed);
    expect(confirmed.open, isTrue);
    expect(confirmed.needsReview, isFalse);
    final undone = _find(
      detectPatterns(
        _analysis([
          ...items,
          AnalysisItem.fromJson(review.toJson()..['state'] = 'voided'),
        ]),
      ),
      'repeat:$_press',
    );
    expect(undone.verdict, isNull);
    expect(undone.needsReview, isTrue);
  });

  test('what needs a look comes first', () {
    final found = detectPatterns(
      _analysis([
        _seen(_two, minute: 1),
        _seen(_two, minute: 2),
        for (final minute in [3, 4, 5]) _seen(_press, minute: minute),
      ]),
    );
    expect(found.first.key, 'repeat:$_press');
  });
}
