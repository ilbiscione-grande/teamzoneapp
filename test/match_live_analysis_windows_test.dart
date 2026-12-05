import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_adjustments.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_review.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_windows.dart';

const _man = 'opp_press.man_oriented';
const _zonal = 'opp_press.zonal';
const _passive = 'opp_press.passive';
var _ids = 0;

AnalysisItem _seen(String key, int seconds, {int period = 1}) => AnalysisItem(
  id: 'o${++_ids}',
  kind: AnalysisKind.observation,
  phase: key.split('.').first,
  definitionKey: key,
  definitionSnapshot: {'sv': 'sv $key', 'en': 'en $key'},
  period: period,
  elapsedSeconds: seconds,
  displayMinute: '${seconds ~/ 60 + 1}',
  clockSource: AnalysisClockSource.matchClock,
  recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(seconds: seconds)),
);

AnalysisTime _at(int seconds) => AnalysisTime(
  period: 1,
  elapsedSeconds: seconds,
  displayMinute: '${seconds ~/ 60 + 1}',
  clockSource: AnalysisClockSource.matchClock,
);

AnalysisItem _window(
  String id,
  int startSeconds, {
  int minutes = 10,
  List<String> keys = const [_man, _zonal],
  String? adjustmentId,
}) {
  final item = windowItem(
    id: id,
    phase: 'opp_press',
    phaseLabel: const AnalysisLabel('Deras press', 'Their press'),
    alternatives: {
      for (final key in keys) key: AnalysisLabel('sv $key', 'en $key'),
    },
    minutes: minutes,
    time: _at(startSeconds),
    now: DateTime.utc(2026, 12, 5, 18).add(Duration(seconds: startSeconds)),
    adjustmentId: adjustmentId,
  );
  return AnalysisItem.fromJson(item.toJson()..remove('pending'));
}

AnalysisItem _adjustment(String id, int seconds) => AnalysisItem(
  id: id,
  kind: AnalysisKind.adjustment,
  definitionKey: 'manual',
  definitionSnapshot: const {'sv': 'Spela över', 'en': 'Play over'},
  period: 1,
  elapsedSeconds: seconds,
  displayMinute: '${seconds ~/ 60 + 1}',
  recordedAt: DateTime.utc(2026, 12, 5, 18).add(Duration(seconds: seconds)),
  detail: const {'instruction': 'Spela över pressen'},
  status: AdjustmentStatus.active,
);

MatchAnalysis _analysis(List<AnalysisItem> items) => MatchAnalysis(
  eventId: 'e',
  canEdit: true,
  items: {for (final item in items) item.id: item},
);

