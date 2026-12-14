/// Keeps one match's tactical analysis in step between this device and the
/// server: what the server last said (cached on the device), plus the
/// registrations still waiting in the outbox, shown at once. Registering
/// never waits for the network.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:teamzone_app/src/features/match/match_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_bank.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_models.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_services.dart';

/// What the analysis header shows.
enum AnalysisSyncState {
  /// Everything is on the server.
  synced,

  /// Registrations are on their way.
  pending,

  /// The server could not be reached; registrations wait on the device.
  offline,
}

/// Removes every match's outbox and cache from the device (sign-out).
Future<void> clearAnalysisDeviceData([
  AnalysisLocalStore store = const SharedPreferencesAnalysisStore(),
]) => store.clearAll();

class AnalysisSync extends ChangeNotifier {
  AnalysisSync({
    required this.eventId,
    required this._services,
    required AnalysisLocalStore store,
    String Function()? newId,
    DateTime Function()? now,
    this.retryEvery = const Duration(seconds: 15),
    this.watchDebounce = const Duration(milliseconds: 400),
  }) : _store = store,
       _outbox = Outbox(store, 'outbox.$eventId'),
       _newId = newId ?? newAnalysisId,
       _now = now ?? DateTime.now;

  final String eventId;
  final MatchAnalysisServices _services;
  final AnalysisLocalStore _store;
  final Outbox _outbox;
  final String Function() _newId;
  final DateTime Function() _now;

  /// How soon to try again while registrations wait; null = only when
  /// asked ([retry]).
  final Duration? retryEvery;

  /// How long a burst of change signals is gathered before one read.
  final Duration watchDebounce;

  MatchAnalysis? _server;
  late MatchAnalysis _view = MatchAnalysis(eventId: eventId);
  bool _offline = false, _disposed = false, _opened = false, _denied = false;
  String? _problem;
  Timer? _retryTimer;
  StreamSubscription<void>? _watch;
  Timer? _watchDebounce;
  Future<void>? _flushing;

  String get _cacheKey => 'cache.$eventId';

  /// The analysis as this device should show it: the server's, with what is
  /// still waiting applied on top (those items are marked pending).
  MatchAnalysis get analysis => _view;

  /// Whether the server (or the cache) has answered at all.
  bool get loaded => _server != null;

  /// The analysis can be shown: read from the server or the cache, and the
  /// server has not said this person may not see it.
  bool get available => loaded && !_denied;
  int get pendingCount => _outbox.length;

  /// Registrations kept on the device because the match is locked to
  /// another content version (T2.1 §20).
  List<OutboxCommand> get parked => _outbox.parked;

  /// After the match's locked content is loaded: brings every parked
  /// registration made with another content version in line with
  /// [lockedKey] when [compatible] says it means the same there, and sends
  /// it again under the same id (no duplicate). The rest stay parked and
  /// the conflict stays shown. Returns how many were sent again.
  Future<int> resendParked(
    String lockedKey, {
    required bool Function(AnalysisItem item) compatible,
  }) async {
    var resent = 0;
    final released = <String>{};
    for (final command in _outbox.parked) {
      final item = command.payload['item'];
      if (command.type == 'record' && item is Map) {
        final parsed = AnalysisItem.fromJson(Map<String, dynamic>.from(item));
        if (!compatible(parsed)) continue;
        final detail = Map<String, dynamic>.from(
          item['detail'] as Map? ?? const {},
        );
        if (detail['content'] != null) detail['content'] = lockedKey;
        await _outbox.unpark(
          command.id,
          payload: {
            ...command.payload,
            'item': {...item, 'detail': detail},
          },
        );
        released.add(parsed.id);
        resent++;
      } else if (released.contains(command.itemId)) {
        await _outbox.unpark(command.id);
      }
    }
    if (_outbox.parked.isEmpty) _problem = null;
    _changed();
    if (resent > 0) await flush();
    return resent;
  }

