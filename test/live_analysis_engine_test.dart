import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_conditions.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_branches.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_state.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine_tracks.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/solutions.dart';

/// A match being analysed: answers in the order given, as the workspace
/// will register them.
class _Match {
  _Match(this.content);
  final AnalysisContent content;
  final answers = <String, EngineAnswer>{};
  final skipped = <String>{};
  final flags = <EngineFlag>[];
  final setPieces = <EngineSetPiece>[];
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

  EngineState get state => EngineState(
    answers: answers,
    skipped: skipped,
    flags: flags,
    setPieces: setPieces,
  );

  /// As the workspace runs it: what each question can add to a branch
  /// moves it (2026-12-14).
  EngineResult get result => evaluateEngine(
    content,
    state,
    needs: questionNeeds(content, state, allSolutionsFor(content, state)),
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
    // A ground question needs no generic reason (2026-12-14).
    expect(m.result.next!.why, isEmpty);
  });

  // Acceptance 3 and 4.
  test('short and long build-up open different branches', () {
    final short = match()..answer('q.build_up.type', ['short']);
    // No waiting for minute 6 (2026-12-14): what a solution needs for
    // the short build-up comes at once, with what it is for.
    expect(short.result.next!.question.id, 'q.bu.route');
    expect(short.result.next!.why.map((w) => w.sv), [
      'Behövs för SKUGGA SEXAN',
      'Kort uppspel',
    ]);
    expect(short.suggested, containsAll(['q.bu.first_line', 'q.bu.keeper']));
    expect(short.suggested, isNot(contains('q.long.target')));

    final long = match()..answer('q.build_up.type', ['long']);
    expect(long.suggested.first, 'q.long.target');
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
    expect(m.result.focus.single.focus.id, 'f.our_six');
    expect(m.result.next!.question.id, 'q.six.follow');

    m.answer('q.six.follow', ['sometimes']);
    expect(
      m.suggested,
      containsAll(['q.six.who', 'q.six.space', 'q.six.eight_use']),
    );
    expect(m.suggested, isNot(contains('q.six.rotation')));
    expect(m.result.focus.single.answered, 1);
  });

  // Acceptance 8.
  test('a No makes irrelevant follow-ups less important', () {
    final m = match()
      ..answer('q.press.height', ['high'])
      ..answer('q.press.our_six', ['yes'])
      ..answer('q.six.follow', ['no']);
    expect(m.suggested, contains('q.six.rotation'));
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
    // Going on with the ground structure half known.
    m.answer('q.build_up.type', ['short']);
    expect(m.result.next!.question.block, 'b2');
    expect(m.suggested, contains('q.press.height'));
    expect(m.suggested, isNot(contains('q.shape.formation')));
  });

  // Acceptance 11: anything can be answered, suggested or not; an answer
  // outside a branch is kept (historical), never removed.
  test('an answer outside the suggestions counts and is kept', () {
    final m = match()..answer('q.low.gaps', ['half_spaces']);
    expect(m.result.standing['q.low.gaps'], AnswerStanding.historical);
    m.answer('q.press.height', ['low']);
    expect(m.result.standing['q.low.gaps'], AnswerStanding.current);
    // Not asked as new; at most to see the behaviour again.
    final gaps = m.result.suggestions
        .where((s) => s.question.id == 'q.low.gaps')
        .firstOrNull;
    expect(gaps?.ask, anyOf(isNull, QuestionAsk.confirm));
  });

  // Acceptance 12.
  test('a changed answer leaves the others, marked for verifying', () {
    final m = match()
      ..answer('q.press.height', ['high'])
      ..answer('q.press.our_six', ['yes'])
      ..answer('q.six.follow', ['yes'])
      ..answer('q.six.who', ['cf']);
    expect(m.result.standing['q.six.who'], AnswerStanding.current);
    // The parent changes but still brings it: nothing to look at again
    // (2026-12-14: only what the change affects).
    m.answer('q.six.follow', ['sometimes']);
    expect(m.result.standing['q.six.who'], AnswerStanding.current);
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
    // Its own questions come first, whatever their level.
    final rule = content.rules.singleWhere(
      (r) => r.id == 'r.opportunity.wide_depth',
    );
    expect(rule.questions, contains(space.result.next!.question.id));
    expect(space.suggested.take(3), contains('q.space.cause'));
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

  // 2026-12-13 (Matchläge §7): no quota; the package's
  // min_question_score decides what is worth asking.
  test('no quota; below the threshold nothing comes', () {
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
                context: EngineContext(period: period, minute: 50),
              ),
            ).suggestions
            .where((s) => s.question.id == 'q.shape.formation')
            .firstOrNull;
    expect(of(1), isNull);
    expect(of(2)?.ask, QuestionAsk.halftime);
  });

  // 2026-12-14: no minutes – asked again once something else has been
  // registered since, never straight after the first tap.
  test('a behaviour seen once is asked again when a solution needs it', () {
    const need = {
      'q.bu.route': QuestionNeed(
        NeedKind.confirm,
        ContentLabel('Behövs', 'Needed'),
      ),
    };
    var answers = {
      'q.build_up.type': const EngineAnswer('q.build_up.type', {
        'short',
      }, order: 1),
      'q.bu.route': const EngineAnswer('q.bu.route', {'wide'}, order: 2),
    };
    expect(answerConfirmed(content, answers['q.bu.route']!), isFalse);
    QuestionSuggestion? route(Map<String, QuestionNeed> needs) =>
        evaluateEngine(
          content,
          EngineState(answers: answers),
          needs: needs,
        ).suggestions.where((s) => s.question.id == 'q.bu.route').firstOrNull;
    expect(route(const {}), isNull);
    // Just answered: not straight back.
    expect(route(need), isNull);
    answers = {
      ...answers,
      'q.press.height': const EngineAnswer('q.press.height', {
        'high',
      }, order: 3),
    };
    expect(route(need)?.ask, QuestionAsk.confirm);
    expect(
      answerConfirmed(
        content,
        const EngineAnswer('q.bu.route', {'wide'}, order: 2, seen: 2),
      ),
      isTrue,
    );
  });

  test('two tracks, each a stable group to swipe through', () {
    final m = match();
    final suggestions = m.result.suggestions;
    for (final track in tracks) {
      final group = groupTrack(content, suggestions, track);
      expect(group.ids.length, inInclusiveRange(1, groupSize));
      for (final id in group.ids) {
        expect(trackOf(content, content.question(id)!), track);
      }
      // The best in front.
      expect(group.current, group.ids.first);
    }
    final them = groupTrack(content, suggestions, trackThem);
    // A swipe: the next in front, nothing answered, places kept.
    final next = moveInGroup(them, 1)!;
    final moved = groupTrack(
      content,
      suggestions,
      trackThem,
      before: them.ids,
      current: next,
    );
    expect(moved.current, next);
    expect(moved.ids, them.ids);
    // Answered: kept behind to correct, the best open one in front.
    m.answer(them.current!, ['4-4-2']);
    final after = groupTrack(
      content,
      m.result.suggestions,
      trackThem,
      before: them.ids,
      answered: m.answers.keys.toSet(),
    );
    expect(after.ids, contains(them.current));
    expect(after.current, isNot(them.current));
    expect(after.open, isNot(contains(them.current)));
    // Never past the first.
    expect(moveInGroup(after, -99), after.ids.first);
  });

  test('context, count and decision conditions', () {
    final m = match()..answer('q.press.height', ['high']);
    final state = EngineState(
      answers: m.answers,
      context: const EngineContext(period: 1, minute: 12, score: 'trailing'),
      decisions: const [EngineDecision('resp.lock_wide', 'active')],
    );
    bool holds(Condition condition) =>
        conditionHolds(condition, content, state);
    expect(
      holds(
        const ContextCondition(
          periods: {1},
          fromMinute: 10,
          toMinute: 15,
          scores: {'trailing', 'level'},
        ),
      ),
      isTrue,
    );
    expect(holds(const ContextCondition(scores: {'leading'})), isFalse);
    // A time block never holds (2026-12-14): an older rule cannot fire.
    expect(holds(const ContextCondition(blocks: {'b2'})), isFalse);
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
  // 2026-12-14 (§6): a concrete situation is a priority, not a lock.
  test('a chosen situation puts its questions and solutions first', () {
    final m = match()..answer('q.press.height', ['high']);
    final before = m.suggested;
    m.flags.add(
      const EngineFlag(
        'problem',
        'our_build_up',
        situation: 'sit.stuck_build_up',
      ),
    );
    final own = content.situation('sit.stuck_build_up')!.questions;
    // Its open questions first, the rest still there.
    expect(own, contains(m.result.next!.question.id));
    expect(m.suggested.toSet(), containsAll(before.toSet().difference({})));
    // Answered already: not asked again.
    expect(m.suggested, isNot(contains('q.press.height')));
    // Its solution first in its category.
    final solutions = allSolutionsFor(content, m.state);
    final investigate = solutions
        .where((s) => s.category == SolutionCategory.investigate)
        .map((s) => s.response.id)
        .toList();
    expect(
      content.situation('sit.stuck_build_up')!.responses,
      contains(investigate.first),
    );
  });

  test('a solution can be recommended while other questions are open', () {
    final m = match()
      ..answer('q.press.height', ['high'])
      ..answer('q.press.free_player', ['fb'])
      ..answer('q.build_up.type', ['short'])
      ..answer('q.press.free_player', ['fb']);
    // Seen again when asked again: confirmed (the helper stands for it).
    m.answers['q.press.free_player'] = EngineAnswer(
      'q.press.free_player',
      {'fb'},
      order: 4,
      firstOrder: 2,
      changedOrder: 2,
      seen: 2,
    );
    final find = allSolutionsFor(
      content,
      m.state,
    ).firstWhere((s) => s.response.id == 'resp.find_free_man');
    expect(find.category, SolutionCategory.recommended);
    expect(m.suggested, isNotEmpty);
  });

  test('the tracks move on apart', () {
    final m = match()
      ..answer('q.build_up.type', ['short'])
      ..answer('q.bu.route', ['wide']);
    final them = groupTrack(content, m.result.suggestions, trackThem).shown!;
    final us = groupTrack(content, m.result.suggestions, trackUs).shown!;
    // De har bollen is into their wide build-up (level 3) while Vi har
    // bollen still has the ground structure of their press to map.
    expect(levelOf(content, them.question), 2);
    expect(levelOf(content, us.question), 0);
  });

  test('their press changes: only what builds on it is looked at again', () {
    final m = match()
      ..answer('q.build_up.type', ['short'])
      ..answer('q.bu.route', ['wide'])
      ..answer('q.press.height', ['high'])
      ..answer('q.press.free_player', ['fb'])
      ..answer('q.press.height', ['mid']);
    final standing = m.result.standing;
    // The build-up stands.
    expect(standing['q.bu.route'], AnswerStanding.current);
    // The high-press branch is history, kept.
    expect(standing['q.press.free_player'], AnswerStanding.historical);
    expect(m.answers, contains('q.press.free_player'));
  });

  // S5 (2026-12-14): the analysis moves with what we know, not the clock.
  test(
    'the ground structure after 3 or after 15 minutes: the same next step',
    () {
      EngineResult at(int minute) {
        final m = match()
          ..answer('q.shape.formation', ['4-4-2'])
          ..answer('q.build_up.type', ['short'])
          ..answer('q.press.height', ['high']);
        final needs = questionNeeds(
          content,
          m.state,
          allSolutionsFor(content, m.state),
        );
        return evaluateEngine(
          content,
          EngineState(
            answers: m.answers,
            context: EngineContext(period: 1, minute: minute),
          ),
          needs: needs,
        );
      }

      final early = at(3), late = at(15);
      expect(
        early.suggestions.map((s) => s.question.id),
        late.suggestions.map((s) => s.question.id),
      );
      expect(
        early.suggestions.map((s) => s.score),
        late.suggestions.map((s) => s.score),
      );
      // Straight into the branches: behaviours come before the rest of the
      // ground structure once a branch needs them.
      expect(levelOf(content, early.next!.question), greaterThan(0));
    },
  );

  test('ten minutes away: nothing waits, nothing is overdue', () {
    final m = match()..answer('q.press.height', ['high']);
    EngineResult at(int minute) => evaluateEngine(
      content,
      EngineState(
        answers: m.answers,
        context: EngineContext(period: 1, minute: minute),
      ),
    );
    final before = at(8), after = at(18);
    expect(
      after.suggestions.map((s) => s.question.id),
      before.suggestions.map((s) => s.question.id),
    );
    expect(
      after.suggestions.map((s) => s.score),
      before.suggestions.map((s) => s.score),
    );
  });

  test('an opportunity chosen leads to its concrete solution', () {
    final m = match()
      ..flags.add(
        const EngineFlag(
          'opportunity',
          'wide_depth',
          situation: 'sit.space_behind_fb',
        ),
      );
    final own = content.situation('sit.space_behind_fb')!;
    expect(own.questions, contains(m.result.next!.question.id));
    m
      ..answer('q.space.cause', ['fb_steps'])
      ..answer('q.space.use', ['winger_run']);
    // Confirmed when seen again.
    for (final id in ['q.space.cause', 'q.space.use']) {
      final a = m.answers[id]!;
      m.answers[id] = EngineAnswer(id, a.values, order: a.order, seen: 2);
    }
    final behind = allSolutionsFor(
      content,
      m.state,
    ).firstWhere((s) => s.response.id == 'resp.behind_full_back');
    expect(behind.category, SolutionCategory.recommended);
  });

  test('nothing worth asking: quiet', () {
    final quiet = AnalysisContent(
      info: content.info,
      blocks: content.blocks,
      areas: content.areas,
      questions: [
        for (final q in content.questions)
          if (!q.suggested) q,
      ],
      rules: const [],
    );
    expect(evaluateEngine(quiet, const EngineState()).suggestions, isEmpty);
  });
}

EngineState _state(_Match m) => EngineState(answers: m.answers);
