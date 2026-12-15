/// Which content a match is analysed with, chosen by its method and lock
/// (tactical core D2–D3, docs/implementation/live-analysis-tactical-core-t22.md
/// §7, approved 2026-12-15).
///
/// * **Locked** (`get_analysis_content` names `locked`): the match always
///   uses exactly the packages it is locked to, whatever its method or
///   whatever has been imported since. If this build cannot rebuild that
///   content to the same key, the match is [MatchContentStatus.incompatible]
///   – never read with other content.
/// * **Not locked**: the global package of the asked method (its
///   `settings.method`), and the club's and team's packages that extend it.
///   Packages of another method are left out, so old and new analyses never
///   mix. Without a global package of the method on the server, the one
///   bundled for that method is the base.
/// * **Compatibility**: a package needs a schema this build reads, a method
///   it knows, an engine version ([supportedEngines]) it runs, and must
///   pass its validation. For the tactical core a package that fails is
///   refused, never passed over for another.
/// * **Cache (D3)**: a content that was built is kept per content key, and
///   the server's answer per match. A failed fetch never writes over them.
///   Offline, a locked match opens with exactly its locked content; with
///   none kept, the tactical core opens on the bundled package marked
///   [MatchContentStatus.unconfirmed] – what is registered names that
///   content, and a server lock on another parks it (T2.1 §20) rather
///   than losing it.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_core.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';

/// The bundled package per method: the base when the server has none.
const bundledContentAssets = {
  'levels': 'assets/live_analysis/teamzone_example.json',
  'core': 'assets/live_analysis/teamzone_core.json',
};

/// What `api.get_analysis_content` answers for a match.
class MatchContentAnswer {
  const MatchContentAnswer({this.locked, this.packages = const []});

  factory MatchContentAnswer.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    final rows = map['packages'];
    return MatchContentAnswer(
      locked: map['locked'] as String?,
      packages: [
        for (final row in rows is List ? rows : const [])
          if (row is Map) Map<String, dynamic>.from(row),
      ],
    );
  }

  /// The content key the match is locked to; null before its first item.
  final String? locked;

  /// The locked packages once locked, else the active ones, general first.
  final List<Map<String, dynamic>> packages;

  Map<String, Object?> toJson() => {'locked': locked, 'packages': packages};
}

enum MatchContentStatus {
  /// Built from the server's answer, or from what the device kept of it.
  ready,

  /// The bundled package, not confirmed by the server: offline with
  /// nothing kept. Registrations are kept if the match is locked to other
  /// content.
  unconfirmed,

  /// This build cannot read the match's content: nothing to analyse with,
  /// and nothing else is used in its place.
  incompatible,

  /// No content at all (an unknown method, offline with nothing kept).
  unavailable,
}

class MatchContent {
  const MatchContent({
    required this.status,
    this.content,
    this.json,
    this.method,
    this.locked,
    this.fromCache = false,
    this.problem,
  });

  final MatchContentStatus status;

  /// The content to analyse with; null when [incompatible] or
  /// [unavailable].
  final AnalysisContent? content;

  /// The JSON [content] was built from (kept per key, D3).
  final Map<String, dynamic>? json;

  /// The analysis method the content was chosen for.
  final String? method;

  /// The match's lock, when known.
  final String? locked;

  /// Read from the device, not from the server just now.
  final bool fromCache;

  /// Why it is not [MatchContentStatus.ready]: a short code for the view
  /// and the log (`schema`, `method`, `engine`, `invalid`, `layer`,
  /// `lock_mismatch`, `offline`).
  final String? problem;

  bool get usable =>
      status == MatchContentStatus.ready ||
      status == MatchContentStatus.unconfirmed;

  @override
  String toString() =>
      'MatchContent(${status.name}, ${content?.versionKey}, '
      'locked: $locked${fromCache ? ', cache' : ''}'
      '${problem == null ? '' : ', $problem'})';
}

