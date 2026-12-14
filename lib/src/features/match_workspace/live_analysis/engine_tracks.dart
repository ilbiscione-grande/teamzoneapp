/// The match mode's two tracks (2026-12-13, Matchläge §5): one question
/// in front of the coach in each, about each side of possession – **Vi
/// har bollen** and **De har bollen** – always in the same place. Each
/// track holds a small group of questions to swipe between (2026-12-14),
/// answered in any order; an answer brings the next in its own track
/// while the other track stays. Pure: no I/O.
library;

import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/engine.dart';

/// Vi har bollen.
const trackUs = 'us';

/// De har bollen.
const trackThem = 'them';

/// The tracks in the order they stand on screen.
const tracks = [trackUs, trackThem];

/// The track [question] belongs to: the package's word, else its area's
/// situation – our ball and their loss of it are ours, their ball and
/// their win of it theirs. Shape and set pieces go with theirs unless
/// the package says otherwise.
String trackOf(AnalysisContent content, ContentQuestion question) {
  final said = question.track;
  if (said != null) return said;
  final situation = content.areas
      .where((area) => area.id == question.area)
      .firstOrNull
      ?.situation;
  return switch (situation) {
    'our_ball' || 'they_lose' => trackUs,
    _ => trackThem,
  };
}

/// About how many open questions a track's group holds (2026-12-14):
/// a design value, not a quota.
const groupSize = 5;

/// Answered questions a group keeps behind the open ones, to look at
/// and correct.
const groupAnswered = 3;

/// One track's group of questions (2026-12-14, svepbara frågor): one
/// shown at a time, the others a swipe away. The order is stable – a
/// question keeps its place while it is in the group – and a swipe never
/// answers anything.
class TrackGroup {
  const TrackGroup(this.ids, this.current, this.open);

  static const empty = TrackGroup([], null, {});

  /// The questions in their places.
  final List<String> ids;

  /// The one shown; null: nothing open to ask (answered ones are still
  /// a swipe back).
  final String? current;

  /// The questions worth asking now, with why.
  final Map<String, QuestionSuggestion> open;

  int get index => current == null ? ids.length : ids.indexOf(current!);

  /// The shown question, when it is one to ask.
  QuestionSuggestion? get shown => current == null ? null : open[current];

  int get openCount => ids.where(open.containsKey).length;
}

/// [track]'s group from [suggestions] (best first). [before] is the
/// group as it stood, [current] the question the coach has in front of
/// them (null: take the best open one), [answered] the questions with an
/// answer.
TrackGroup groupTrack(
  AnalysisContent content,
  List<QuestionSuggestion> suggestions,
  String track, {
  List<String> before = const [],
  String? current,
  Set<String> answered = const {},
}) {
  final inTrack = [
    for (final suggestion in suggestions)
      if (trackOf(content, suggestion.question) == track) suggestion,
  ];
  final open = {for (final s in inTrack) s.question.id: s};
  // Relevance decides who is in the group: the best few, and the one in
  // front of the coach. Those that stay keep their places; a newcomer
  // goes last.
  final wanted = {
    ...inTrack.take(groupSize).map((s) => s.question.id),
    if (current != null && open.containsKey(current)) current,
  };
  // What stays: wanted questions, and the latest answered ones.
  final answeredKept = before
      .where((id) => !open.containsKey(id) && answered.contains(id))
      .toList();
  final dropAnswered = answeredKept
      .take((answeredKept.length - groupAnswered).clamp(0, answeredKept.length))
      .toSet();
  final ids = [
    for (final id in before)
      if (wanted.contains(id) ||
          (!open.containsKey(id) &&
              answered.contains(id) &&
              !dropAnswered.contains(id)))
        id,
  ];
  for (final id in wanted) {
    if (!ids.contains(id)) ids.add(id);
  }
  String? shown = current != null && ids.contains(current) ? current : null;
  // The best open one in the group: the engine's order.
  shown ??= inTrack.map((s) => s.question.id).where(ids.contains).firstOrNull;
  return TrackGroup(List.unmodifiable(ids), shown, open);
}

/// Swiped [delta] places in [group]: the question now in front, or null
/// past the end (nothing to ask) when nothing is open.
String? moveInGroup(TrackGroup group, int delta) {
  if (group.ids.isEmpty) return group.current;
  final last = group.current == null && group.openCount == 0
      ? group.ids.length
      : group.ids.length - 1;
  final to = (group.index + delta).clamp(0, last);
  return to >= group.ids.length ? null : group.ids[to];
}
