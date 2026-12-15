/// Layering content packages (Live Analysis 2.0, step 4b, §7): global ←
/// club ← team. A later layer adds blocks, areas, questions, rules,
/// responses and principles, and replaces one with the same id – a new
/// priority, the team's own words, its own command. Pure: no I/O.
library;

import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';

/// The parts of a package that are lists of items with ids.
const _lists = [
  'blocks',
  'areas',
  'factors',
  'questions',
  'rules',
  'responses',
  'principles',
  'insights',
  'situations',
  'adaptations',
];

/// [over] laid on [base]: items with a new id are added, an item with an
/// id already there replaces it where it stands. The package is [over]'s.
Map<String, dynamic> mergeContentJson(
  Map<String, dynamic> base,
  Map<String, dynamic> over,
) {
  final merged = <String, dynamic>{
    'schema_version': over['schema_version'] ?? base['schema_version'],
    'package': over['package'],
  };
  final baseSettings = base['settings'] as Map? ?? const {};
  final overSettings = over['settings'] as Map? ?? const {};
  if (baseSettings.isNotEmpty || overSettings.isNotEmpty) {
    merged['settings'] = {
      ...baseSettings,
      ...overSettings,
      if (baseSettings['suggestions_per_block'] is Map ||
          overSettings['suggestions_per_block'] is Map)
        'suggestions_per_block': {
          ...?baseSettings['suggestions_per_block'] as Map?,
          ...?overSettings['suggestions_per_block'] as Map?,
        },
    };
  }
  for (final name in _lists) {
    final items = <Object?>[...?base[name] as List?];
    final at = <Object?, int>{
      for (var i = 0; i < items.length; i++)
        if (items[i] is Map) (items[i] as Map)['id']: i,
    };
    for (final item in over[name] as List? ?? const []) {
      final id = item is Map ? item['id'] : null;
      final index = at[id];
      if (index != null) {
        items[index] = item;
      } else {
        at[id] = items.length;
        items.add(item);
      }
    }
    if (items.isNotEmpty) merged[name] = items;
  }
  return merged;
}

/// One layer taken or passed over.
class ContentLayerResult {
  const ContentLayerResult(this.json, this.issues);

  /// The layer's own JSON.
  final Map<String, dynamic> json;

  /// Empty when it was taken.
  final List<ContentIssue> issues;
}

/// The content from [layers], most general first, on top of [base] (the
/// bundled package when no global layer is there). A layer that would
/// break the content is passed over and reported, so one bad package
/// never stops a match.
({
  AnalysisContent content,
  Map<String, dynamic> json,
  List<ContentLayerResult> layers,
})
layerContent(Map<String, dynamic> base, List<Map<String, dynamic>> layers) {
  var merged = base;
  var content = validateContent(base).content!;
  final results = <ContentLayerResult>[];
  for (final layer in layers) {
    final candidate = mergeContentJson(merged, layer);
    final validation = validateContent(candidate);
    results.add(ContentLayerResult(layer, validation.issues));
    if (validation.content == null) {
      AppErrors.caught(
        'live_analysis_content.layer',
        StateError(
          '${(layer['package'] as Map?)?['key']}: '
          '${validation.issues.take(3).join('; ')}',
        ),
      );
      continue;
    }
    merged = candidate;
    content = validation.content!;
  }
  return (content: content, json: merged, layers: results);
}
