import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/core/offline/offline_reads.dart';

void main() {
  late MemoryOfflineReadStore store;
  late String? user;
  late OfflineReads reads;
  var clock = 0;

  setUp(() {
    store = MemoryOfflineReadStore();
    user = 'u1';
    clock = 0;
    reads = OfflineReads(
      userId: () => user,
      store: store,
      timeout: const Duration(milliseconds: 50),
      now: () => DateTime.fromMillisecondsSinceEpoch(++clock),
    );
    OfflineReads.showingKept.value = false;
  });

  Future<Object?> offline() =>
      Future.error(const SocketException('Failed host lookup'));

  test('offline, the answer kept for the same read is used', () async {
    final online = await reads.read('get_profile', {}, () async {
      return {'id': 'u1', 'name': 'Tränare'};
    });
    expect(online, {'id': 'u1', 'name': 'Tränare'});
    expect(OfflineReads.showingKept.value, isFalse);

    final kept = await reads.read('get_profile', {}, offline);
    expect(kept, {'id': 'u1', 'name': 'Tränare'});
    expect(OfflineReads.showingKept.value, isTrue);

    await reads.read('get_profile', {}, () async => {'id': 'u1'});
    expect(OfflineReads.showingKept.value, isFalse);
  });

  test('parameters, users and writes are kept apart', () async {
    await reads.read('get_event_details', {'id': 'a'}, () async => 'A');
    await expectLater(
      reads.read('get_event_details', {'id': 'b'}, offline),
      throwsA(isA<SocketException>()),
    );
    expect(await reads.read('get_event_details', {'id': 'a'}, offline), 'A');
    user = 'u2';
    await expectLater(
      reads.read('get_event_details', {'id': 'a'}, offline),
      throwsA(isA<SocketException>()),
    );
    user = null;
    expect(await reads.read('get_profile', {}, () async => 'x'), 'x');
    expect(store.values, hasLength(1));
    await reads.read('save_match_plan', {}, () async => 'saved');
    expect(store.values, hasLength(1));
  });

  test('a phone without a connection (the http socket error) counts', () async {
    await reads.read('get_legal_status', {}, () async => 'ok');
    expect(
      await reads.read(
        'get_legal_status',
        {},
        () => Future.error(_PhoneOffline()),
      ),
      'ok',
    );
    expect(OfflineReads.isOffline(_PhoneOffline()), isTrue);
    expect(OfflineReads.isOffline(StateError('42501')), isFalse);
  });

  test('a server answer that is not about the network is passed on', () async {
    await reads.read('get_team_modules', {}, () async => 'kept');
    await expectLater(
      reads.read(
        'get_team_modules',
        {},
        () => Future.error(StateError('42501')),
      ),
      throwsA(isA<StateError>()),
    );
    expect(OfflineReads.showingKept.value, isFalse);
  });

  test('no answer in time counts as offline', () async {
    await reads.read('get_legal_status', {}, () async => 'ok');
    final never = Completer<Object?>();
    expect(await reads.read('get_legal_status', {}, () => never.future), 'ok');
  });

  test(
    'the oldest answers go when there are too many; sign-out clears all',
    () async {
      final small = OfflineReads(
        userId: () => 'u1',
        store: store,
        maxEntries: 3,
        now: () => DateTime.fromMillisecondsSinceEpoch(++clock),
      );
      for (final id in ['a', 'b', 'c', 'd']) {
        await small.read('get_event_details', {'id': id}, () async => id);
      }
      expect(store.values, hasLength(2));
      await expectLater(
        small.read('get_event_details', {'id': 'a'}, offline),
        throwsA(isA<SocketException>()),
      );
      expect(await small.read('get_event_details', {'id': 'd'}, offline), 'd');
      await small.clear();
      expect(store.values, isEmpty);
      expect(OfflineReads.showingKept.value, isFalse);
    },
  );
}

/// What a phone without a connection throws: http's private socket error,
/// which only its text tells apart.
class _PhoneOffline implements Exception {
  @override
  String toString() =>
      'ClientException with SocketException: Failed host lookup: '
      "'example.supabase.co' (OS Error: No address associated with hostname, "
      'errno = 7), uri=https://example.supabase.co/rest/v1/rpc/get_legal_status';
}
