/// A small outbox for commands made while the connection may be gone. Each
/// command is saved on the device before it is sent and removed only when
/// the server has answered, yes or no; the server treats a resend of the
/// same command as the same command, so sending twice does no harm.
/// Written for tactical live analysis, general enough to reuse.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the outbox and cached reads are kept on the device.
abstract interface class AnalysisLocalStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);

  /// Everything this store keeps, e.g. at sign-out.
  Future<void> clearAll();
}

class SharedPreferencesAnalysisStore implements AnalysisLocalStore {
  const SharedPreferencesAnalysisStore();

  static const _prefix = 'teamzone.analysis.';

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
  Future<void> remove(String key) async {
    await (await SharedPreferences.getInstance()).remove('$_prefix$key');
  }

  @override
  Future<void> clearAll() async {
    final preferences = await SharedPreferences.getInstance();
    for (final key in preferences.getKeys().toList()) {
      if (key.startsWith(_prefix)) await preferences.remove(key);
    }
  }
}

class MemoryAnalysisStore implements AnalysisLocalStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  Future<void> clearAll() async => values.clear();
}

/// One command waiting to be sent.
class OutboxCommand {
  const OutboxCommand({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.parked,
  });

  factory OutboxCommand.fromJson(Map<String, dynamic> json) => OutboxCommand(
    id: json['id'] as String,
    type: json['type'] as String,
    payload: Map<String, dynamic>.from(json['payload'] as Map? ?? const {}),
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    parked: json['parked'] as String?,
  );

  final String id, type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  /// Why the server could not take it yet (e.g. content_version_conflict):
  /// kept on the device, not sent again until [Outbox.unpark]. Null: it
  /// waits to be sent.
  final String? parked;

  /// The item a command is about: the recorded item, or the one changed.
  String? get itemId =>
      (payload['item'] as Map?)?['id'] as String? ??
      payload['item_id'] as String?;

  OutboxCommand copyWith({Map<String, dynamic>? payload, String? parked}) =>
      OutboxCommand(
        id: id,
        type: type,
        payload: payload ?? this.payload,
        createdAt: createdAt,
        parked: parked,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'payload': payload,
    'created_at': createdAt.toUtc().toIso8601String(),
    'parked': ?parked,
  };
}

/// What sending one command came to.
enum OutboxOutcome {
  /// The server took it: remove it.
  delivered,

  /// No answer (offline, timeout): keep it and everything after it.
  retry,

  /// The server answered no: remove it, it will never succeed.
  rejected,

  /// The server cannot take it yet, but it may later (a different content
  /// version, T2.1 §20): keep it, parked, and go on with the rest.
  parked,
}

typedef OutboxSender = Future<OutboxOutcome> Function(OutboxCommand command);

/// What one flush did.
class OutboxFlush {
  const OutboxFlush({
    this.delivered = 0,
    this.rejected = const [],
    this.parked = const [],
    this.stalled = false,
  });
  final int delivered;
  final List<OutboxCommand> rejected;

  /// Parked by this flush (kept on the device).
  final List<OutboxCommand> parked;

  /// Stopped at a command without an answer; the rest wait.
  final bool stalled;
}

/// The commands for one key (one match), sent in the order they were made.
class Outbox {
  Outbox(this._store, this._key);

  final AnalysisLocalStore _store;
  final String _key;
  List<OutboxCommand>? _commands;
  Future<OutboxFlush>? _flushing;

  /// The waiting commands, oldest first.
  List<OutboxCommand> get commands => List.unmodifiable(_commands ?? const []);
  int get length => _commands?.length ?? 0;

  /// The commands that can be sent now (not parked).
  int get sendable => _commands?.where((c) => c.parked == null).length ?? 0;

  /// The parked commands, oldest first: never lost, never sent twice.
  List<OutboxCommand> get parked => [
    for (final command in _commands ?? const <OutboxCommand>[])
      if (command.parked != null) command,
  ];

