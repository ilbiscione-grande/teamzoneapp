/// The team's content packages on the server (Live Analysis 2.0, step 4b):
/// list, import, export and retire, through `api.*_analysis_content`.
library;

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_merge.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_validate.dart';

/// One package as the list shows it.
class ContentPackageRow {
  const ContentPackageRow({
    required this.id,
    required this.scope,
    required this.key,
    required this.version,
    required this.status,
    required this.title,
    this.importedAt,
    this.importedBy,
  });

  factory ContentPackageRow.fromJson(Map<String, dynamic> json) =>
      ContentPackageRow(
        id: '${json['id']}',
        scope: '${json['scope']}',
        key: '${json['key']}',
        version: '${json['version']}',
        status: '${json['status']}',
        title: json['title'] is Map
            ? ContentLabel.fromJson(json['title'])
            : ContentLabel('${json['key']}', '${json['key']}'),
        importedAt: DateTime.tryParse('${json['imported_at']}')?.toLocal(),
        importedBy: json['imported_by'] as String?,
      );

  final String id, scope, key, version, status;
  final ContentLabel title;
  final DateTime? importedAt;
  final String? importedBy;

  bool get active => status == 'active';
}

/// What a team sees: its packages and where it may import.
class ContentLibrary {
  const ContentLibrary(this.packages, this.mayImport);

  factory ContentLibrary.fromJson(Map<String, dynamic> json) {
    final may = json['may_import'] as Map? ?? const {};
    return ContentLibrary(
      [
        for (final row in json['packages'] as List? ?? const [])
          if (row is Map) ContentPackageRow.fromJson(Map.from(row)),
      ],
      {
        for (final entry in may.entries)
          if (entry.value == true) '${entry.key}',
      },
    );
  }

  final List<ContentPackageRow> packages;

  /// The scopes (global, club, team) the user may import at.
  final Set<String> mayImport;

  List<ContentPackageRow> activeAt(String scope) => [
    for (final row in packages)
      if (row.scope == scope && row.active) row,
  ];
}

/// The server said no, with its reasons ([detail]).
class ContentImportRejected implements Exception {
  const ContentImportRejected(this.reason, [this.detail]);
  final String reason;
  final String? detail;

  @override
  String toString() => 'ContentImportRejected($reason, $detail)';
}

abstract interface class ContentLibrarySource {
  Future<ContentLibrary> list(String teamId);
  Future<Map<String, dynamic>> export(String packageId, String teamId);
  Future<Map<String, dynamic>> import(
    String scope,
    String? teamId,
    Map<String, dynamic> content,
  );
  Future<void> retire(String packageId);
}

class SupabaseContentLibrarySource implements ContentLibrarySource {
  const SupabaseContentLibrarySource(this._client);
  final SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, Object?> params) async {
    try {
      return await _client.schema('api').rpc<Object?>(name, params: params);
    } on PostgrestException catch (error) {
      if (isServerAnswer(error)) {
        throw ContentImportRejected(error.message, error.details?.toString());
      }
      rethrow;
    }
  }

  Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  @override
  Future<ContentLibrary> list(String teamId) async => ContentLibrary.fromJson(
    _map(await _rpc('list_analysis_content', {'p_team_id': teamId})),
  );

  @override
  Future<Map<String, dynamic>> export(String packageId, String teamId) async =>
      _map(
        await _rpc('export_analysis_content', {
          'p_package_id': packageId,
          'p_team_id': teamId,
        }),
      );

  @override
  Future<Map<String, dynamic>> import(
    String scope,
    String? teamId,
    Map<String, dynamic> content,
  ) async => _map(
    await _rpc('import_analysis_content', {
      'p_scope': scope,
      'p_team_id': teamId,
      'p_content': content,
    }),
  );

  @override
  Future<void> retire(String packageId) =>
      _rpc('retire_analysis_content', {'p_package_id': packageId});
}

class _NoLibrarySource implements ContentLibrarySource {
  const _NoLibrarySource();
  Never _offline() => throw StateError('no backend');
  @override
  Future<ContentLibrary> list(String teamId) async => _offline();
  @override
  Future<Map<String, dynamic>> export(String packageId, String teamId) async =>
      _offline();
  @override
  Future<Map<String, dynamic>> import(
    String scope,
    String? teamId,
    Map<String, dynamic> content,
  ) async => _offline();
  @override
  Future<void> retire(String packageId) async => _offline();
}

abstract final class ContentLibraryFeature {
  static ContentLibrarySource source = const _NoLibrarySource();

  static void configure(SupabaseClient client) =>
      source = SupabaseContentLibrarySource(client);
}

/// A file about to be imported, checked as the server will use it.
class ContentImportCheck {
  const ContentImportCheck({this.json, this.issues = const [], this.content});

  /// The file's package, when it could be read.
  final Map<String, dynamic>? json;

  /// What is wrong; empty when it can be imported.
  final List<ContentIssue> issues;

  /// The content the team's matches would run on with it.
  final AnalysisContent? content;

  bool get ok => issues.isEmpty && json != null && content != null;
}

/// Checks [text] (a file) for [scope]: valid JSON, the right level, and
/// valid laid on [base] and [below] (the active packages under it, most
/// general first).
ContentImportCheck checkContentImport(
  String text, {
  required String scope,
  required Map<String, dynamic> base,
  List<Map<String, dynamic>> below = const [],
}) {
  if (text.length > maxContentLength) {
    return const ContentImportCheck(
      issues: [
        ContentIssue('', 'too_large', 'The package is larger than 2 MB'),
      ],
    );
  }
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (error) {
    return ContentImportCheck(
      issues: [ContentIssue('', 'json', 'Not JSON: ${error.message}')],
    );
  }
  if (decoded is! Map) {
    return const ContentImportCheck(
      issues: [ContentIssue('', 'type', 'A package is a JSON object')],
    );
  }
  final json = Map<String, dynamic>.from(decoded);
  final timeBlocks = timeBlockConditions(json);
  if (timeBlocks.isNotEmpty) return ContentImportCheck(issues: timeBlocks);
  final package = json['package'];
  final fileScope = package is Map ? package['scope'] : null;
  if (fileScope != scope) {
    return ContentImportCheck(
      json: json,
      issues: [
        ContentIssue(
          'package.scope',
          'scope',
          'The package is for "$fileScope", not "$scope"',
        ),
      ],
    );
  }
  // A global package is the base itself; the others are laid on it.
  if (scope == 'global') {
    final validation = validateContent(json);
    return ContentImportCheck(
      json: json,
      issues: validation.issues,
      content: validation.content,
    );
  }
  final layered = layerContent(base, [...below, json]);
  final own = layered.layers.last;
  return ContentImportCheck(
    json: json,
    issues: own.issues,
    content: own.issues.isEmpty ? layered.content : null,
  );
}