void main() {
  test('a window is a window registration with its alternatives', () {
    final item = _window('w', 600, adjustmentId: 'a1');
    expect(item.kind, AnalysisKind.window);
    expect(item.status, WindowStatus.open);
    expect(item.definitionKey, 'window:opp_press');
    expect(item.relatedIds, ['a1']);
    final window = ObservationWindow(item);
    expect(window.keys, [_man, _zonal]);
    expect(window.label(_zonal, swedish: false), 'en $_zonal');
    expect(window.endSeconds, 1200);
    expect(windowSpan(window, swedish: true), "11'–20'");
  });

  test('counts only its alternatives in its phase and time; no share while '
      'it runs', () {
    final analysis = _analysis([
      _window('w', 600),
      _seen(_man, 590), // before
      _seen(_man, 600),
      _seen(_man, 700),
      _seen(_zonal, 800),
      _seen(_passive, 810), // not an alternative
      _seen(_man, 1200), // after its end
      _seen(_zonal, 900).voided(),
    ]);
    final window = windowsOf(analysis).single;
    final running = windowResult(analysis, window, nowSeconds: 900);
    expect(running.closed, isFalse);
    expect(running.counts, {_man: 2, _zonal: 1});
    expect(running.total, 3);
    expect(running.percent(_man), isNull);
    expect(openWindows(analysis, 900).single.id, 'w');
    expect(window.secondsLeft(900), 300);

    final ended = windowResult(analysis, window, nowSeconds: 1300);
    expect(ended.closed, isTrue);
    expect(ended.percent(_man), 67);
    expect(ended.percent(_zonal), 33);
    expect(ended.uncertain, isTrue);
    expect(
      windowResultLine(ended, swedish: true),
      'sv $_man 2 (67 %) · sv $_zonal 1 (33 %) · 3 situationer · '
      'få situationer, osäkert',
    );
    expect(openWindows(analysis, 1300), isEmpty);
  });

  test('closed by hand: ended there, the last second counted', () {
    final open = _window('w', 600);
    final changes = closeWindowChanges(ObservationWindow(open), _at(720));
    expect(changes['status'], WindowStatus.closed);
    final closed = AnalysisItem.fromJson(open.toJson()..addAll(changes));
    final analysis = _analysis([
      closed,
      _seen(_man, 650),
      _seen(_zonal, 720),
      _seen(_zonal, 721),
    ]);
    final window = windowsOf(analysis).single;
    expect(window.endSeconds, 720);
    expect(window.closedAt(null), isTrue);
    final result = windowResult(analysis, window);
    expect(result.counts, {_man: 1, _zonal: 1});
    expect(result.percent(_zonal), 50);
    // Never past its planned end.
    final late = closeWindowChanges(ObservationWindow(open), _at(5000));
    expect((late['detail'] as Map)['ended_seconds'], 1200);
  });

  test('before and after an adjustment: shares, a correlation', () {
    final analysis = _analysis([
      _window('before', 0, minutes: 5),
      for (final s in [10, 40, 70, 100, 130]) _seen(_man, s),
      _seen(_zonal, 160),
      _adjustment('a1', 400),
      _window('after', 600, minutes: 5, adjustmentId: 'a1'),
      for (final s in [610, 640]) _seen(_man, s),
      for (final s in [670, 700, 730, 760]) _seen(_zonal, s),
    ]);
    final view = adjustmentsOf(analysis).single;
    // The later window still runs: nothing to compare yet.
    expect(compareWindows(analysis, view, nowSeconds: 800), isNull);
    final comparison = compareWindows(analysis, view, nowSeconds: 1000)!;
    expect(comparison.before.window.id, 'before');
    expect(comparison.after.window.id, 'after');
    expect(comparison.before.percent(_man), 83);
    expect(comparison.after.percent(_man), 33);
    expect(comparison.change(_man), -50);
    expect(comparison.uncertain, isFalse);
    expect(
      windowComparisonLine(comparison, swedish: true),
      'sv $_man: 83 % → 33 % · sv $_zonal: 17 % → 67 % · '
      '6 mot 6 situationer · samband, inte bevisad orsak',
    );
  });

  test('windows that count different things are not compared', () {
    final analysis = _analysis([
      _window(
        'before',
        0,
        minutes: 5,
        keys: const [_passive, 'opp_press.aggressive'],
      ),
      _adjustment('a1', 400),
      _window('after', 600, minutes: 5),
    ]);
    expect(
      compareWindows(
        analysis,
        adjustmentsOf(analysis).single,
        nowSeconds: 2000,
      ),
      isNull,
    );
  });

  test('the review lists the windows and the comparison', () {
    final analysis = _analysis([
      _window('before', 0, minutes: 5),
      _seen(_man, 10),
      _adjustment('a1', 400),
      _window('after', 600, minutes: 5),
      _seen(_zonal, 610),
    ]);
    final section = reviewSections(
      analysis,
      periods: 2,
      swedish: true,
      nowSeconds: 2000,
    ).firstWhere((s) => s.title == 'Systematiska fönster');
    expect(section.lines, hasLength(3));
    expect(
      section.lines.first,
      startsWith("Deras press 1'–5': sv $_man 1 (100 %)"),
    );
    expect(section.lines.last, startsWith('Spela över pressen – '));
    expect(section.lines.last, endsWith('samband, inte bevisad orsak'));
  });
}
