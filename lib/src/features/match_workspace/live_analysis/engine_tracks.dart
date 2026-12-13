/// The match mode's two tracks (2026-12-13, Matchläge §5): at most two
/// questions at once, one about each side of possession – **Vi har
/// bollen** and **De har bollen** – always in the same place. The coach
/// answers in any order; an answer brings the next question in its own
/// track while the other track stays. Pure: no I/O.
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

/// The question for each track, from [suggestions] (best first).
///
/// [shown]: what each track shows now. It stays while it is still worth
/// asking, so nothing moves under the coach's thumb; it goes when it is
/// answered or no longer relevant. [passed]: questions the coach set
/// aside with Byt – taken last, and again when nothing else is left.
Map<String, QuestionSuggestion> pickTracks(
  AnalysisContent content,
  List<QuestionSuggestion> suggestions, {
  Map<String, String> shown = const {},
  Set<String> passed = const {},
}) {
  final picked = <String, QuestionSuggestion>{};
  for (final track in tracks) {
    final inTrack = [
      for (final suggestion in suggestions)
        if (trackOf(content, suggestion.question) == track) suggestion,
    ];
    final kept = inTrack
        .where((s) => s.question.id == shown[track])
        .firstOrNull;
    final pick =
        kept ??
        inTrack.where((s) => !passed.contains(s.question.id)).firstOrNull ??
        inTrack.firstOrNull;
    if (pick != null) picked[track] = pick;
  }
  return picked;
}
