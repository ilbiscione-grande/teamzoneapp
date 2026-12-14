// T2.1 §20 (test 15): two leaders with different content versions. No
// registration may disappear; the match's locked version is respected; a
// resend never doubles anything.
import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

import 'match_live_analysis_sync_test.dart' show FakeAnalysisServer;
import 'support/core_content.dart';

/// The server's lock (migration 20270611090000): the first registration
/// with a content key locks the match to it; another key is refused.
class LockingServer extends FakeAnalysisServer {
  String? locked;

  @override
  Future<AnalysisItem> record(String eventId, AnalysisItem item) async {
    final key = item.detail['content'] as String?;
    if (key != null && !items.containsKey(item.id)) {
      locked ??= key;
      if (locked != key) {
        calls.add('record:${item.id}');
        throw const AnalysisRejected('content_version_conflict');
      }
    }
    return super.record(eventId, item);
  }
}

void main() {
  const eventId = '00000000-0000-4000-8000-00000000e015';
  const keyA = 'teamzone.core@1.1.0#aaaaaaaaaaaa';
  const keyB = 'teamzone.core@1.1.0#bbbbbbbbbbbb';
  late LockingServer server;
  var ids = 0;
  final press = observationByKey('opp_press.man_oriented')!;
  final longBall = observationByKey('opp_attack.long_build_up')!;

  AnalysisSync device(AnalysisLocalStore store) => AnalysisSync(
    eventId: eventId,
    services: server,
    store: store,
    newId: () =>
        '00000000-0000-4000-8000-${(++ids).toString().padLeft(12, '0')}',
    now: () => DateTime.utc(2026, 12, 14, 18, 30),
    retryEvery: null,
    watchDebounce: Duration.zero,
  );

  setUp(() => server = LockingServer());

  test('a conflict is parked, kept and sent once when in line', () async {
    final first = device(MemoryAnalysisStore());
    final secondStore = MemoryAnalysisStore();
    final second = device(secondStore);
    await first.open();
    await second.open();

    await first.observe(press, detail: const {'content': keyA});
    await first.flush();
    expect(server.locked, keyA);

    // The other leader runs another build: refused, but never dropped.
    final mine = await second.observe(press, detail: const {'content': keyB});
    final later = await second.observe(longBall);
    await second.flush();
    expect(second.parked.map((c) => c.itemId), [mine.id]);
    expect(second.problem, 'content_version_conflict');
    expect(server.items.containsKey(mine.id), isFalse);
    expect(
      server.items.containsKey(later.id),
      isTrue,
      reason: 'a parked registration never holds up the rest',
    );
    expect(second.analysis.items[mine.id], isNotNull, reason: 'still shown');

    // Kept on the device across a restart.
    second.dispose();
    final again = device(secondStore);
    await again.open();
    expect(again.parked.map((c) => c.itemId), [mine.id]);

    // Brought in line with the locked version and sent under the same id.
    final resent = await again.resendParked(keyA, compatible: (_) => true);
    expect(resent, 1);
    expect(again.parked, isEmpty);
    expect(server.items[mine.id]!['detail']['content'], keyA);
    expect(again.problem, isNull);

    // A second resend changes nothing: no duplicate.
    expect(await again.resendParked(keyA, compatible: (_) => true), 0);
    expect(server.items.keys.where((id) => id == mine.id), hasLength(1));
    first.dispose();
    again.dispose();
  });

  test('what cannot be brought in line stays parked and shown', () async {
    final sync = device(MemoryAnalysisStore());
    await sync.open();
    server.locked = keyA;
    final item = await sync.observe(press, detail: const {'content': keyB});
    await sync.flush();
    expect(await sync.resendParked(keyA, compatible: (_) => false), 0);
    expect(sync.parked.map((c) => c.itemId), [item.id]);
    expect(sync.problem, 'content_version_conflict');
    expect(sync.analysis.items[item.id], isNotNull);
    sync.dispose();
  });

  test('the content key carries a checksum of the content itself', () {
    final plain = coreContent();
    final eksjo = coreContent(eksjo: true);
    expect(
      plain.versionKey,
      matches(RegExp(r'^teamzone\.core@1\.1\.0#[0-9a-f]{12}$')),
    );
    expect(eksjo.versionKey, isNot(plain.versionKey));
    // The same content gives the same key, whatever the key order.
    final reordered = Map<String, dynamic>.fromEntries(
      coreJson().entries.toList().reversed,
    );
    expect(AnalysisContent.fromJson(reordered).versionKey, plain.versionKey);
  });
}