  /// Lets a parked command be sent again, with [payload] when it was
  /// brought in line (the same id: the server takes a resend as the same
  /// command, so nothing is doubled).
  Future<bool> unpark(String id, {Map<String, dynamic>? payload}) async {
    await load();
    final list = _commands!;
    final at = list.indexWhere((c) => c.id == id && c.parked != null);
    if (at < 0) return false;
    list[at] = list[at].copyWith(payload: payload);
    await _save();
    return true;
  }

  Future<List<OutboxCommand>>? _loading;

  Future<List<OutboxCommand>> load() => _loading ??= _load();

  Future<List<OutboxCommand>> _load() async {
    final raw = await _store.read(_key);
    var list = <OutboxCommand>[];
    if (raw != null) {
      try {
        list = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map(
              (item) => OutboxCommand.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList();
      } on FormatException {
        list = [];
      }
    }
    _commands = list;
    return commands;
  }

  /// Saves [command] on the device; only then may it be sent.
  Future<void> add(OutboxCommand command) async {
    await load();
    if (_commands!.any((item) => item.id == command.id)) return;
    _commands!.add(command);
    await _save();
  }

  /// Takes back a command not yet sent. False when it is no longer
  /// waiting, or is being sent right now (it may already have arrived).
  Future<bool> remove(String id) async {
    await load();
    final list = _commands!;
    if (_flushing != null && list.isNotEmpty && list.first.id == id) {
      return false;
    }
    final before = list.length;
    list.removeWhere((item) => item.id == id);
    if (list.length == before) return false;
    await _save();
    return true;
  }

  /// Sends the commands in order. Stops at the first without an answer, so
  /// a later command never overtakes an earlier one. A parked command is
  /// passed over, and so is every later command about the same item. One
  /// flush at a time: a second call while one runs waits for it.
  Future<OutboxFlush> flush(OutboxSender send) {
    final running = _flushing;
    if (running != null) return running;
    final flushing = _flush(send);
    _flushing = flushing;
    return flushing.whenComplete(() => _flushing = null);
  }

  Future<OutboxFlush> _flush(OutboxSender send) async {
    await load();
    var delivered = 0;
    final rejected = <OutboxCommand>[];
    final parked = <OutboxCommand>[];
    while (true) {
      final held = <String>{};
      OutboxCommand? next;
      for (final command in _commands!) {
        final item = command.itemId;
        if (command.parked != null || (item != null && held.contains(item))) {
          if (item != null) held.add(item);
          continue;
        }
        next = command;
        break;
      }
      final command = next;
      if (command == null) break;
      OutboxOutcome outcome;
      try {
        outcome = await send(command);
      } catch (_) {
        outcome = OutboxOutcome.retry;
      }
      if (outcome == OutboxOutcome.retry) {
        return OutboxFlush(
          delivered: delivered,
          rejected: rejected,
          parked: parked,
          stalled: true,
        );
      }
      if (outcome == OutboxOutcome.parked) {
        final at = _commands!.indexWhere((item) => item.id == command.id);
        final reason = 'content_version_conflict';
        if (at >= 0) _commands![at] = command.copyWith(parked: reason);
        await _save();
        parked.add(command);
        continue;
      }
      _commands!.removeWhere((item) => item.id == command.id);
      await _save();
      if (outcome == OutboxOutcome.delivered) {
        delivered++;
      } else {
        rejected.add(command);
      }
    }
    return OutboxFlush(
      delivered: delivered,
      rejected: rejected,
      parked: parked,
    );
  }

  Future<void> clear() async {
    _commands = [];
    _loading = Future.value(const []);
    await _store.remove(_key);
  }

  Future<void> _save() async {
    final list = _commands!;
    if (list.isEmpty) {
      await _store.remove(_key);
    } else {
      await _store.write(
        _key,
        jsonEncode([for (final item in list) item.toJson()]),
      );
    }
  }
}
