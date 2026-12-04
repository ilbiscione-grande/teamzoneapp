part of '../../app/teamzone_app.dart';

/// Arbetsytor: the leaders' hub for the modules (decision package 11):
/// Match, Säsongsplanering, Träning and Spelarutveckling. It opens what already
/// exists and lists the modules with the club's access to them, from the
/// server; a module still being built says so rather than pretending.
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

  @override
  Widget build(BuildContext context) {
    final contextValue = widget.contextValue;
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
        Text(
          strings.feature(
            'Ledarnas verktyg samlade på ett ställe. Fler arbetsytor kommer.',
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            key: const Key('workspace-development'),
            leading: const Icon(Icons.trending_up_outlined),
            title: Text(strings.destination(ProductRouteContract.development)),
            subtitle: Text(strings.feature('Spelarnas utveckling och mål')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => widget.onNavigate(ProductRouteContract.development),
          ),
        ),
        if (contextValue.can('event.manage') ||
            contextValue.can('event.attendance.manage'))
          Card(
            child: ListTile(
              key: const Key('workspace-statistics'),
              leading: const Icon(Icons.query_stats_outlined),
              title: Text(strings.feature('Lagstatistik')),
              subtitle: Text(
                strings.feature('Närvaro, svar och aktiviteter över tid'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  widget.onNavigate(ProductRouteContract.teamStatistics),
            ),
          ),
        const SizedBox(height: 24),
        Text(strings.feature('Moduler'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        FutureBuilder<TeamModules>(
          future: _modules,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(strings.feature('Modulerna kunde inte hämtas.'));
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            // The app's own modules; a web tool's link shows where it is used.
            final modules = [
              for (final module in snapshot.data!.modules)
                if (module.key.startsWith('module.')) module,
            ];
            return Column(
              children: [
                for (final module in modules)
                  ListTile(
                    key: Key('workspace-module-${module.key}'),
                    enabled: _opener(module) != null,
                    onTap: _opener(module),
                    leading: Icon(_icons[module.key] ?? Icons.widgets_outlined),
                    title: Text(strings.moduleTitle(module.key, module.title)),
                    subtitle: Text(
                      _opener(module) != null
                          ? strings.moduleDescription(
                              module.key,
                              module.description,
                            )
                          : '${strings.moduleDescription(module.key, module.description)}. ${strings.feature('Byggs nu.')}',
                    ),
                    trailing: Chip(
                      label: Text(strings.feature(_status(module))),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