  /// The server's last "no" (`not_allowed`, `stale_revision` …), shown
  /// once; cleared by [clearProblem].
  String? get problem => _problem;

  AnalysisSyncState get state => _offline
      ? AnalysisSyncState.offline
      : pendingCount > 0
      ? AnalysisSyncState.pending
      : AnalysisSyncState.synced;

  /// The cache and the outbox first, so the view is there offline; then
  /// the server.
  Future<void> open() async {
    if (_opened) return;
    _opened = true;
    final cached = await _store.read(_cacheKey);
    if (cached != null) {
      try {
        _server = MatchAnalysis.fromJson(
          Map<String, dynamic>.from(jsonDecode(cached) as Map),
        );
      } on Object {
        await _store.remove(_cacheKey);
      }
    }
    await _outbox.load();
    _changed();
    await refresh();
    await flush();
    _startWatching();
  }

  /// Another leader's registration (or this device's, echoed back)
  /// arrives as a signal; a burst of them is read once, and only what
  /// changed since the cursor. Waiting registrations get another try,
  /// since a signal means the server can be reached.
  void _startWatching() {
    if (_disposed || _watch != null) return;
    _watch = _services.watch(eventId).listen((_) {
      _watchDebounce?.cancel();
      _watchDebounce = Timer(watchDebounce, () {
        if (_disposed) return;
        unawaited(pendingCount > 0 ? retry() : refresh());
      });
    }, onError: (Object _) {});
  }

  /// Reads what changed on the server since the last read.
  Future<void> refresh() async {
    try {
      final fresh = await _services.get(eventId, since: _server?.cursor);
      _server = _server?.merge(fresh) ?? fresh;
      _offline = false;
      _denied = false;
      await _saveCache();
    } on AnalysisRejected catch (error) {
      // No right (or no longer): not a problem to show, just no analysis.
      if (const {'not_found', 'unauthenticated'}.contains(error.reason)) {
        _denied = true;
      } else {
        _problem = error.reason;
      }
    } catch (_) {
      _offline = true;
    }
    _changed();
  }

  /// Saves the team's profile (favourites, own observations). Needs the
  /// connection and the deciding right; a conflict reads it again and
  /// throws [AnalysisConflict].
  Future<void> saveProfile(Map<String, dynamic> profile) async {
    final server = _server;
    final teamId = server?.teamId;
    if (server == null || teamId == null) {
      throw const AnalysisRejected('not_loaded');
    }
    try {
      final revision = await _services.saveProfile(
        teamId,
        profile,
        server.profileRevision,
      );
      _server = (_server ?? server).withProfile(profile, revision);
      await _saveCache();
      _changed();
    } on AnalysisConflict {
      await refresh();
      rethrow;
    }
  }

  /// The team's principles in Säsongsplanering, to link the profile's to;
  /// empty when they cannot be read (no season, no right, no connection).
  Future<List<({String id, String area, String title})>>
  teamPrinciples() async {
    final services = _services;
    final teamId = _server?.teamId;
    if (services is! TeamPrincipleSource || teamId == null) return const [];
    try {
      return await (services as TeamPrincipleSource).teamPrinciples(teamId);
    } catch (error) {
      return const [];
    }
  }

  /// Saves one of the club's responses (club admins, online only), then
  /// reads the analysis again so the bank shows it. A conflict reads it
  /// again and throws [AnalysisConflict].
  Future<void> saveClubResponse(
    String id,
    Map<String, dynamic> response,
    int expectedRevision,
  ) async {
    final clubId = _server?.clubId;
    if (clubId == null) throw const AnalysisRejected('not_loaded');
    try {
      await _services.saveClubResponse(clubId, id, response, expectedRevision);
    } finally {
      await refresh();
    }
  }

  /// Takes one of the club's responses out of its bank.
  Future<void> archiveClubResponse(String id) async {
    try {
      await _services.archiveClubResponse(id);
    } finally {
      await refresh();
    }
  }

