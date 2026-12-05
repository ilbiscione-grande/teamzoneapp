/// The last answers to the reads the app needs to start and to run a match,
/// kept on this device so that it starts without a network too (live
/// analysis, "start offline"). Only reads (`get_*`, `list_*`) are kept, per
/// signed-in user, and an answer kept is used only when the server cannot be
/// reached: any answer from the server wins, and every other error is passed
/// on as it was. Signing out clears it all.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';

/// Where the answers are kept.
abstract interface class OfflineReadStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);

  /// Every key kept, to remove the oldest.
  Future<List<String>> keys();
  Future<void> remove(String key);
}

class SharedPreferencesOfflineReadStore implements OfflineReadStore {
  const SharedPreferencesOfflineReadStore();
  static const _prefix = 'teamzone.offline_read.';

  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString('$_prefix$key');

  @override
  Future<void> write(String key, String value) async {
    await (await SharedPreferences.getInstance()).setString(
      '$_prefix$key',
      value,
    );
  }

  @override
  Future<List<String>> keys() async => [
    for (final key in (await SharedPreferences.getInstance()).getKeys())
      if (key.startsWith(_prefix)) key.substring(_prefix.length),
  ];

  @override
  Future<void> remove(String key) async {
    await (await SharedPreferences.getInstance()).remove('$_prefix$key');
  }
}

class MemoryOfflineReadStore implements OfflineReadStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<List<String>> keys() async => values.keys.toList();
  @override
  Future<void> remove(String key) async => values.remove(key);
}

class OfflineReads {
  OfflineReads({
    required this.userId,
    this.store = const SharedPreferencesOfflineReadStore(),
    this.timeout = const Duration(seconds: 10),
    this.maxEntries = 120,
    this.maxBytes = 512 * 1024,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The one the app uses; none (every read goes to the server only) until
  /// the app sets it up, and on the web, where a page does not start
  /// offline anyway.
  static OfflineReads? instance;

  /// Whether what is shown now comes from this device: true after an
  /// answer kept was used, false again as soon as the server answers.
  static final showingKept = ValueNotifier<bool>(false);

  /// The signed-in user, so that one user never sees another's answers.
  final String? Function() userId;
  final OfflineReadStore store;

  /// How long to wait for the server before using what is kept.
  final Duration timeout;
  final int maxEntries, maxBytes;
  final DateTime Function() _now;

  /// Whether [error] means the server could not be reached. By type
  /// where it can be told (a timeout), else by what the error says: on a
  /// phone a lost connection is http's private _ClientSocketException,
  /// which only says so in its text.
  static bool isOffline(Object error) {
    if (AppErrors.isExpected(error)) return true;
    final text = error.toString().toLowerCase();
    return const [
      'socketexception',
      'clientexception',
      'failed host lookup',
      'network is unreachable',
      'connection refused',
      'connection reset',
      'connection closed',
      'connection timed out',
      'handshakeexception',
      'authretryablefetchexception',
      'xmlhttprequest error',
      'failed to fetch',
    ].any(text.contains);
  }

  /// Only reads are kept.
  static bool keeps(String name) =>
      name.startsWith('get_') || name.startsWith('list_');

  /// [fetch]'s answer, kept for later; when the server cannot be reached,
  /// the answer kept for the same user, read and parameters.
  Future<Object?> read(
    String name,
    Map<String, Object?> params,
    Future<Object?> Function() fetch,
  ) async {
    final user = userId();
    if (user == null || !keeps(name)) return fetch();
    final key = _key(user, name, params);
    final Object? value;
    try {
      value = await fetch().timeout(timeout);
    } catch (error) {
      if (!isOffline(error)) rethrow;
      final kept = await _kept(key);
      if (kept == null) rethrow;
      showingKept.value = true;
      return kept.$1;
    }
    showingKept.value = false;
    await _keep(key, value);
    return value;
  }

  /// Removes everything kept (signing out).
  Future<void> clear() async {
    for (final key in await store.keys()) {
      await store.remove(key);
    }
    showingKept.value = false;
  }

  static String _key(String user, String name, Map<String, Object?> params) {
    final sorted = Map.fromEntries(
      params.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    return sha256
        .convert(utf8.encode('$user|$name|${jsonEncode(sorted)}'))
        .toString();
  }

  Future<(Object?,)?> _kept(String key) async {
    try {
      final raw = await store.read(key);
      if (raw == null) return null;
      final entry = jsonDecode(raw);
      return entry is Map<String, dynamic> && entry.containsKey('v')
          ? (entry['v'],)
          : null;
    } catch (error) {
      AppErrors.caught('offline_reads.read', error);
      return null;
    }
  }

  Future<void> _keep(String key, Object? value) async {
    try {
      final raw = jsonEncode({'t': _now().millisecondsSinceEpoch, 'v': value});
      if (raw.length > maxBytes) return;
      await store.write(key, raw);
      await _trim();
    } catch (error) {
      AppErrors.caught('offline_reads.keep', error);
    }
  }

  /// Keeps at most [maxEntries], the most recently answered. Trims to
  /// five sixths of it, so the trimming (which reads them all) is rare.
  Future<void> _trim() async {
    final keys = await store.keys();
    if (keys.length <= maxEntries) return;
    final at = <String, int>{};
    for (final key in keys) {
      final raw = await store.read(key);
      final entry = raw == null ? null : jsonDecode(raw);
      at[key] = entry is Map && entry['t'] is int ? entry['t'] as int : 0;
    }
    final oldest = keys.toList()..sort((a, b) => at[a]!.compareTo(at[b]!));
    final keep = maxEntries * 5 ~/ 6;
    for (final key in oldest.take(keys.length - keep)) {
      await store.remove(key);
    }
  }
}

/// `client.schema('api').rpc(name)`, with its answer kept for offline use
/// when [name] is a read and the app keeps answers.
Future<Object?> rememberedRpc(
  SupabaseClient client,
  String name, {
  Map<String, Object?>? params,
}) {
  Future<Object?> fetch() =>
      client.schema('api').rpc<Object?>(name, params: params);
  final reads = OfflineReads.instance;
  return reads == null ? fetch() : reads.read(name, params ?? const {}, fetch);
}
