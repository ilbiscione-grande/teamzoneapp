/// What the dependency engine reads (Live Analysis 2.0, step 1b): the
/// current answers, skipped questions, Problem/Möjlighet flags, decisions
/// and where the match is. Built by the workspace from the registrations;
/// the engine itself has no I/O.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

/// The answer a question has now. [order] grows with every registration
/// (the engine compares it to see what changed after what); [firstOrder]
/// is when the question was first answered, so a change can be told from
/// a first answer.
class EngineAnswer {
  const EngineAnswer(
    this.question,
    this.values, {
    required this.order,
    int? firstOrder,
    int? changedOrder,
    this.seen = 1,
    this.period,
    this.minute,
  }) : firstOrder = firstOrder ?? order,
       changedOrder = changedOrder ?? order;
  final String question;
  final Set<String> values;
  final int order, firstOrder;

  /// When these values were first given: the same answer again (to
  /// confirm it) is not a change, so what builds on it stands.
  final int changedOrder;

  /// How many times in a row these values were given (by any leader): a
  /// behaviour seen once is not yet a pattern (2026-12-13).
  final int seen;

  /// The half and match minute the answer was given in, if the clock ran.
  final int? period;
  final int? minute;

  /// Changed since it was first given.
  bool get changed => changedOrder != firstOrder;
}

/// An open Problem or Möjlighet.
class EngineFlag {
  const EngineFlag(this.type, this.area);

  /// `problem` or `opportunity`.
  final String type;
  final String area;
}

/// A set piece registered in the match.
class EngineSetPiece {
  const EngineSetPiece(this.type, this.side);

  /// `corner`, `free_kick`, `throw_in` or `penalty`.
  final String type;

  /// `us` or `them`.
  final String side;
}

class EngineDecision {
  const EngineDecision(this.response, this.status, {this.evaluation});
  final String response, status;

  /// The latest evaluation's result (working, partly, not_working,
  /// too_early), if evaluated.
  final String? evaluation;
}

/// Leading, level or trailing, from the score.
String scoreState(int us, int them) => us > them
    ? 'leading'
    : us < them
    ? 'trailing'
    : 'level';

/// Where in the match.
class EngineContext {
  const EngineContext({
    this.block,
    this.period,
    this.minute,
    this.score = 'level',
  });

  /// The block the workspace is in (the coach can go ahead or stay).
  final String? block;
  final int? period;
  final int? minute;
  final String score;
}

class EngineState {
  const EngineState({
    this.answers = const {},
    this.skipped = const {},
    this.flags = const [],
    this.setPieces = const [],
    this.decisions = const [],
    this.context = const EngineContext(),
    this.reopened = const {},
  });

  /// Question id → its current answer.
  final Map<String, EngineAnswer> answers;

  /// Questions set aside (Hoppa över): not suggested again by themselves.
  final Set<String> skipped;
  final List<EngineFlag> flags;
  final List<EngineSetPiece> setPieces;
  final List<EngineDecision> decisions;
  final EngineContext context;

  /// Answered questions to ask again: the opponent changed in their area
  /// (step 4a). Their answers still hold until answered again.
  final Set<String> reopened;

  /// The question answered last, if any.
  String? get lastAnswered {
    EngineAnswer? last;
    for (final answer in answers.values) {
      if (last == null || answer.order > last.order) last = answer;
    }
    return last?.question;
  }
}

/// The block a minute falls in: the one whose range holds it, else the
/// last one started; the first before any.
ContentBlock? blockAt(AnalysisContent content, int minute) {
  ContentBlock? started;
  for (final block in content.blocks) {
    if (minute >= block.fromMinute && minute <= block.toMinute) return block;
    if (block.fromMinute <= minute) started = block;
  }
  return started ?? content.blocks.firstOrNull;
}

/// The answers after a tap on [answer] in [question], given [current]:
/// a single choice replaces; a multi toggles, and an exclusive answer
/// (Inget, Oklart, …) stands alone – choosing it clears the others,
/// choosing another clears it. An unknown answer changes nothing.
Set<String> tapAnswer(
  ContentQuestion question,
  Set<String> current,
  String answer,
) {
  final chosen = question.answer(answer);
  if (chosen == null) return current;
  if (!question.isMulti) return {answer};
  if (current.contains(answer)) return {...current}..remove(answer);
  if (chosen.isExclusive) return {answer};
  return {
    for (final id in current)
      if (!(question.answer(id)?.isExclusive ?? false)) id,
    answer,
  };
}

/// Whether [values] is a valid answer to [question]: known answers, and
/// an exclusive one alone (only a multi takes several).
bool validAnswer(ContentQuestion question, Set<String> values) {
  if (values.isEmpty) return false;
  if (values.any((id) => question.answer(id) == null)) return false;
  if (values.length == 1) return true;
  if (!question.isMulti) return false;
  return !values.any((id) => question.answer(id)!.isExclusive);
}
