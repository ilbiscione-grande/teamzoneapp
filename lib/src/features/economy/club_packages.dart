/// The club's paid packages, as the menu needs them. Styrelse & ekonomi
/// (entitlement module.economy) holds Ekonomi, Reseersättning and Kontrakt.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

/// The club's access to a package.
enum PackageAccess {
  write,

  /// The package has ended: read, not change.
  readOnly,
  none;

  static PackageAccess parse(Object? value) => switch (value) {
    'write' => PackageAccess.write,
    'read_only' => PackageAccess.readOnly,
    _ => PackageAccess.none,
  };

  bool get visible => this != PackageAccess.none;
}

abstract final class ClubPackages {
  /// Reads the club's access to Styrelse & ekonomi; null when Supabase is
  /// not configured (the menu then hides the package's rows).
  static Future<PackageAccess> Function(String clubId)? reader;

  static void configure(SupabaseClient client) => reader = (clubId) async {
    final value = await client
        .schema('api')
        .rpc<Object?>('get_club_packages', params: {'target_club_id': clubId})
        .timeout(const Duration(seconds: 15));
    return PackageAccess.parse(
      value is Map<String, dynamic> ? value['board_economy'] : null,
    );
  };

  static final _cache = <String, (DateTime, Future<PackageAccess>)>{};
  static final _known = <String, PackageAccess>{};

  /// The last access read for [clubId], so the menu does not flicker while
  /// it is read again.
  static PackageAccess? known(String clubId) => _known[clubId];

  /// Styrelse & ekonomi for [clubId], kept for five minutes. A failed read
  /// counts as none and is tried again next time.
  static Future<PackageAccess> boardEconomy(String clubId) {
    final read = reader;
    if (read == null) return Future.value(PackageAccess.none);
    final cached = _cache[clubId];
    if (cached != null &&
        DateTime.now().difference(cached.$1) < const Duration(minutes: 5)) {
      return cached.$2;
    }
    final future = read(clubId).then(
      (access) => _known[clubId] = access,
      onError: (Object _) {
        _cache.remove(clubId);
        return _known[clubId] ?? PackageAccess.none;
      },
    );
    _cache[clubId] = (DateTime.now(), future);
    return future;
  }

  static void clear() {
    _cache.clear();
    _known.clear();
  }
}