  /// Sends what waits, then reads again if the server's answer may have
  /// changed other items.
  /// One flush at a time: a call while one runs waits for it, and the
  /// running one goes on until nothing that can be sent is left.
  Future<void> flush() =>
      _flushing ??= _flushAll().whenComplete(() => _flushing = null);

  Future<void> _flushAll() async {
    do {
      await _flushOnce();
    } while (!_disposed && !_offline && _outbox.sendable > 0);
  }

  Future<void> _flushOnce() async {
    _retryTimer?.cancel();
    var reread = false;
    final result = await _outbox.flush((command) async {
      final outcome = await _send(command);
      if (outcome != OutboxOutcome.retry &&
          (command.type == 'record' &&
                  (command.payload['item'] as Map?)?['kind'] ==
                      AnalysisKind.structure ||
              outcome == OutboxOutcome.rejected)) {
        reread = true;
      }
      return outcome;
    });
    _offline = result.stalled;
    if (result.parked.isNotEmpty) _problem = 'content_version_conflict';
    if (result.delivered > 0 || result.rejected.isNotEmpty) await _saveCache();
    _changed();
    if (reread) await refresh();
    final every = retryEvery;
    if (result.stalled && every != null && !_disposed) {
      _retryTimer = Timer(every, () => unawaited(retry()));
    }
  }

  /// Tries the server again (app resumed, connection back, timer).
  Future<void> retry() async {
    await flush();
    if (!_offline) await refresh();
  }

  void clearProblem() {
    _problem = null;
    _changed();
  }

  /// One tap: [definition] observed now, at the match clock's time.
  Future<AnalysisItem> observe(
    ObservationDefinition definition, {
    MatchSnapshot? match,
    AnalysisTime? time,
    Map<String, dynamic> detail = const {},
  }) => record(
    _newItem(
      kind: AnalysisKind.observation,
      phase: definition.phase,
      definitionKey: definition.key,
      snapshot: definition.snapshot(),
      time: time ?? analysisTimeNow(match),
      detail: detail,
    ),
  );

  /// The opponent's formation in [phase] (e.g. `opp_build_up`). With
  /// [replace] it takes over from the structures shown there now, which
  /// stay in the history as replaced; without, it is one more (they vary).
  Future<AnalysisItem> recordStructure(
    String phase,
    String formation, {
    MatchSnapshot? match,
    AnalysisTime? time,
    bool replace = true,
  }) {
    final text = formation.trim();
    final replaced = replace
        ? [
            for (final item
                in _view.currentStructures[phase] ?? const <AnalysisItem>[])
              item.id,
          ]
        : const <String>[];
    return record(
      _newItem(
        kind: AnalysisKind.structure,
        phase: phase,
        definitionKey: RegExp(r'^[0-9]+(-[0-9]+)+$').hasMatch(text)
            ? 'formation:$text'
            : null,
        snapshot: {'sv': text, 'en': text, 'source': 'formation'},
        time: time ?? analysisTimeNow(match),
        detail: {'formation': text},
        relatedIds: replaced,
        status: 'current',
      ),
    );
  }

  /// Any registration made on this device: saved in the outbox first,
  /// shown at once, sent when it can be.
  Future<AnalysisItem> record(AnalysisItem item) async {
    await _enqueue('record', {'item': item.toJson()});
    return item.asPending();
  }

  /// Changes [item] (only the keys an update may change).
  Future<void> update(AnalysisItem item, Map<String, dynamic> changes) {
    final allowed = {
      for (final entry in changes.entries)
        if (AnalysisItem.changeableKeys.contains(entry.key))
          entry.key: entry.value,
    };
    if (allowed.isEmpty) return Future.value();
    return _enqueue('update', {
      'item_id': item.id,
      'expected_revision': item.revision,
      'changes': allowed,
    });
  }

  /// Undo: the item stays in the history as voided.
  Future<void> voidItem(AnalysisItem item) =>
      _enqueue('void', {'item_id': item.id});

