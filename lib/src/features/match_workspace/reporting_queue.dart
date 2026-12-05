/// Rapportering's queue: a new event (goal, shot, substitution, card, note
/// …) is kept on the device first and then sent, in the order made, so
/// that nothing registered is lost offline or when the app is closed.
/// Every command keeps its id, and the server answers a repeated id with
/// its first answer, so sending again never registers twice. The clock
/// (start, pause, half-time, full time) is not queued: the server sets its
/// times, so it needs a connection, as before.
library;

import 'package:teamzone_app/src/features/match/match_services.dart';
import 'package:teamzone_app/src/features/match_workspace/analysis_outbox.dart';

abstract final class ReportingCommand {
  static const event = 'event', note = 'note';
}

/// The queue of one match, beside the analysis outbox in the same store.
String reportingQueueKey(String eventId) => 'reporting.$eventId';

/// A new event, to keep and send.
OutboxCommand reportingEvent({
  required String id,
  required String type,
  required int minute,
  String? side,
  String? playerId,
  String? secondaryId,
  Map<String, Object?> detail = const {},
  required DateTime now,
}) => OutboxCommand(
  id: id,
  type: ReportingCommand.event,
  payload: {
    'type': type,
    'minute': minute,
    'side': ?side,
    'player_id': ?playerId,
    'secondary_id': ?secondaryId,
    'detail': detail,
  },
  createdAt: now.toUtc(),
);

/// A new note, to keep and send.
OutboxCommand reportingNote({
  required String id,
  required int minute,
  required String text,
  required DateTime now,
}) => OutboxCommand(
  id: id,
  type: ReportingCommand.note,
  payload: {'minute': minute, 'text': text},
  createdAt: now.toUtc(),
);

/// A waiting command as the event list shows a fact, marked `pending`.
Map<String, dynamic> pendingFact(OutboxCommand command) {
  final payload = command.payload;
  final note = command.type == ReportingCommand.note;
  return {
    'id': 'pending:${command.id}',
    'source_command_id': command.id,
    'fact_type': note ? 'note' : payload['type'],
    'minute': payload['minute'],
    'side': payload['side'],
    'club_person_id': payload['player_id'],
    'secondary_club_person_id': payload['secondary_id'],
    'detail': note
        ? {'text': payload['text']}
        : Map<String, dynamic>.from(payload['detail'] as Map? ?? const {}),
    'state': 'active',
    'pending': true,
  };
}

bool isPendingFact(Map<String, dynamic> fact) => fact['pending'] == true;

/// Whether [error] means the server never answered (no connection, no
/// answer in time), so the same command may be sent again.
bool isNoConnection(Object error) {
  final text = error.toString().toLowerCase();
  return const [
    'socketexception',
    'clientexception',
    'failed host lookup',
    'xmlhttprequest error',
    'failed to fetch',
    'network is unreachable',
    'connection refused',
    'connection reset',
    'connection closed',
    'timeoutexception',
    'authretryablefetchexception',
  ].any(text.contains);
}

/// Sends [command] now; throws what the call throws.
Future<void> sendReportingNow(
  MatchServices match,
  String eventId,
  OutboxCommand command,
) {
  final payload = command.payload;
  return switch (command.type) {
    ReportingCommand.note => match.recordNote(
      command.id,
      eventId,
      (payload['minute'] as num).toInt(),
      payload['text'] as String,
    ),
    _ => match.recordEvent(
      command.id,
      eventId,
      type: payload['type'] as String,
      minute: (payload['minute'] as num).toInt(),
      side: payload['side'] as String?,
      playerId: payload['player_id'] as String?,
      secondaryId: payload['secondary_id'] as String?,
      detail: Map<String, Object?>.from(payload['detail'] as Map? ?? const {}),
    ),
  };
}

/// Sends one waiting command. No answer: try again later. The server's
/// no: [onRejected] hears why, and the command is dropped.
Future<OutboxOutcome> sendReporting(
  MatchServices match,
  String eventId,
  OutboxCommand command, {
  void Function(OutboxCommand command, Object error)? onRejected,
  Duration timeout = const Duration(seconds: 15),
}) async {
  try {
    await sendReportingNow(match, eventId, command).timeout(timeout);
    return OutboxOutcome.delivered;
  } catch (error) {
    if (isNoConnection(error)) return OutboxOutcome.retry;
    onRejected?.call(command, error);
    return OutboxOutcome.rejected;
  }
}
