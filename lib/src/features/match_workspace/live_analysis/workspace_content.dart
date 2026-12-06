/// Which content package a match is analysed with (Live Analysis 2.0,
/// step 1d), and whether the new workspace is on at all.
///
/// The match's active packages come from `api.get_analysis_content`; the
/// last answer is kept on the device, so the workspace opens offline. With
/// no package on the server, the bundled example package is used. Layering
/// global ← club ← team (§7) comes with import in step 4b: until then the
/// most specific valid package is used whole.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';

/// The new workspace replaces Analys in Live only in builds that ask for
/// it (`--dart-define=LIVE_ANALYSIS_2=true`) until phase 1 is verified
/// (docs/implementation/live-analysis-2.md §10).
const liveAnalysis2Enabled = bool.fromEnvironment('LIVE_ANALYSIS_2');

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
  for (final row in (rows ?? const []).reversed) {
    final content = row is Map ? _valid(row['content']) : null;
    if (content != null) return content;
  }
  final bundled = await (bundle ?? rootBundle).loadString(bundledContentAsset);
  return _valid(jsonDecode(bundled))!;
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
