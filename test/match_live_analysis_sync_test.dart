import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_sync.dart';

/// A server in memory that behaves like the 1a functions: ids are kept, a
/// resend returns the saved item, a stale revision is a conflict.
class FakeAnalysisServer implements MatchAnalysisServices {
  final items = <String, Map<String, dynamic>>{};
  final calls = <String>[];
  bool online = true;
  String? rejectWith;
  bool canDecide = false, canEdit = true, denied = false;
  Map<String, dynamic> profile = {};
  int profileRevision = 0;
  bool clubAdmin = false;
  final clubResponses = <String, Map<String, dynamic>>{};
  int _tick = 0;

  /// The private topic: a signal after every write, to every device.
  final _signals = StreamController<void>.broadcast();
  int watchers = 0;

  @override
  Stream<void> watch(String eventId) {
    watchers++;
    return _signals.stream;
  }

  void _signal() => _signals.add(null);

  void _gate(String call) {
    calls.add(call);
    if (!online) throw Exception('offline');
    final reason = rejectWith;
    if (reason != null) throw AnalysisRejected(reason);
  }

  String _stamp() => DateTime.utc(
    2026,
    12,
    4,
    18,
  ).add(Duration(seconds: ++_tick)).toIso8601String();

  @override
  Future<MatchAnalysis> get(String eventId, {DateTime? since}) async {
    _gate('get');
    if (denied) throw const AnalysisRejected('not_found');
    final list = items.values
        .where(
          (item) =>
              since == null ||
              DateTime.parse(
                item['updated_at'] as String,
              ).isAfter(since.subtract(const Duration(seconds: 10))),
        )
        .toList();
    return MatchAnalysis.fromJson({
      'event_id': eventId,
      'team_id': 'team',
      'can_edit': canEdit,
      'can_decide': canDecide,
      'profile': profile,
      'profile_revision': profileRevision,
      'club_id': 'club',
      'club_responses': clubResponses.values
          .where((item) => item['state'] == 'active')
          .toList(),
      'can_manage_club_responses': clubAdmin,
      'cursor': items.isEmpty
          ? since?.toIso8601String()
          : items.values
                .map((item) => item['updated_at'] as String)
                .reduce((a, b) => a.compareTo(b) > 0 ? a : b),
      'items': list,
    });
  }

  @override
  Future<AnalysisItem> record(String eventId, AnalysisItem item) async {
    _gate('record:${item.id}');
    final saved = items[item.id];
    if (saved != null) return AnalysisItem.fromJson(saved);
    // As the backend: past proposed needs the deciding right.
    if (item.kind == AnalysisKind.adjustment &&
        (item.status ?? 'proposed') != 'proposed' &&
        !canDecide) {
      throw const AnalysisRejected('not_allowed');
    }
    final json = item.toRecordJson()
      ..['state'] = 'active'
      ..['revision'] = 1
      ..['updated_at'] = _stamp();
    json['received_at'] = json['updated_at'];
    items[item.id] = json;
    _signal();
    if (item.kind == AnalysisKind.structure) {
      for (final id in item.relatedIds) {
        items[id]
          ?..['status'] = 'replaced'
          ..['updated_at'] = _stamp();
      }
    }
    return AnalysisItem.fromJson(json);
  }

  @override
  Future<AnalysisItem> update(
    String itemId,
    int expectedRevision,
    Map<String, dynamic> changes,
  ) async {
    _gate('update:$itemId');
    final item = items[itemId]!;
    if (item['revision'] != expectedRevision) throw const AnalysisConflict();
    if (item['kind'] == AnalysisKind.adjustment &&
        !canDecide &&
        ((changes['status'] ?? 'proposed') != 'proposed' ||
            (item['status'] ?? 'proposed') != 'proposed')) {
      throw const AnalysisRejected('not_allowed');
    }
    item
      ..addAll(changes)
      ..['revision'] = expectedRevision + 1
      ..['updated_at'] = _stamp();
    _signal();
    return AnalysisItem.fromJson(item);
  }

  @override
  Future<AnalysisItem> voidItem(String itemId) async {
    _gate('void:$itemId');
    final item = items[itemId]!;
    if (item['state'] != 'voided') {
      item
        ..['state'] = 'voided'
        ..['revision'] = (item['revision'] as int) + 1
        ..['updated_at'] = _stamp();
      _signal();
    }
    return AnalysisItem.fromJson(item);
  }

  @override
  Future<int> saveProfile(
    String teamId,
    Map<String, dynamic> next,
    int expectedRevision,
  ) async {
    _gate('profile');
    if (!canDecide) throw const AnalysisRejected('not_allowed');
    if (expectedRevision != profileRevision) throw const AnalysisConflict();
    profile = next;
    return ++profileRevision;
  }