/// Reads [eventId]'s content for [method] (`levels` or `core`).
Future<MatchContent> loadMatchContent(
  String eventId, {
  required String method,
  required Future<MatchContentAnswer> Function(String eventId) fetch,
  AnalysisLocalStore store = const SharedPreferencesAnalysisStore(),
  AssetBundle? bundle,
}) async {
  final eventKey = 'content.$eventId';
  MatchContentAnswer? answer;
  try {
    answer = await fetch(eventId);
  } catch (error) {
    AppErrors.caught('live_analysis_content.fetch', error);
  }

  if (answer != null) {
    final built = await _build(answer, method, bundle);
    if (built.status == MatchContentStatus.ready) {
      // Only a content that works is kept: a failed or refused answer
      // never writes over what the device has.
      await _keep(store, eventKey, answer, built);
    }
    return built;
  }

  // Offline: what the device kept of this match.
  final kept = await _recall(store, eventKey);
  if (kept != null) {
    final locked = kept.locked;
    if (locked != null) {
      final byKey = await _recallContent(store, locked);
      if (byKey != null) {
        return MatchContent(
          status: MatchContentStatus.ready,
          content: byKey,
          method: byKey.method,
          locked: locked,
          fromCache: true,
        );
      }
    }
    final built = await _build(kept, method, bundle);
    return MatchContent(
      status: built.status,
      content: built.content,
      method: built.method,
      locked: built.locked,
      fromCache: true,
      problem: built.problem,
    );
  }

  // Nothing kept: the bundled package, unconfirmed.
  final base = await _bundled(method, bundle);
  if (base == null) {
    return MatchContent(
      status: MatchContentStatus.unavailable,
      method: method,
      problem: 'offline',
    );
  }
  return MatchContent(
    status: method == 'levels'
        ? MatchContentStatus.ready
        : MatchContentStatus.unconfirmed,
    content: base,
    method: method,
    fromCache: false,
    problem: method == 'levels' ? null : 'offline',
  );
}

/// The method a raw package is for (`levels` when it does not say).
String packageMethod(Map<String, dynamic> json) =>
    (json['settings'] as Map?)?['method'] as String? ?? 'levels';

String? _packageKey(Map<String, dynamic> json) =>
    (json['package'] as Map?)?['key'] as String?;

List<String> _extends(Map<String, dynamic> json) => [
  for (final key in ((json['package'] as Map?)?['extends'] as List?) ?? [])
    if (key is String) key,
];

/// Why this build cannot read [json] as a [method] package, or null.
String? _incompatibility(Map<String, dynamic> json, String method) {
  if (!supportedSchemas.contains(json['schema_version'])) return 'schema';
  if (!supportedEngines.containsKey(method)) return 'method';
  final engine = (json['settings'] as Map?)?['engine'];
  if (engine is int && engine > supportedEngines[method]!) return 'engine';
  return null;
}

Future<MatchContent> _build(
  MatchContentAnswer answer,
  String asked,
  AssetBundle? bundle,
) async {
  final rows = [
    for (final row in answer.packages)
      if (row['content'] is Map)
        (
          scope: row['scope'] as String?,
          json: Map<String, dynamic>.from(row['content'] as Map),
        ),
  ];
  final globals = [
    for (final row in rows)
      if (row.scope == 'global') row.json,
  ];

  // A locked match: its own packages decide the method.
  final locked = answer.locked;
  final method = locked != null && globals.isNotEmpty
      ? packageMethod(globals.first)
      : locked != null
      ? _methodOfKey(locked, rows.map((r) => r.json))
      : asked;
  if (!supportedEngines.containsKey(method)) {
    return MatchContent(
      status: MatchContentStatus.incompatible,
      method: method,
      locked: locked,
      problem: 'method',
    );
  }

  // The base: the server's global package of the method, else the bundled.
  final ofMethod = [
    for (final json in globals)
      if (packageMethod(json) == method) json,
  ];
  Map<String, dynamic>? baseJson;
  if (ofMethod.isNotEmpty) {
    baseJson = ofMethod.first;
    final problem =
        _incompatibility(baseJson, method) ??
        (validateContent(baseJson).content == null ? 'invalid' : null);
    if (problem != null) {
      AppErrors.caught(
        'live_analysis_content.incompatible',
        StateError('${_packageKey(baseJson)}: $problem'),
      );
      return MatchContent(
        status: MatchContentStatus.incompatible,
        method: method,
        locked: locked,
        problem: problem,
      );
    }
  } else {
    baseJson = await _bundledJson(method, bundle);
  }
  final baseKey = _packageKey(baseJson);

  // The layers that extend this base: never another method's.
  final coreKeys = {
    'teamzone.core',
    for (final json in globals)
      if (packageMethod(json) == 'core') ?_packageKey(json),
  };
  final layers = <Map<String, dynamic>>[];
  for (final row in rows) {
    if (row.scope == 'global') continue;
    final ext = _extends(row.json);
    // The core takes only what extends its base; the old method all but
    // what extends a core package (its layers predate `extends` checks).
    final fits = method == 'levels'
        ? !ext.any(coreKeys.contains)
        : ext.contains(baseKey);
    if (!fits) continue;
    final problem = _incompatibility(row.json, method);
    if (problem != null) {
      return MatchContent(
        status: MatchContentStatus.incompatible,
        method: method,
        locked: locked,
        problem: problem,
      );
    }
    layers.add(row.json);
  }
  final layered = layerContent(baseJson, layers);
  // The tactical core takes every layer or none: a passed-over team
  // package would be other content under the same match.
  final passedOver = layered.layers.any((l) => l.issues.isNotEmpty);
  if (method != 'levels' && passedOver) {
    return MatchContent(
      status: MatchContentStatus.incompatible,
      method: method,
      locked: locked,
      problem: 'layer',
    );
  }
  final content = layered.content;
  if (locked != null && content.versionKey != locked) {
    // This build builds other content from the locked packages.
    AppErrors.caught(
      'live_analysis_content.lock_mismatch',
      StateError('${content.versionKey} ≠ $locked'),
    );
    return MatchContent(
      status: MatchContentStatus.incompatible,
      method: method,
      locked: locked,
      problem: 'lock_mismatch',
    );
  }
  return MatchContent(
    status: MatchContentStatus.ready,
    content: content,
    json: layered.json,
    method: method,
    locked: locked,
  );
}

