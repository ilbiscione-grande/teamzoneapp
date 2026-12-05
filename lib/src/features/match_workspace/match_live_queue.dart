part of '../../app/teamzone_app.dart';

/// Rapportering's queue (see reporting_queue.dart): a new event is kept on
/// the device before it is sent, shows at once in the list marked as
/// waiting, and goes out by itself when there is a connection again, also
/// after the app was closed. Taken back (Ångra, Ta bort) while it waits, it
/// is never sent.
mixin _LiveQueueState on State<_MatchLiveView> {
  late final Outbox _queue = Outbox(
    const SharedPreferencesAnalysisStore(),
    reportingQueueKey(_eventId),
  );
  Timer? _queueRetry;

  /// Why the server said no to waiting events, for the banner.
  String? _queueRejected;

  String get _eventId;
  Future<void> _refresh();
  Future<bool> _run(Future<void> Function() action);

  /// The waiting events as facts, after the server's.
  List<Map<String, dynamic>> get _pendingFacts => [
    for (final command in _queue.commands) pendingFact(command),
  ];

  /// The server's facts with the waiting ones.
  List<Map<String, dynamic>> _withPending(List<Map<String, dynamic>> facts) {
    final pending = _pendingFacts;
    if (pending.isEmpty) return facts;
    final sent = {for (final fact in facts) fact['source_command_id']};
    return [
      ...facts,
      for (final fact in pending)
        if (!sent.contains(fact['source_command_id'])) fact,
    ];
  }

  int get _waiting => _queue.length;

  Future<void> _openQueue() async {
    try {
      await _queue.load();
    } catch (error) {
      AppErrors.caught('match_live_queue.open', error);
      return;
    }
    if (!mounted) return;
    setState(() {});
    if (_waiting > 0) await _sendQueued();
  }

  void _closeQueue() => _queueRetry?.cancel();

  /// Keeps [command], then sends what waits. False only when the server
  /// said no to it (the banner says why).
  Future<bool> _record(OutboxCommand command) async {
    try {
      await _queue.add(command).timeout(const Duration(seconds: 3));
    } catch (error) {
      // Nothing can be kept on this device: send it now, as without a
      // queue, so it is never lost without a word.
      AppErrors.caught('match_live_queue.keep', error);
      if (!mounted) return false;
      return _run(() => sendReportingNow(widget.match, _eventId, command));
    }
    if (!mounted) return false;
    setState(() => _queueRejected = null);
    final flush = await _sendQueued();
    return !flush.rejected.any((item) => item.id == command.id);
  }

  /// Sends what waits, in order; without an answer, again in 15 seconds.
  Future<OutboxFlush> _sendQueued() async {
    _queueRetry?.cancel();
    String? reason;
    final flush = await _queue.flush(
      (command) => sendReporting(
        widget.match,
        _eventId,
        command,
        onRejected: (_, error) {
          AppErrors.caught('match_live_queue.send', error);
          reason = _rejectionText(error);
        },
      ),
    );
    if (!mounted) return flush;
    if (flush.stalled) {
      _queueRetry = Timer(const Duration(seconds: 15), () {
        if (mounted) unawaited(_sendQueued());
      });
    }
    setState(() {
      if (flush.rejected.isNotEmpty) {
        _queueRejected =
            '${flush.rejected.length == 1 ? 'En händelse' : '${flush.rejected.length} händelser'} '
            'kunde inte sparas: ${reason ?? 'servern sa nej.'}';
      }
    });
    if (flush.delivered > 0 || flush.rejected.isNotEmpty) await _refresh();
    return flush;
  }

  static String _rejectionText(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('42501') || text.contains('permission denied')) {
      return 'du saknar behörighet att ändra matchen.';
    }
    if (text.contains('match_not_live')) return 'matchen är inte startad.';
    if (text.contains('result_locked')) {
      return 'resultatet är redan fastställt.';
    }
    if (text.contains('frozen') || text.contains('member')) {
      return 'spelaren finns inte i matchtruppen.';
    }
    return 'servern sa nej.';
  }

  /// Takes back a waiting event; false when it was already sent.
  Future<bool> _takeBack(String commandId) async {
    final removed = await _queue.remove(commandId);
    if (mounted) setState(() {});
    return removed;
  }

  /// A waiting event tapped in the list: it can only be taken back.
  Future<void> _openPending(Map<String, dynamic> fact) async {
    final strings = AppStrings.of(context);
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          strings.isSwedish ? 'Väntar på nät' : 'Waiting for a connection',
        ),
        content: Text(
          strings.isSwedish
              ? 'Händelsen är sparad på enheten och skickas när det finns nät. '
                    'Den kan ändras när den har skickats.'
              : 'The event is saved on this device and is sent when there '
                    'is a connection. It can be changed once it is sent.',
        ),
        actions: [
          TextButton(
            key: const Key('live-pending-remove'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.isSwedish ? 'Ta bort' : 'Remove'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.isSwedish ? 'Behåll' : 'Keep'),
          ),
        ],
      ),
    );
    if (remove == true) {
      await _takeBack(fact['source_command_id'] as String);
    }
  }

  /// The banner over the buttons while events wait or were refused.
  List<Widget> _queueBanners(BuildContext context) {
    final strings = AppStrings.of(context);
    return [
      if (_waiting > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: MaterialBanner(
            key: const Key('live-queue-waiting'),
            leading: const Icon(Icons.cloud_upload_outlined),
            content: Text(
              strings.isSwedish
                  ? '${_waiting == 1 ? '1 händelse väntar' : '$_waiting händelser väntar'} '
                        'på nät. Den är sparad på enheten och skickas av sig själv.'
                  : '$_waiting waiting for a connection. Saved on this '
                        'device; sent by itself.',
            ),
            actions: [
              TextButton(
                key: const Key('live-queue-send'),
                onPressed: () => unawaited(_sendQueued()),
                child: Text(strings.isSwedish ? 'Skicka nu' : 'Send now'),
              ),
            ],
          ),
        ),
      if (_queueRejected case final text?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: MaterialBanner(
            key: const Key('live-queue-rejected'),
            leading: const Icon(Icons.error_outline),
            content: Text(text),
            actions: [
              TextButton(
                onPressed: () => setState(() => _queueRejected = null),
                child: Text(strings.feature('Stäng')),
              ),
            ],
          ),
        ),
    ];
  }
}