  @override
  Future<Map<String, dynamic>> saveClubResponse(
    String clubId,
    String id,
    Map<String, dynamic> response,
    int expectedRevision,
  ) async {
    _gate('club_response');
    if (!clubAdmin) throw const AnalysisRejected('not_allowed');
    final current = clubResponses[id];
    if ((current?['revision'] as int? ?? 0) != expectedRevision) {
      throw const AnalysisConflict();
    }
    return clubResponses[id] = {
      ...response,
      'id': id,
      'revision': expectedRevision + 1,
      'state': 'active',
    };
  }

  @override
  Future<void> archiveClubResponse(String id) async {
    _gate('archive_club_response');
    if (!clubAdmin) throw const AnalysisRejected('not_allowed');
    clubResponses[id]?['state'] = 'archived';
  }
}

void main() {
  const eventId = '00000000-0000-4000-8000-00000000e001';
  late FakeAnalysisServer server;
  late MemoryAnalysisStore store;
  var ids = 0;

  AnalysisSync newSync() => AnalysisSync(
    eventId: eventId,
    services: server,
    store: store,
    newId: () =>
        '00000000-0000-4000-8000-${(++ids).toString().padLeft(12, '0')}',
    now: () => DateTime.utc(2026, 12, 4, 18, 30),
    retryEvery: null,
    watchDebounce: Duration.zero,
  );

  setUp(() {
    server = FakeAnalysisServer();
    store = MemoryAnalysisStore();
  });

  final press = observationByKey('opp_press.man_oriented')!;
  final longBall = observationByKey('opp_attack.long_build_up')!;

  group('observation bank', () {
    test('keys are unique and fit the backend', () {
      final keys = generalObservations.map((item) => item.key).toList();
      expect(keys.toSet().length, keys.length);
      for (final item in generalObservations) {
        expect(
          RegExp(r'^[a-z0-9_.:-]{1,80}$').hasMatch(item.key),
          isTrue,
          reason: item.key,
        );
        expect(item.key.startsWith('${item.phase}.'), isTrue);
        expect(item.label.sv, isNotEmpty);
        expect(item.label.en, isNotEmpty);
      }
    });

    test('every phase from the specification is filled', () {
      expect(observationsIn('opp_press'), hasLength(18));
      expect(observationsIn('opp_defence'), hasLength(17));
      expect(observationsIn('opp_attack'), hasLength(23));
      expect(observationsIn('after_our_win'), hasLength(12));
      expect(observationsIn('after_our_loss'), hasLength(13));
      expect(observationsIn('set_pieces_theirs'), hasLength(12));
      expect(observationsIn('set_pieces_ours'), hasLength(12));
      for (final phase in [...analysisPhases, ...analysisStructurePhases]) {
        expect(RegExp(r'^[a-z0-9_.]{1,40}$').hasMatch(phase.key), isTrue);
      }
      expect(analysisFormationsFor('11v11'), contains('3-1-6'));
      expect(analysisFormationsFor('7v7'), contains('2-3-1'));
    });

    test('a registration keeps the text it was made with', () {
      final snapshot = press.snapshot();
      expect(snapshot['sv'], 'Manorienterad press');
      expect(snapshot['en'], 'Man-oriented press');
      expect(snapshot['version'], analysisBankVersion);
    });
  });

  group('match time', () {
    test('stoppage time is shown on the period', () {
      expect(displayMinuteFor(30, 1, const [45, 45]), '30');
      expect(displayMinuteFor(45, 1, const [45, 45]), '45');
      expect(displayMinuteFor(47, 1, const [45, 45]), '45+2');
      expect(displayMinuteFor(91, 2, const [45, 45]), '90+1');
      expect(displayMinuteFor(30, 1, const [25, 25]), '25+5');
    });

    test('the match clock gives period, seconds and minute', () {
      final match = MatchSnapshot.fromJson({
        'event_id': eventId,
        'state': 'live',
        'clock': {
          'started_at': '2026-12-04T18:00:00Z',
          'paused_at': '2026-12-04T18:47:30Z',
          'paused_seconds': 0,
          'current_period': 1,
          'period_minutes': [45, 45],
        },
      });
      final time = analysisTimeNow(match);
      expect(time.period, 1);
      expect(time.elapsedSeconds, 47 * 60 + 30);
      expect(time.displayMinute, '45+3');
      expect(time.clockSource, AnalysisClockSource.matchClock);
    });

    test('without a running match only the device clock is known', () {
      expect(analysisTimeNow(null).clockSource, AnalysisClockSource.device);
      final manual = AnalysisTime.manual(period: 2, minute: 60);
      expect(manual.elapsedSeconds, 59 * 60);
      expect(manual.displayMinute, '60');
      expect(manual.clockSource, AnalysisClockSource.manual);
    });
  });

  group('outbox', () {
    test('a command is saved before it is sent, removed after', () async {
      final outbox = Outbox(store, 'outbox.x');
      await outbox.add(
        OutboxCommand(
          id: 'a',
          type: 'record',
          payload: const {},
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(store.values['outbox.x'], contains('"a"'));
      final result = await outbox.flush((_) async => OutboxOutcome.delivered);
      expect(result.delivered, 1);
      expect(store.values.containsKey('outbox.x'), isFalse);
    });

    test(
      'order holds: nothing overtakes a command without an answer',
      () async {
        final outbox = Outbox(store, 'outbox.x');
        for (final id in ['a', 'b', 'c']) {
          await outbox.add(
            OutboxCommand(
              id: id,
              type: 't',
              payload: const {},
              createdAt: DateTime.utc(2026),
            ),
          );
        }
        final sent = <String>[];
        final first = await outbox.flush((command) async {
          sent.add(command.id);
          return command.id == 'b'
              ? OutboxOutcome.retry
              : OutboxOutcome.delivered;
        });
        expect(first.stalled, isTrue);
        expect(sent, ['a', 'b']);
        expect(outbox.commands.map((item) => item.id), ['b', 'c']);
        // A new start of the app reads the same queue from the device.
        final again = Outbox(store, 'outbox.x');
        final second = await again.flush((command) async {
          sent.add(command.id);
          return OutboxOutcome.delivered;
        });
        expect(second.delivered, 2);
        expect(sent, ['a', 'b', 'b', 'c']);
      },
    );

    test('a command the server refuses is dropped, the rest go on', () async {
      final outbox = Outbox(store, 'outbox.x');
      for (final id in ['a', 'b']) {
        await outbox.add(
          OutboxCommand(
            id: id,
            type: 't',
            payload: const {},
            createdAt: DateTime.utc(2026),
          ),
        );
      }
      final result = await outbox.flush(
        (command) async => command.id == 'a'
            ? OutboxOutcome.rejected
            : OutboxOutcome.delivered,
      );
      expect(result.rejected.map((item) => item.id), ['a']);
      expect(result.delivered, 1);
      expect(outbox.length, 0);
    });
  });

  group('sync', () {
    test('one tap shows at once and reaches the server', () async {
      final sync = newSync();
      await sync.open();
      final item = await sync.observe(press, detail: const {'shirt_number': 9});
      expect(sync.analysis.items[item.id], isNotNull);
      await sync.flush();
      expect(server.items.keys, [item.id]);
      expect(sync.analysis.items[item.id]!.pending, isFalse);
      expect(sync.analysis.observationCounts(phase: 'opp_press'), {
        press.key: 1,
      });
      expect(sync.state, AnalysisSyncState.synced);
      sync.dispose();
    });

    test(
      'offline: registrations wait in order and arrive once online',
      () async {
        final sync = newSync();
        await sync.open();
        server.online = false;
        final first = await sync.observe(press);
        final second = await sync.observe(longBall);
        await sync.voidItem(first);
        await sync.flush();
        expect(sync.state, AnalysisSyncState.offline);
        expect(sync.pendingCount, 3);
        // Shown on the device all the same, the undo included.
        expect(sync.analysis.items[first.id]!.isActive, isFalse);
        expect(sync.analysis.items[second.id]!.pending, isTrue);
        expect(server.items, isEmpty);

        server.online = true;
        await sync.retry();
        expect(sync.state, AnalysisSyncState.synced);
        expect(server.items[first.id]!['state'], 'voided');
        expect(server.items[second.id]!['state'], 'active');
        final sends = server.calls.where((call) => !call.startsWith('get'));
        expect(sends.where((call) => call.startsWith('record:')).toSet(), {
          'record:${first.id}',
          'record:${second.id}',
        });
        expect(sends.last, 'void:${first.id}');
        sync.dispose();
      },
    );

    test('a resend after a lost answer gives no duplicate', () async {
      final sync = newSync();
      await sync.open();
      final item = await sync.observe(press);
      await sync.flush();
      // The answer was lost: the device sends the same registration again.
      await sync.record(sync.analysis.items[item.id]!);
      await sync.flush();
      expect(server.items, hasLength(1));
      expect(sync.analysis.items, hasLength(1));
      sync.dispose();
    });

    test('a restart offline keeps the queue and the last analysis', () async {
      final first = newSync();
      await first.open();
      await first.observe(press);
      await first.flush();
      server.online = false;
      final waiting = await first.observe(longBall);
      await first.flush();
      first.dispose();

      final second = newSync();
      await second.open();
      expect(second.state, AnalysisSyncState.offline);
      expect(second.analysis.items, hasLength(2));
      expect(second.analysis.items[waiting.id]!.pending, isTrue);
      server.online = true;
      await second.retry();
      expect(server.items, hasLength(2));
      expect(second.pendingCount, 0);
      second.dispose();
    });

    test('a structure change keeps the old one as replaced', () async {
      final sync = newSync();
      await sync.open();
      final old = await sync.recordStructure('opp_build_up', '4-4-2');
      await sync.flush();
      final next = await sync.recordStructure('opp_build_up', '3-5-2');
      expect(sync.analysis.items[old.id]!.status, 'replaced');
      await sync.flush();
      expect(sync.analysis.items[old.id]!.status, 'replaced');
      expect(sync.analysis.items[old.id]!.pending, isFalse);
      expect(
        sync.analysis.currentStructures['opp_build_up']!.map((i) => i.id),
        [next.id],
      );
      expect(server.items[next.id]!['related_ids'], [old.id]);
      expect(server.items[next.id]!['definition_key'], 'formation:3-5-2');
      // Free text is allowed, without a key.
      final free = await sync.recordStructure(
        'opp_low_block',
        'Asymmetrisk 4-4-2',
        replace: false,
      );
      await sync.flush();
      expect(server.items[free.id]!['definition_key'], isNull);
      expect(server.items[free.id]!['detail'], {
        'formation': 'Asymmetrisk 4-4-2',
      });
      sync.dispose();
    });

    test('a conflict drops the change and reads the server again', () async {
      final sync = newSync();
      await sync.open();
      final item = await sync.observe(press);
      await sync.flush();
      // Another leader edits it first.
      await server.update(item.id, 1, {
        'detail': {'note': 'annan'},
      });
      await sync.update(sync.analysis.items[item.id]!, {
        'detail': {'note': 'min'},
        'kind': 'summary', // not changeable: never sent
      });
      await sync.flush();
      expect(sync.problem, 'stale_revision');
      expect(sync.pendingCount, 0);
      expect(sync.analysis.items[item.id]!.detail, {'note': 'annan'});
      sync.dispose();
    });

    test(
      'a registration the server refuses disappears with a reason',
      () async {
        final sync = newSync();
        await sync.open();
        server.rejectWith = 'not_allowed';
        final item = await sync.observe(press);
        await sync.flush();
        expect(sync.problem, 'not_allowed');
        expect(sync.analysis.items.containsKey(item.id), isFalse);
        sync.dispose();
      },
    );

    test('a second device sees a registration without asking', () async {
      final coach = newSync();
      final analyst = newSync();
      await coach.open();
      await analyst.open();
      expect(server.watchers, 2);
      final reads = server.calls.where((call) => call == 'get').length;
      final item = await coach.observe(press);
      await coach.flush();
      // A burst of signals is read once, and only what changed.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(analyst.analysis.items[item.id]?.pending, isFalse);
      expect(analyst.analysis.observationCounts(), {press.key: 1});
      expect(
        server.calls.where((call) => call == 'get').length - reads,
        lessThanOrEqualTo(2),
      );
      // The analyst undoes it; the coach sees that too.
      await analyst.voidItem(analyst.analysis.items[item.id]!);
      await analyst.flush();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(coach.analysis.items[item.id]!.isActive, isFalse);
      coach.dispose();
      analyst.dispose();
    });

    test('a signal sends what waited offline', () async {
      final sync = newSync();
      await sync.open();
      server.online = false;
      await sync.observe(press);
      await sync.flush();
      expect(sync.state, AnalysisSyncState.offline);
      server.online = true;
      // Another device's write shows the server is back.
      await server.record(
        eventId,
        sync.analysis.items.values.single.asPending(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(sync.state, AnalysisSyncState.synced);
      sync.dispose();
    });

    test('sign-out clears every match on the device', () async {
      final sync = newSync();
      await sync.open();
      server.online = false;
      await sync.observe(press);
      expect(store.values.keys, contains('outbox.$eventId'));
      await clearAnalysisDeviceData(store);
      expect(store.values, isEmpty);
      sync.dispose();
    });

    test('the cache holds only what the server confirmed', () async {
      final sync = newSync();
      await sync.open();
      await sync.observe(press);
      await sync.flush();
      server.online = false;
      await sync.observe(longBall);
      await sync.flush();
      final cached = jsonDecode(store.values['cache.$eventId']!) as Map;
      expect((cached['items'] as List), hasLength(1));
      sync.dispose();
    });
  });
}
