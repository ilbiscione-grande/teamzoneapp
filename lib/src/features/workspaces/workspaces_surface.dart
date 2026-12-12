part of '../../app/teamzone_app.dart';

/// Tränarzonen (UI-02, was Arbetsytor): the leaders' home for the packages
/// (decision package 11) – Match, Säsongsplanering, Träning and
/// Spelarutveckling, the club's own first – and the tools Tacticsboard and
/// Turneringar. It opens what already exists and shows the club's access to
/// each package, from the server; one still being built says so.
class _WorkspacesSurface extends StatefulWidget {
  const _WorkspacesSurface({
    required this.contextValue,
    required this.modules,
    required this.calendar,
    required this.roster,
    required this.match,
    required this.onNavigate,
    this.openModule,
  });
  final TeamZoneContext contextValue;
  final ModuleServices modules;
  final CalendarServices calendar;
  final RosterServices roster;
  final MatchServices match;
  final ValueChanged<String> onNavigate;

  /// A module to open at once (`team_development`), as from the assistant.
  final String? openModule;

  @override
  State<_WorkspacesSurface> createState() => _WorkspacesSurfaceState();
}

class _WorkspacesSurfaceState extends State<_WorkspacesSurface> {
  late Future<TeamModules> _modules = _load();

  @override
  void initState() {
    super.initState();
    _openRequested();
  }

  /// Opens `?module=` at once, as from the drawer or the assistant: the
  /// Team Development Plan directly, the others when the club has them.
  /// Closing it clears the link, so the same link opens it again.
  void _openRequested() {
    final key = widget.openModule;
    if (key == null || widget.contextValue.teamId == null) return;
    Future<void> openAndClear(Future<void> Function() open) async {
      await open();
      if (mounted) widget.onNavigate(ProductRouteContract.workspaces);
    }

    if (key == 'team_development') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          openAndClear(
            () => _TeamDevelopmentModule.open(
              context,
              team: widget.contextValue,
              services: widget.modules.teamDevelopment,
              calendar: widget.calendar,
              onNavigate: widget.onNavigate,
            ),
          ),
        );
      });
      return;
    }
    unawaited(
      _modules.then((modules) {
        if (!mounted) return;
        final module = modules.modules
            .where((item) => item.key == 'module.$key')
            .firstOrNull;
        final open = module == null ? null : _opener(module);
        if (open != null) unawaited(openAndClear(open));
      }),
    );
  }

  Future<TeamModules> _load() {
    final teamId = widget.contextValue.teamId;
    return teamId == null
        ? Future.value(const TeamModules())
        : widget.modules.getTeamModules(teamId: teamId);
  }

  @override
  void didUpdateWidget(covariant _WorkspacesSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contextValue.teamId != widget.contextValue.teamId) {
      _modules = _load();
    }
    if (oldWidget.openModule != widget.openModule) _openRequested();
  }

  static const _icons = {
    'module.match_workspace': Icons.sports_soccer_outlined,
    'module.team_development': Icons.event_note_outlined,
    'module.training': Icons.fitness_center_outlined,
    'module.player_development': Icons.trending_up_outlined,
  };

  /// The modules built so far open their page; the rest are still being built.
  Future<void> Function()? _opener(ModuleInfo module) {
    final teamId = widget.contextValue.teamId;
    if (!module.open || teamId == null) return null;
    return switch (module.key) {
      'module.match_workspace' => () => _MatchModule.open(
        context,
        team: widget.contextValue,
        calendar: widget.calendar,
        roster: widget.roster,
        match: widget.match,
      ),
      'module.training' => () => _TrainingModule.open(
        context,
        team: widget.contextValue,
        calendar: widget.calendar,
      ),
      'module.team_development' => () => _TeamDevelopmentModule.open(
        context,
        team: widget.contextValue,
        services: widget.modules.teamDevelopment,
        calendar: widget.calendar,
        onNavigate: widget.onNavigate,
      ),
      // Its players need Känsliga spelaruppgifter; the page says so.
      'module.player_development' => () => _PlayerDevelopmentModule.open(
        context,
        team: widget.contextValue,
      ),
      _ => null,
    };
  }

  /// The club's access in words: open in beta, bought, read-only once
  /// ended, or not included.
  static String _status(ModuleInfo module) => switch (module.access) {
    'write' when module.beta => 'Beta',
    'write' => 'Ingår',
    'read_only' => 'Skrivskyddad',
    _ => 'Ingår inte',
  };

  /// Bought or open packages first, then read-only, then the rest.
  static int _rank(ModuleInfo module) => switch (module.access) {
    'write' => 0,
    'read_only' => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          strings.destination(ProductRouteContract.workspaces),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(strings.feature('Lagets paket och ledarnas verktyg.')),
        const SizedBox(height: 24),
        Text(strings.feature('Paket'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        FutureBuilder<TeamModules>(
          future: _modules,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(strings.feature('Modulerna kunde inte hämtas.'));
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            // The app's own packages; Tacticsboard is a tool below.
            final modules = [
              for (final module in snapshot.data!.modules)
                if (module.key.startsWith('module.')) module,
            ]..sort((a, b) => _rank(a).compareTo(_rank(b)));
            return Column(
              children: [
                for (final module in modules)
                  Card(
                    child: ListTile(
                      key: Key('workspace-module-${module.key}'),
                      enabled: _opener(module) != null,
                      onTap: _opener(module),
                      leading: Icon(
                        _icons[module.key] ?? Icons.widgets_outlined,
                      ),
                      title: Text(
                        strings.moduleTitle(module.key, module.title),
                      ),
                      // The status sits under the text, not as a trailing
                      // chip that a narrow tile cannot hold.
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _opener(module) != null
                                ? strings.moduleDescription(
                                    module.key,
                                    module.description,
                                  )
                                : '${strings.moduleDescription(module.key, module.description)}. ${strings.feature('Byggs nu.')}',
                          ),
                          const SizedBox(height: 4),
                          Chip(
                            label: Text(strings.feature(_status(module))),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Text(strings.feature('Verktyg'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        // Tacticsboard lives in Webtools; the same account signs in there.
        Card(
          child: ListTile(
            key: const Key('workspace-tool-tacticsboard'),
            leading: const Icon(Icons.draw_outlined),
            title: const Text('Tacticsboard'),
            subtitle: Text(
              strings.feature('Rita övningar och taktik. Öppnas i webben.'),
            ),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => widget.onNavigate(_tacticsboardUrl),
          ),
        ),
        if (widget.contextValue.can('event.manage'))
          Card(
            child: ListTile(
              key: const Key('workspace-tool-tournaments'),
              leading: const Icon(Icons.emoji_events_outlined),
              title: Text(strings.feature('Turneringar')),
              subtitle: Text(
                strings.feature('Lagets turneringar och att hitta nya.'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onNavigate(_tournamentsRoute),
            ),
          ),
      ],
    );
  }
}
