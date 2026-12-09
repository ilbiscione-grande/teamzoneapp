/// Conditions in a live-analysis content package (Live Analysis 2.0,
/// docs/implementation/live-analysis-2.md §6–7): plain data, one key per
/// object, no expressions or code. Parsed from validated JSON; the engine
/// (step 1b) evaluates them.
library;

/// The keys a condition may have, as the JSON schema lists them.
const conditionKeys = {
  'all',
  'any',
  'not',
  'answer',
  'answered',
  'unanswered',
  'unclear',
  'flag',
  'set_piece',
  'context',
  'count',
  'decision',
};

/// The flag types (Problem, Möjlighet).
const flagTypes = {'problem', 'opportunity'};

/// Set piece types and sides a condition may name (2026-12-09: a set
/// piece registered under Fast sit. brings its questions).
const setPieceTypeIds = {'corner', 'free_kick', 'throw_in', 'penalty'};
const setPieceSideIds = {'us', 'them'};

/// Score states a context condition may name.
const scoreStates = {'leading', 'level', 'trailing'};

/// Decision statuses a condition may name (the decided ones; a suggestion
/// is not a decision).
const decisionStatuses = {
  'chosen',
  'communicated',
  'active',
  'evaluated',
  'adjusted',
  'closed',
  'replaced',
};

sealed class Condition {
  const Condition();

  /// Parses a validated condition.
  factory Condition.fromJson(Map<String, dynamic> json) {
    final entry = json.entries.single;
    final value = entry.value;
    return switch (entry.key) {
      'all' => AllCondition([
        for (final item in value as List)
          Condition.fromJson(Map<String, dynamic>.from(item as Map)),
      ]),
      'any' => AnyCondition([
        for (final item in value as List)
          Condition.fromJson(Map<String, dynamic>.from(item as Map)),
      ]),
      'not' => NotCondition(
        Condition.fromJson(Map<String, dynamic>.from(value as Map)),
      ),
      'answer' => AnswerCondition((value as Map)['question'] as String, {
        for (final id in value['in'] as List) id as String,
      }),
      'answered' => AnsweredCondition(value as String),
      'unanswered' => UnansweredCondition(value as String),
      'unclear' => UnclearCondition(value as String),
      'flag' => FlagCondition(
        (value as Map)['type'] as String,
        area: value['area'] as String?,
      ),
      'set_piece' => SetPieceCondition(
        types: _strings((value as Map)['type']),
        side: value['side'] as String?,
        min: value['min'] as int? ?? 1,
      ),
      'context' => ContextCondition(
        blocks: _strings((value as Map)['block']),
        periods: {for (final p in value['period'] as List? ?? []) p as int},
        fromMinute: value['from_minute'] as int?,
        toMinute: value['to_minute'] as int?,
        scores: _strings(value['score']),
      ),
      'count' => CountCondition(
        (value as Map)['area'] as String,
        value['min'] as int,
      ),
      'decision' => DecisionCondition(
        (value as Map)['response'] as String,
        statuses: _strings(value['status']),
      ),
      final key => throw ArgumentError('Unknown condition "$key"'),
    };
  }

  /// Every question the condition reads (for references and dependencies).
  Set<String> get questions => switch (this) {
    AllCondition(:final items) ||
    AnyCondition(:final items) => {for (final item in items) ...item.questions},
    NotCondition(:final inner) => inner.questions,
    AnswerCondition(:final question) ||
    AnsweredCondition(:final question) ||
    UnansweredCondition(:final question) ||
    UnclearCondition(:final question) => {question},
    _ => const {},
  };

  /// Whether it reads a mark the coach made: a Problem or Möjlighet flag,
  /// or a set piece. What a mark brings comes first, whatever the block.
  bool get readsMarks => switch (this) {
    AllCondition(:final items) ||
    AnyCondition(:final items) => items.any((item) => item.readsMarks),
    NotCondition(:final inner) => inner.readsMarks,
    FlagCondition() || SetPieceCondition() => true,
    _ => false,
  };

  /// The answers it names, per question.
  Map<String, Set<String>> get namedAnswers {
    final result = <String, Set<String>>{};
    void visit(Condition condition) {
      switch (condition) {
        case AllCondition(:final items) || AnyCondition(:final items):
          items.forEach(visit);
        case NotCondition(:final inner):
          visit(inner);
        case AnswerCondition(:final question, :final answers):
          result.putIfAbsent(question, () => {}).addAll(answers);
        default:
      }
    }

    visit(this);
    return result;
  }
}

Set<String> _strings(Object? value) => {
  for (final item in value as List? ?? const []) item as String,
};

class AllCondition extends Condition {
  const AllCondition(this.items);
  final List<Condition> items;
}

class AnyCondition extends Condition {
  const AnyCondition(this.items);
  final List<Condition> items;
}

class NotCondition extends Condition {
  const NotCondition(this.inner);
  final Condition inner;
}

/// The question has one of [answers] among its current answers.
class AnswerCondition extends Condition {
  const AnswerCondition(this.question, this.answers);
  final String question;
  final Set<String> answers;
}

class AnsweredCondition extends Condition {
  const AnsweredCondition(this.question);
  final String question;
}

class UnansweredCondition extends Condition {
  const UnansweredCondition(this.question);
  final String question;
}

/// Answered as observed but unclear.
class UnclearCondition extends Condition {
  const UnclearCondition(this.question);
  final String question;
}

/// An open Problem or Möjlighet, in [area] or any.
class FlagCondition extends Condition {
  const FlagCondition(this.type, {this.area});
  final String type;
  final String? area;
}

/// At least [min] set pieces registered in the match: of one of [types]
/// (any when empty), by [side] (`us` or `them`; either when null). [min]
/// lets a package ask more as a set piece comes back.
class SetPieceCondition extends Condition {
  const SetPieceCondition({this.types = const {}, this.side, this.min = 1});
  final Set<String> types;
  final String? side;
  final int min;
}

/// Where in the match: empty sets and null minutes mean any.
class ContextCondition extends Condition {
  const ContextCondition({
    this.blocks = const {},
    this.periods = const {},
    this.fromMinute,
    this.toMinute,
    this.scores = const {},
  });
  final Set<String> blocks;
  final Set<int> periods;
  final int? fromMinute, toMinute;
  final Set<String> scores;
}

/// At least [min] questions answered in [area].
class CountCondition extends Condition {
  const CountCondition(this.area, this.min);
  final String area;
  final int min;
}

/// A decision on [response], in one of [statuses] (any when empty).
class DecisionCondition extends Condition {
  const DecisionCondition(this.response, {this.statuses = const {}});
  final String response;
  final Set<String> statuses;
}
