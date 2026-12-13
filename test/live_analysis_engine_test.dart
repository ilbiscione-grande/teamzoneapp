import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';

/// A match being analysed: answers in the order given, as the workspace
/// will register them.
class _Match {
  _Match(this.content);
  final AnalysisContent content;
  final answers = <String, EngineAnswer>{};
  final skipped = <String>{};
  final flags = <EngineFlag>[];
  final setPieces = <EngineSetPiece>[];
  String block = 'b1';
  var _order = 0;

  _Match answer(String question, List<String> values) {
    final before = answers[question];
    answers[question] = EngineAnswer(
      question,
      values.toSet(),
      order: ++_order,
      firstOrder: before?.firstOrder,
    );
    return this;
  }

  EngineResult get result => evaluateEngine(
    content,
    EngineState(
      answers: answers,
      skipped: skipped,
      flags: flags,
      setPieces: setPieces,
      context: EngineContext(block: block),
    ),
  );

  List<String> get suggested => [
    for (final suggestion in result.suggestions) suggestion.question.id,
  ];
}

void main() {
  final content = validateContent(
    jsonDecode(
      File('assets/live_analysis/teamzone_example.json').readAsStringSync(),
    ),
  ).content!;
  _Match match() => _Match(content);

  test('the ground picture comes first, most important first', () {
    final m = match();
    expect(m.suggested, [
      'q.shape.formation',
      'q.press.height',
      'q.build_up.type',
      'q.on_win.type',
      'q.on_loss.type',
      // The eight ground observations since package 0.6.0 (2026-12-13).
      'q.press.character',
      'q.shape.with_ball',
      'q.shape.without_ball',
    ]);
    expect(m.result.next!.why.single.sv, 'Grundbilden');
    expect(m.result.progress.first.relevant, 8);
  });

  // Acceptance 3 and 4.
  test('short and long build-up open different branches', () {
    final short = match()..answer('q.build_up.type', ['short']);
    // In block 1 the ground picture goes on; the branch is suggested …
    expect(short.result.next!.question.block, 'b1');
    expect(short.suggested, contains('q.bu.first_line'));
    // … and leads the moment the coach is in block 2.
    short.block = 'b2';
    expect(short.result.next!.question.id, 'q.bu.first_line');
    expect(short.result.next!.why.single.sv, 'Kort uppspel');
    expect(short.suggested, containsAll(['q.bu.route', 'q.bu.keeper']));
    expect(short.suggested, isNot(contains('q.long.target')));

    final long = match()
      ..answer('q.build_up.type', ['long'])
      ..block = 'b2';
    expect(long.result.next!.question.id, 'q.long.target');
    expect(long.suggested, contains('q.long.second_ball'));
    expect(long.suggested, isNot(contains('q.bu.first_line')));
  });

  // Acceptance 5.
  test('high press and low block bring different branches', () {
    final high = match()..answer('q.press.height', ['high']);
    expect(
      high.suggested,
      containsAll(['q.press.first_line', 'q.press.our_six']),
    );
    expect(high.suggested, isNot(contains('q.low.gaps')));
    final low = match()..answer('q.press.height', ['low']);
    expect(low.suggested, containsAll(['q.low.gaps', 'q.low.back_line']));
    expect(low.suggested, isNot(contains('q.press.our_six')));
  });

  // Acceptance 6 and 7: block 1 + block 2 open block 3; an answer there
  // moves the next question.
  test('combinations steer block 3; its answers steer what follows', () {
    final m = match()
      ..answer('q.press.height', ['high'])
      ..answer('q.press.our_six', ['yes']);
    m.block = 'b3';
    expect(m.result.focus.single.focus.id, 'f.our_six');
    expect(m.result.next!.question.id, 'q.six.follow');

    m.answer('q.six.follow', ['sometimes']);
    expect(m.result.next!.question.id, 'q.six.who');
    expect(m.suggested, containsAll(['q.six.space', 'q.six.eight_use']));
    expect(m.suggested, isNot(contains('q.six.rotation')));
    expect(m.result.focus.single.answered, 1);
  });

  // Acceptance 8.
  test('a No makes irrelevant follow-ups less important', () {
    final m = match()
      ..answer('q.press.height', ['high'])
      ..answer('q.press.our_six', ['yes'])
      ..answer('q.six.follow', ['no']);
    m.block = 'b3';
    expect(m.result.next!.question.id, 'q.six.rotation');
    expect(
      m.result.demoted.map((q) => q.id),
      containsAll(['q.six.who', 'q.six.space', 'q.six.eight_use']),
    );
    expect(m.suggested, isNot(contains('q.six.who')));
  });

  // Acceptance 9 and 10.
  test('a question can be skipped and the analysis goes on', () {
    final m = match();
    m.skipped.add('q.shape.formation');
    expect(m.result.next!.question.id, 'q.press.height');
    // Going ahead to block 2 with block 1 half done.
    m
      ..answer('q.build_up.type', ['short'])
      ..block = 'b2';
    expect(m.result.next!.question.block, 'b2');
    expect(m.suggested, contains('q.press.height'));
    final progress = m.result.progress.first;
    expect((progress.answered, progress.skipped), (1, 1));
  });

  // Acceptance 11: anything can be answered, suggested or not; an answer
  // outside a branch is kept (historical), never removed.
  test('an answer outside the suggestions counts and is kept', () {
    final m = match()..answer('q.low.gaps', ['half_spaces']);
    expect(m.result.standing['q.low.gaps'], AnswerStanding.historical);
    m.answer('q.press.height', ['low']);
    expect(m.result.standing['q.low.gaps'], AnswerStanding.current);
    expect(m.suggested, isNot(contains('q.low.gaps')));
  });

  // Acceptance 12.
  test('a changed answer leaves the others, marked for verifying', () {
    final m = match()
      ..answer('q.press.height', ['high'])
      ..answer('q.press.our_six', ['yes'])
      ..answer('q.six.follow', ['yes'])
      ..answer('q.six.who', ['cf']);
    expect(m.result.standing['q.six.who'], AnswerStanding.current);
    // The parent changes: the branch still holds, so verify.
    m.answer('q.six.follow', ['sometimes']);
    expect(m.result.toVerify, ['q.six.who']);
    m.answer('q.six.who', ['cf']);
    expect(m.result.toVerify, isEmpty);
    // The press is not high after all: the branch is history, kept.
    m.answer('q.press.height', ['mid']);
    expect(m.result.standing['q.press.our_six'], AnswerStanding.historical);
    expect(m.answers, contains('q.six.who'));
    expect(m.suggested, contains('q.mid.start'));
  });

  // Acceptance 13.
  test('Oklart is an answer; not observed is no answer', () {
    final m = match()..answer('q.press.height', ['unclear']);
    expect(m.suggested, isNot(contains('q.press.height')));
    expect(m.suggested, isNot(contains('q.press.first_line')));
    expect(
      conditionHolds(
        const UnclearCondition('q.press.height'),
        content,
        _state(m),
      ),
      isTrue,
    );
    expect(
      conditionHolds(
        const UnansweredCondition('q.build_up.type'),
        content,
        _state(m),
      ),
      isTrue,
    );
  });

  // Acceptance 14.
  test('Problem and Möjlighet move their questions to the front', () {
    final m = match()..answer('q.press.height', ['high']);
    m.flags.add(const EngineFlag('problem', 'our_build_up'));
    expect(m.result.next!.question.id, 'q.press.first_line');
    expect(
      m.result.next!.why.map((label) => label.sv),
      contains('Problem i vårt uppspel: titta på deras press'),
    );

    final space = match();
    space.flags.add(const EngineFlag('opportunity', 'wide_depth'));
    // Block 3 questions, ahead of their block, still come first.
    expect(space.result.next!.question.id, 'q.space.cause');
  });

  // Package 0.4.1 (2026-12-09, the user's wish): a Problem or Möjlighet in
  // any area brings questions, not just a chip.
  test('every area brings questions for Problem and Möjlighet', () {
    for (final area in content.areas.where((area) => area.flaggable)) {
      for (final type in ['problem', 'opportunity']) {
        final m = match();
        m.flags.add(EngineFlag(type, area.id));
        final next = m.result.next!;
        expect(
          next.why,
          isNotEmpty,
          reason: '$type in ${area.id} gives a reason',
        );
        final rule = content.rules.singleWhere(
          (rule) => rule.id == 'r.$type.${area.id}',
        );
        expect(
          rule.questions,
          contains(next.question.id),
          reason: '$type in ${area.id} puts its own question first',
        );
      }
    }
  });

  // Package 0.5.0 (2026-12-09, the user's wish): a set piece brings its
  // questions, theirs and ours apart.
  test('a set piece brings its questions first, by type and side', () {
    for (final type in setPieceTypeIds) {
      for (final side in setPieceSideIds) {
        final m = match()..answer('q.press.height', ['high']);
        m.setPieces.add(EngineSetPiece(type, side));
        final next = m.result.next!;
        final rule = content.rules.singleWhere(
          (rule) =>
              rule.id == 'r.set_piece.${side == 'us' ? 'our' : 'their'}_$type',
        );
        expect(
          rule.questions,
          contains(next.question.id),
          reason: '$side $type puts its own question first',
        );
        expect(next.question.area, 'set_pieces');
      }
    }
    // Theirs and ours ask different things.
    final theirs = match()
      ..setPieces.add(const EngineSetPiece('corner', 'them'));
    final ours = match()..setPieces.add(const EngineSetPiece('corner', 'us'));
    expect(theirs.result.next!.question.id, 'q.sp.their_delivery');
    expect(ours.result.next!.question.id, 'q.sp.their_defending');
    // One question at the first; answered, it makes way. The next corner
    // asks more.
    theirs.answer('q.sp.their_delivery', ['inswing']);
    expect(theirs.result.next!.question.area, isNot('set_pieces'));
    theirs.setPieces.add(const EngineSetPiece('corner', 'them'));
    expect(theirs.result.next!.question.id, 'q.sp.first_ball');
    // Their corners do not bring ours.
    expect(theirs.suggested, isNot(contains('q.sp.their_defending')));
  });

  // 2026-12-13 (Matchläge §7): no quota per block; the package's
  // min_question_score decides what is worth asking.
  test('no quota per block; below the threshold nothing comes', () {
    final m = match()
      ..answer('q.build_up.type', ['short'])
      ..answer('q.press.height', ['high'])
      ..answer('q.on_win.type', ['direct'])
      ..answer('q.on_loss.type', ['counter_press']);
    final inBlock2 = m.result.suggestions.where(
      (s) => s.question.block == 'b2',
    );
    expect(inBlock2.length, greaterThan(5));
    for (final s in m.result.suggestions) {
      expect(s.score, greaterThanOrEqualTo(content.minQuestionScore));
    }
  });

  test('the eight ground questions are suggested from the start', () {
    expect(match().suggested.take(8).toSet(), {
      'q.shape.formation',
      'q.shape.with_ball',
      'q.shape.without_ball',
      'q.press.height',
      'q.press.character',
      'q.build_up.type',
      'q.on_win.type',
      'q.on_loss.type',
    });
  });

  test('after half-time the ground picture is checked again', () {
    final answers = {
      'q.shape.formation': const EngineAnswer(
        'q.shape.formation',
        {'4-3-3'},
        order: 1,
        period: 1,
      ),
    };
    QuestionSuggestion? of(int period) =>
        evaluateEngine(
              content,
              EngineState(
                answers: answers,
                context: EngineContext(block: 'b3', period: period, minute: 50),
              ),
            ).suggestions
            .where((s) => s.question.id == 'q.shape.formation')
            .firstOrNull;
    expect(of(1), isNull);
    expect(of(2)?.ask, QuestionAsk.halftime);
  });

  test('a behaviour seen once is asked again when a solution needs it', () {
    final answers = {
      'q.build_up.type': const EngineAnswer('q.build_up.type', {
        'short',
      }, order: 1),
      'q.bu.route': const EngineAnswer('q.bu.route', {'wide'}, order: 2),
    };
    final state = EngineState(
      answers: answers,
      context: const EngineContext(block: 'b2'),
    );
    expect(answerConfirmed(content, answers['q.bu.route']!), isFalse);
    final plain = evaluateEngine(content, state).suggestions;
    expect(plain.any((s) => s.question.id == 'q.bu.route'), isFalse);
    final wanted = evaluateEngine(
      content,
      state,
      wanted: const {'q.bu.route': ContentLabel('Behövs', 'Needed')},
    ).suggestions.firstWhere((s) => s.question.id == 'q.bu.route');
    expect(wanted.ask, QuestionAsk.confirm);
    expect(
      answerConfirmed(
        content,
        const EngineAnswer('q.bu.route', {'wide'}, order: 2, seen: 2),
      ),
      isTrue,
    );
  });

  test('two tracks: Vi har bollen and De har bollen, kept in place', () {
    final suggestions = match().result.suggestions;
    final picked = pickTracks(content, suggestions);
    expect(picked.keys, [trackUs, trackThem]);
    for (final entry in picked.entries) {
      expect(trackOf(content, entry.value.question), entry.key);
    }
    // What a track shows stays while it is worth asking.
    final other = suggestions.lastWhere(
      (s) => trackOf(content, s.question) == trackThem,
    );
    final kept = pickTracks(
      content,
      suggestions,
      shown: {trackThem: other.question.id},
    );
    expect(kept[trackThem]!.question.id, other.question.id);
    // Byt: set aside, the next comes.
    final passed = pickTracks(
      content,
      suggestions,
      passed: {picked[trackUs]!.question.id},
    );
    expect(passed[trackUs]!.question.id, isNot(picked[trackUs]!.question.id));
  });

  test('context, count and decision conditions', () {
    final m = match()..answer('q.press.height', ['high']);
    final state = EngineState(
      answers: m.answers,
      context: const EngineContext(
        block: 'b2',
        period: 1,
        minute: 12,
        score: 'trailing',
      ),
      decisions: const [EngineDecision('resp.lock_wide', 'active')],
    );
    bool holds(Condition condition) =>
        conditionHolds(condition, content, state);
    expect(
      holds(
        const ContextCondition(
          blocks: {'b2'},
          periods: {1},
          fromMinute: 10,
          toMinute: 15,
          scores: {'trailing', 'level'},
        ),
      ),
      isTrue,
    );
    expect(holds(const ContextCondition(scores: {'leading'})), isFalse);
    expect(holds(const CountCondition('press', 1)), isTrue);
    expect(holds(const CountCondition('press', 2)), isFalse);
    expect(
      holds(const DecisionCondition('resp.lock_wide', statuses: {'active'})),
      isTrue,
    );
    expect(
      holds(const DecisionCondition('resp.lock_wide', statuses: {'closed'})),
      isFalse,
    );
    expect(scoreState(2, 1), 'leading');
  });

  test('taps: single replaces, multi toggles, exclusive stands alone', () {
    final height = content.question('q.press.height')!;
    expect(tapAnswer(height, {'high'}, 'low'), {'low'});
    expect(tapAnswer(height, {'high'}, 'nonsense'), {'high'});
    final who = content.question('q.six.who')!;
    var values = tapAnswer(who, {}, 'cf');
    values = tapAnswer(who, values, 'cm');
    expect(values, {'cf', 'cm'});
    expect(tapAnswer(who, values, 'cm'), {'cf'});
    expect(tapAnswer(who, values, 'unclear'), {'unclear'});
    expect(tapAnswer(who, {'unclear'}, 'cf'), {'cf'});
    expect(tapAnswer(who, values, 'varies'), {'varies'});
    expect(validAnswer(who, {'cf', 'cm'}), isTrue);
    expect(validAnswer(who, {'cf', 'unclear'}), isFalse);
    expect(validAnswer(height, {'high', 'low'}), isFalse);
    expect(validAnswer(height, const {}), isFalse);
  });

  test('the block follows the minute', () {
    expect(blockAt(content, 0)!.id, 'b1');
    expect(blockAt(content, 9)!.id, 'b2');
    expect(blockAt(content, 25)!.id, 'b3');
    expect(blockAt(content, 70)!.id, 'b3');
  });
}

EngineState _state(_Match m) => EngineState(answers: m.answers);
