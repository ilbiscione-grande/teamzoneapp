part of 'content_validate.dart';

/// The tactical core 1.0's parts of a package (§29): typed links,
/// variants, evaluation questions and the team's adaptations, and – for a
/// package with `method: core` – that the bank is complete.
extension _Core on _Checker {
  /// A question's links: each names a solution (and variant) that exists
  /// and answers the question has.
  void links(Map<String, dynamic> map, String path) {
    final questionId = map['id'] as String?;
    final items = list(map['links'], '$path.links', max: 60);
    for (var i = 0; i < items.length; i++) {
      final at = '$path.links[$i]';
      final link = object(
        items[i],
        at,
        required: const {'solution', 'type', 'on'},
        allowed: const {
          'solution',
          'type',
          'on',
          'rank',
          'variant',
          'weight',
          'note',
        },
      );
      if (link == null) continue;
      final solution = id(link['solution'], '$at.solution');
      if (solution != null && !responses.contains(solution)) {
        issue('$at.solution', 'reference', 'No solution "$solution"');
      }
      final type = oneOf(link['type'], '$at.type', linkTypes, optional: false);
      oneOf(link['rank'], '$at.rank', linkRanks);
      final on = ids(link['on'], '$at.on', max: 20);
      if (on.isEmpty) issue('$at.on', 'required', 'A link holds on an answer');
      if (questionId != null) answerRefs(questionId, on, '$at.on');
      final variant = link['variant'];
      if (type == 'variant' && variant == null) {
        issue('$at.variant', 'required', 'A variant link names its variant');
      }
      if (variant != null) {
        final known = responseVariants[solution] ?? const <String>{};
        if (variant is! String || !known.contains(variant)) {
          issue('$at.variant', 'reference', 'No variant "$variant"');
        }
      }
      integer(link['weight'], '$at.weight', min: -20, max: 20);
      label(link['note'], '$at.note', optional: true);
    }
    label(map['if_no'], '$path.if_no', optional: true);
    final group = map['group'];
    if (group != null && (group is! String || group.length > 40)) {
      issue('$path.group', 'text', 'Expected a group of at most 40');
    }
  }

  /// A solution's variants, evaluation question and track.
  void solutionParts(Map<String, dynamic> map, String path) {
    oneOf(map['track'], '$path.track', questionTracks);
    label(map['evaluation'], '$path.evaluation', optional: true);
    final items = list(map['variants'], '$path.variants', max: 12);
    final seen = <String>{};
    for (var i = 0; i < items.length; i++) {
      final at = '$path.variants[$i]';
      final variant = object(
        items[i],
        at,
        required: const {'id', 'command', 'instruction'},
        allowed: const {'id', 'command', 'instruction', 'sometimes'},
      );
      if (variant == null) continue;
      unique(id(variant['id'], '$at.id'), seen, '$at.id');
      label(variant['command'], '$at.command');
      label(variant['instruction'], '$at.instruction');
      label(variant['sometimes'], '$at.sometimes', optional: true);
    }
    if (!core) return;
    if (map['track'] == null) {
      issue('$path.track', 'required', 'A core solution has a track');
    }
    if (map['evaluation'] == null) {
      issue(
        '$path.evaluation',
        'required',
        'A core solution has an evaluation',
      );
    }
    for (final key in const ['prerequisites', 'risks']) {
      if ((map[key] as List? ?? const []).isEmpty) {
        issue('$path.$key', 'required', 'A core solution names its $key');
      }
    }
  }

  /// The team's adaptations: each to a solution (and variants) that exist.
  void adaptations(Object? value) {
    final items = list(value, 'adaptations', max: 300);
    final seen = <String>{};
    for (var i = 0; i < items.length; i++) {
      final at = 'adaptations[$i]';
      final item = object(
        items[i],
        at,
        required: const {'id', 'instruction'},
        allowed: const {'id', 'instruction', 'variants'},
      );
      if (item == null) continue;
      final solution = id(item['id'], '$at.id');
      unique(solution, seen, '$at.id');
      if (solution != null && !responses.contains(solution)) {
        issue('$at.id', 'reference', 'No solution "$solution"');
      }
      label(item['instruction'], '$at.instruction');
      final variants = item['variants'];
      if (variants == null) continue;
      if (variants is! Map) {
        issue('$at.variants', 'type', 'Expected an object');
        continue;
      }
      for (final entry in variants.entries) {
        if (!(responseVariants[solution] ?? const {}).contains(entry.key)) {
          issue('$at.variants.${entry.key}', 'reference', 'No such variant');
        }
        label(entry.value, '$at.variants.${entry.key}');
      }
    }
  }

  /// In a core package every deepening question (beyond the ground
  /// structure) has at least one tactical link (§29).
  void coreBank(List<(String, Map<String, dynamic>)> questions) {
    if (!core) return;
    for (final (path, map) in questions) {
      final suggested = map['suggested'] == true;
      final linked = (map['links'] as List? ?? const []).isNotEmpty;
      if (!suggested && !linked && map['track'] != null) {
        issue('$path.links', 'required', 'A deepening question has a link');
      }
    }
  }
}
