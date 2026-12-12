part of '../../app/teamzone_app.dart';

/// What Hem needs from the shell for Att göra.
typedef _HomeTodo = ({
  Future<AssistantTaskSnapshot> Function() load,
  Future<void> Function(AssistantTask task) onOpen,
  VoidCallback onShowAll,
  Object? refreshToken,
});

/// Hem's Att göra (UI step 6, "en sak – ett hem"): the assistant's current
/// tasks as rows, the important and the soonest first. Each row opens the
/// function's own home the way the assistant does; Hem holds no shortcuts
/// of its own. Nothing shows while loading or when the tasks cannot be read:
/// the assistant reports read errors itself.
class _HomeTodoSection extends StatefulWidget {
  const _HomeTodoSection({
    required this.load,
    required this.onOpen,
    required this.onShowAll,
    required this.refreshToken,
  });
  final Future<AssistantTaskSnapshot> Function() load;
  final Future<void> Function(AssistantTask task) onOpen;
  final VoidCallback onShowAll;

  /// A new value reloads the tasks (another context, a handled task).
  final Object? refreshToken;

  /// Rows shown before "Visa alla".
  static const shown = 5;

  @override
  State<_HomeTodoSection> createState() => _HomeTodoSectionState();
}

class _HomeTodoSectionState extends State<_HomeTodoSection> {
  late Future<List<AssistantTask>> _tasks = _load();

  Future<List<AssistantTask>> _load() async {
    try {
      final snapshot = await widget.load();
      final active = [
        for (final task in snapshot.tasks)
          if (task.task.assistantStatus == 'active') task,
      ];
      final far = DateTime(9999);
      active.sort((a, b) {
        if (a.isImportant != b.isImportant) return a.isImportant ? -1 : 1;
        return (a.startsAt ?? far).compareTo(b.startsAt ?? far);
      });
      return active;
    } catch (error) {
      AppErrors.caught('home_todo._load', error);
      return const [];
    }
  }

  @override
  void didUpdateWidget(covariant _HomeTodoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _tasks = _load();
    }
  }

  Future<void> _open(AssistantTask task) async {
    await widget.onOpen(task);
    if (mounted) setState(() => _tasks = _load());
  }

  String _subtitle(BuildContext context, AssistantTask task) {
    final start = task.startsAt?.toLocal();
    if (task.isClubDuty || start == null) {
      return assistantTaskExplanation(context, task);
    }
    final material = MaterialLocalizations.of(context);
    return [
      ?task.eventTitle,
      '${material.formatShortDate(start)} '
          '${material.formatTimeOfDay(TimeOfDay.fromDateTime(start))}',
    ].join(' · ');
  }

  IconData _icon(AssistantTask task) => task.isImportant
      ? Icons.priority_high
      : task.isInbox
      ? Icons.inbox_outlined
      : task.isClubDuty
      ? Icons.task_alt_outlined
      : Icons.event_outlined;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    return FutureBuilder<List<AssistantTask>>(
      future: _tasks,
      builder: (context, snapshot) {
        final tasks = snapshot.data;
        if (tasks == null) return const SizedBox.shrink();
        final shown = tasks.take(_HomeTodoSection.shown).toList();
        return Column(
          key: const ValueKey('home-todo'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Text(
                strings.feature('Att göra'),
                style: theme.textTheme.titleLarge,
              ),
            ),
            Card(
              child: tasks.isEmpty
                  ? ListTile(
                      key: const ValueKey('home-todo-empty'),
                      leading: const Icon(Icons.check_circle_outline),
                      title: Text(strings.feature('Inget att göra just nu')),
                    )
                  : Column(
                      children: [
                        for (final task in shown)
                          ListTile(
                            key: ValueKey('home-todo-${task.key}'),
                            leading: Icon(
                              _icon(task),
                              color: task.isImportant
                                  ? theme.colorScheme.error
                                  : null,
                            ),
                            title: Text(assistantTaskTitle(context, task)),
                            subtitle: Text(
                              _subtitle(context, task),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(task),
                          ),
                        if (tasks.length > shown.length)
                          ListTile(
                            key: const ValueKey('home-todo-all'),
                            title: Text(
                              '${strings.feature('Visa alla')} (${tasks.length})',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: widget.onShowAll,
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
          ],
        );
      },
    );
  }
}
