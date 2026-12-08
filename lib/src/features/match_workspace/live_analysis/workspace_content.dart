/// Which content package a match is analysed with (Live Analysis 2.0,
/// step 1d), and whether the new workspace is on at all.
///
/// The match's active packages come from `api.get_analysis_content`; the
/// last answer is kept on the device, so the workspace opens offline. With
/// no global package on the server, the bundled example package is the
/// base; the club's and the team's packages are laid on it (§7, step 4b,
/// `content_merge.dart`).
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';

/// The new workspace is Analys in Live (step 1e) in every build but
/// production, which keeps the old one until the new is approved for it
/// (docs/implementation/live-analysis-2.md §10). `LIVE_ANALYSIS_2` can
/// still turn it on or off in any build. Tests of the old Analys turn it
/// off (it goes with the old code in step 4d).
abstract final class LiveAnalysis2 {
  static bool enabled = const bool.fromEnvironment(
    'LIVE_ANALYSIS_2',
    defaultValue: String.fromEnvironment('TEAMZONE_ENV') != 'production',
  );
}

/// The package shipped with the app.
const bundledContentAsset = 'assets/live_analysis/teamzone_example.json';

/// Reads a match's active packages, most general first.
abstract interface class LiveAnalysisContentSource {
  Future<List<Map<String, dynamic>>> packages(String eventId);
}

class SupabaseLiveAnalysisContentSource implements LiveAnalysisContentSource {
  const SupabaseLiveAnalysisContentSource(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> packages(String eventId) async {
    final value = await _client
        .schema('api')
        .rpc<Object?>('get_analysis_content', params: {'p_event_id': eventId});
    final packages = value is Map ? value['packages'] : null;
    return [
      for (final row in packages is List ? packages : const [])
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }
}

class _NoContentSource implements LiveAnalysisContentSource {
  const _NoContentSource();
  @override
  Future<List<Map<String, dynamic>>> packages(String eventId) async => const [];
}

abstract final class LiveAnalysisContentFeature {
  static LiveAnalysisContentSource source = const _NoContentSource();

  static void configure(SupabaseClient client) =>
      source = SupabaseLiveAnalysisContentSource(client);
}

/// The package [eventId] is analysed with: the server's (or what the
/// device kept of it in [store]), else the bundled one. Never throws for a
/// bad package: it is skipped and reported.
Future<AnalysisContent> loadLiveAnalysisContent(
  String eventId, {
  AnalysisLocalStore store = const SharedPreferencesAnalysisStore(),
  LiveAnalysisContentSource? source,
  AssetBundle? bundle,
}) async {
  final key = 'content.$eventId';
  List<Object?>? rows;
  try {
    rows = await (source ?? LiveAnalysisContentFeature.source).packages(
      eventId,
    );
    await store.write(key, jsonEncode(rows));
  } catch (error) {
    AppErrors.caught('live_analysis_content.fetch', error);
    try {
      final text = await store.read(key);
      rows = text == null ? null : jsonDecode(text) as List<Object?>;
    } catch (error) {
      AppErrors.caught('live_analysis_content.recall', error);
    }
  }
  final layers = [
    for (final row in rows ?? const [])
      if (row is Map && row['content'] is Map)
        (
          scope: row['scope'],
          json: Map<String, dynamic>.from(row['content'] as Map),
        ),
  ];
  // The base: the server's global package, else the bundled one.
  final globalIndex = layers.indexWhere(
    (layer) =>
        layer.scope == 'global' && validateContent(layer.json).content != null,
  );
  final base = globalIndex >= 0
      ? layers[globalIndex].json
      : await bundledContentJson(bundle: bundle);
  return layerContent(base, [
    for (final layer in layers)
      if (layer.scope != 'global') layer.json,
  ]).content;
}

/// The bundled package's JSON (the base when the server has no global
/// package).
Future<Map<String, dynamic>> bundledContentJson({AssetBundle? bundle}) async =>
    jsonDecode(await _bundledText(bundle)) as Map<String, dynamic>;

/// The package's text, decoded here: `loadString` hands files over 50 kB
/// to another isolate, which a widget test's clock never waits for (the
/// package passed 50 kB with 0.4.0). Decoding ~100 kB takes well under a
/// millisecond.
Future<String> _bundledText(AssetBundle? bundle) async {
  final data = await (bundle ?? rootBundle).load(bundledContentAsset);
  return utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}

/// The package that comes with the app (names and labels where no match
/// is at hand, e.g. the experience view).
Future<AnalysisContent> loadBundledLiveAnalysisContent({
  AssetBundle? bundle,
}) async {
  return _valid(jsonDecode(await _bundledText(bundle)))!;
}

AnalysisContent? _valid(Object? json) {
  final validation = validateContent(json);
  if (validation.content == null) {
    AppErrors.caught(
      'live_analysis_content.invalid',
      StateError(validation.issues.take(3).join('; ')),
    );
  }
  return validation.content;
}
