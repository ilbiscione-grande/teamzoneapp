/// The team's (or club's) own solutions in its content package (own
/// solutions, step E1): add, rewrite, take back, hide and show again. Each
/// change gives the package a new version; the import that exists (step
/// 4b) saves it. Pure: no I/O.
library;

import 'dart:convert';

/// Where a solution in the list comes from.
enum SolutionOrigin {
  /// TeamZone's (the global package).
  teamzone,

  /// The club's, under a team.
  club,

  /// Made at this level.
  own,

  /// One from below, rewritten at this level (same id).
  rewritten,

  /// One from below, hidden at this level.
  hidden,
}

/// A solution as the list shows it: its package item and where it is from.
class LayeredSolution {
  const LayeredSolution(this.json, this.origin, {this.below});

  /// As it is used (this level's item if there is one).
  final Map<String, dynamic> json;
  final SolutionOrigin origin;

  /// The item from the level below, for a rewritten or hidden one.
  final Map<String, dynamic>? below;

  String get id => '${json['id']}';
}

/// The solutions in use: [layers] are the packages under this level, most
/// general first, with their scope; [own] is this level's package (null
/// when it has none).
List<LayeredSolution> layeredSolutions(
  List<({String scope, Map<String, dynamic> json})> layers,
  Map<String, dynamic>? own,
) {
  final below = <String, ({Map<String, dynamic> json, String scope})>{};
  for (final layer in layers) {
    for (final item in _responses(layer.json)) {
      below['${item['id']}'] = (json: item, scope: layer.scope);
    }
  }
  final mine = {for (final item in _responses(own)) '${item['id']}': item};
  return [
    for (final entry in below.entries)
      if (mine[entry.key] case final item?)
        LayeredSolution(
          item,
          item['hidden'] == true
              ? SolutionOrigin.hidden
              : SolutionOrigin.rewritten,
          below: entry.value.json,
        )
      else
        LayeredSolution(
          entry.value.json,
          entry.value.scope == 'club'
              ? SolutionOrigin.club
              : SolutionOrigin.teamzone,
        ),
    for (final item in mine.values)
      if (!below.containsKey('${item['id']}'))
        LayeredSolution(item, SolutionOrigin.own),
  ];
}

/// A new package at [scope] with no content yet but solutions to come.
Map<String, dynamic> newOwnPackage({
  required String scope,
  required String key,
  required String title,
  String extends_ = 'teamzone.example',
}) => {
  'schema_version': 1,
  'package': {
    'key': key,
    'version': '1.0.0',
    'scope': scope,
    'title': {'sv': title, 'en': title},
    'extends': [extends_],
  },
  'responses': <Object?>[],
};

/// [version] with its patch number raised: 1.2.3 → 1.2.4.
String nextPatchVersion(String version) {
  final parts = version.split('.');
  if (parts.length != 3 || parts.any((p) => int.tryParse(p) == null)) {
    return '1.0.0';
  }
  return '${parts[0]}.${parts[1]}.${int.parse(parts[2]) + 1}';
}

/// [own] with [solution] added, or put in place of the one with its id.
/// The version is raised unless the package is new ([raise] false).
Map<String, dynamic> putSolution(
  Map<String, dynamic> own,
  Map<String, dynamic> solution, {
  bool raise = true,
}) {
  final next = _copy(own, raise: raise);
  final items = next['responses'] as List;
  final at = items.indexWhere((item) => item['id'] == solution['id']);
  if (at < 0) {
    items.add(solution);
  } else {
    items[at] = solution;
  }
  return next;
}

/// [own] without the solution [id]: an own one is gone, a rewritten or
/// hidden one is the level below's again.
Map<String, dynamic> removeSolution(Map<String, dynamic> own, String id) {
  final next = _copy(own);
  (next['responses'] as List).removeWhere((item) => item['id'] == id);
  return next;
}

/// [own] with [below] (a solution from the level below) hidden.
Map<String, dynamic> hideSolution(
  Map<String, dynamic> own,
  Map<String, dynamic> below, {
  bool raise = true,
}) {
  final mine = _responses(own).where((item) => item['id'] == below['id']);
  final item = Map<String, dynamic>.from(mine.firstOrNull ?? below)
    ..['hidden'] = true;
  return putSolution(own, item, raise: raise);
}

/// [own] with the solution [id] shown again: a plain hide is taken away,
/// a rewritten one keeps its rewrite.
Map<String, dynamic> showSolution(
  Map<String, dynamic> own,
  String id, {
  Map<String, dynamic>? below,
}) {
  final item = _responses(own).where((item) => item['id'] == id).firstOrNull;
  if (item == null) return own;
  final shown = Map<String, dynamic>.from(item)..remove('hidden');
  if (below != null && jsonEncode(shown) == jsonEncode(below)) {
    return removeSolution(own, id);
  }
  return putSolution(own, shown);
}

List<Map<String, dynamic>> _responses(Map<String, dynamic>? package) => [
  for (final item in package?['responses'] as List? ?? const [])
    if (item is Map) Map<String, dynamic>.from(item),
];

/// A deep copy of [package] (so the one shown is never changed), with
/// its version raised.
Map<String, dynamic> _copy(Map<String, dynamic> package, {bool raise = true}) {
  final copy = Map<String, dynamic>.from(
    jsonDecode(jsonEncode(package)) as Map,
  );
  copy['responses'] ??= <Object?>[];
  if (raise) {
    final head = Map<String, dynamic>.from(copy['package'] as Map);
    head['version'] = nextPatchVersion('${head['version']}');
    copy['package'] = head;
  }
  return copy;
}