/// A lock without a global package (bundled base): the method of the
/// package whose key the lock names, else of its base.
String _methodOfKey(String locked, Iterable<Map<String, dynamic>> rows) {
  final key = locked.split('@').first;
  for (final json in rows) {
    if (_packageKey(json) == key) {
      final ext = _extends(json);
      if (ext.contains('teamzone.core')) return 'core';
      return packageMethod(json);
    }
  }
  return key == 'teamzone.core' ? 'core' : 'levels';
}

Future<void> _keep(
  AnalysisLocalStore store,
  String eventKey,
  MatchContentAnswer answer,
  MatchContent built,
) async {
  final content = built.content!;
  try {
    await store.write(eventKey, jsonEncode(answer.toJson()));
    await store.write(
      'content.key.${content.versionKey}',
      jsonEncode(built.json),
    );
  } catch (error) {
    AppErrors.caught('live_analysis_content.keep', error);
  }
}

Future<MatchContentAnswer?> _recall(
  AnalysisLocalStore store,
  String eventKey,
) async {
  try {
    final text = await store.read(eventKey);
    if (text == null) return null;
    final json = jsonDecode(text);
    // Before D3 the device kept only the list of packages.
    return json is List
        ? MatchContentAnswer.fromJson({'packages': json})
        : MatchContentAnswer.fromJson(json);
  } catch (error) {
    AppErrors.caught('live_analysis_content.recall', error);
    return null;
  }
}

Future<AnalysisContent?> _recallContent(
  AnalysisLocalStore store,
  String key,
) async {
  try {
    final text = await store.read('content.key.$key');
    if (text == null) return null;
    final content = validateContent(jsonDecode(text)).content;
    // Kept under its key: anything else is not this content.
    return content?.versionKey == key ? content : null;
  } catch (error) {
    AppErrors.caught('live_analysis_content.recall', error);
    return null;
  }
}

Future<Map<String, dynamic>> _bundledJson(
  String method,
  AssetBundle? bundle,
) async {
  final data = await (bundle ?? rootBundle).load(bundledContentAssets[method]!);
  return jsonDecode(
        utf8.decode(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      )
      as Map<String, dynamic>;
}

Future<AnalysisContent?> _bundled(String method, AssetBundle? bundle) async {
  if (!bundledContentAssets.containsKey(method)) return null;
  try {
    return validateContent(await _bundledJson(method, bundle)).content;
  } catch (error) {
    AppErrors.caught('live_analysis_content.bundled', error);
    return null;
  }
}