  AnalysisItem _newItem({
    required String kind,
    required String phase,
    required String? definitionKey,
    required Map<String, dynamic> snapshot,
    required AnalysisTime time,
    Map<String, dynamic> detail = const {},
    List<String> relatedIds = const [],
    String? status,
  }) => AnalysisItem(
    id: _newId(),
    kind: kind,
    phase: phase,
    definitionKey: definitionKey,
    definitionSnapshot: snapshot,
    period: time.period,
    elapsedSeconds: time.elapsedSeconds,
    displayMinute: time.displayMinute,
    clockSource: time.clockSource,
    recordedAt: _now().toUtc(),
    detail: detail,
    relatedIds: relatedIds,
    status: status,
    pending: true,
  );

  Future<void> _enqueue(String type, Map<String, dynamic> payload) async {
    await _outbox.add(
      OutboxCommand(
        id: _newId(),
        type: type,
        payload: payload,
        createdAt: _now().toUtc(),
      ),
    );
    _changed();
    unawaited(flush());
  }

  Future<OutboxOutcome> _send(OutboxCommand command) async {
    final payload = command.payload;
    try {
      final saved = switch (command.type) {
        'record' => await _services.record(
          eventId,
          AnalysisItem.fromJson(
            Map<String, dynamic>.from(payload['item'] as Map),
          ),
        ),
        'update' => await _services.update(
          payload['item_id'] as String,
          (payload['expected_revision'] as num).toInt(),
          Map<String, dynamic>.from(payload['changes'] as Map),
        ),
        'void' => await _services.voidItem(payload['item_id'] as String),
        _ => null,
      };
      if (saved == null) return OutboxOutcome.rejected;
      _server = (_server ?? MatchAnalysis(eventId: eventId)).withItem(saved);
      _offline = false;
      return OutboxOutcome.delivered;
    } on AnalysisRejected catch (error) {
      _problem = error.reason;
      // T2.1 §20: another content version is locked to the match. Never
      // dropped: kept on the device until it can be brought in line.
      if (error.reason == 'content_version_conflict') {
        return OutboxOutcome.parked;
      }
      return OutboxOutcome.rejected;
    } catch (_) {
      _offline = true;
      return OutboxOutcome.retry;
    }
  }

  Future<void> _saveCache() async {
    final server = _server;
    if (server == null) return;
    await _store.write(_cacheKey, jsonEncode(server.toJson()));
  }

  /// The server's analysis with the waiting commands applied in order.
  MatchAnalysis _rebuild() {
    var view = _server ?? MatchAnalysis(eventId: eventId);
    for (final command in _outbox.commands) {
      final payload = command.payload;
      switch (command.type) {
        case 'record':
          final item = AnalysisItem.fromJson(
            Map<String, dynamic>.from(payload['item'] as Map),
          ).asPending();
          if (view.items.containsKey(item.id)) break;
          view = view.withItem(item);
          if (item.kind == AnalysisKind.structure) {
            for (final id in item.relatedIds) {
              final old = view.items[id];
              if (old == null || old.kind != AnalysisKind.structure) continue;
              view = view.withItem(
                AnalysisItem.fromJson(
                  old.toJson()
                    ..['status'] = 'replaced'
                    ..['pending'] = true,
                ),
              );
            }
          }
        case 'update':
          final current = view.items[payload['item_id']];
          if (current == null ||
              current.revision !=
                  (payload['expected_revision'] as num).toInt()) {
            break;
          }
          view = view.withItem(
            current.withChanges(
              Map<String, dynamic>.from(payload['changes'] as Map),
            ),
          );
        case 'void':
          final current = view.items[payload['item_id']];
          if (current != null && current.isActive) {
            view = view.withItem(current.voided());
          }
      }
    }
    return view;
  }

  void _changed() {
    if (_disposed) return;
    _view = _rebuild();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _watchDebounce?.cancel();
    unawaited(_watch?.cancel());
    super.dispose();
  }
}

/// A random (version 4) id, made on the device so a resend is the same
/// registration.
String newAnalysisId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
