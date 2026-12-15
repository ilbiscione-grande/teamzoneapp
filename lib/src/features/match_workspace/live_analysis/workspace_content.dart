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
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/match_content.dart';

export 'package:teamzone_app/src/features/match_workspace/live_analysis/match_content.dart'
    show MatchContentAnswer;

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

/// Reads what the server says a match is analysed with: its lock and its
/// packages (the locked ones, else the active ones), most general first.
abstract interface class LiveAnalysisContentSource {
  Future<MatchContentAnswer> answer(String eventId);
}

class SupabaseLiveAnalysisContentSource implements LiveAnalysisContentSource {
  const SupabaseLiveAnalysisContentSource(this._client);
  final SupabaseClient _client;

  @override
  Future<MatchContentAnswer> answer(String eventId) async =>
      MatchContentAnswer.fromJson(
        await _client
            .schema('api')
            .rpc<Object?>(
              'get_analysis_content',
              params: {'p_event_id': eventId},
            ),
      );
}

class _NoContentSource implements LiveAnalysisContentSource {
  const _NoContentSource();
  @override
  Future<MatchContentAnswer> answer(String eventId) async =>
      const MatchContentAnswer();
}

abstract final class LiveAnalysisContentFeature {
  static LiveAnalysisContentSource source = const _NoContentSource();

  static void configure(SupabaseClient client) =>
      source = SupabaseLiveAnalysisContentSource(client);
}

/// The package [eventId] is analysed with by the old method (`levels`):
/// [loadMatchContent] chooses it (D2: only packages of this method, the
/// match's lock first) and keeps it on the device (D3). The old workspace
/// always gets content: when its packages cannot be read it opens on the
/// bundled one, as before.
Future<AnalysisContent> loadLiveAnalysisContent(
  String eventId, {
  AnalysisLocalStore store = const SharedPreferencesAnalysisStore(),
  LiveAnalysisContentSource? source,
  AssetBundle? bundle,
}) async {
  final result = await loadMatchContent(
    eventId,
    method: 'levels',
    fetch: (source ?? LiveAnalysisContentFeature.source).answer,
    store: store,
    bundle: bundle,
  );
  return result.content ?? await loadBundledLiveAnalysisContent(bundle: bundle);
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
