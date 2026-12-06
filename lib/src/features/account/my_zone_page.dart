part of '../../app/teamzone_app.dart';

/// Min zon (UI-03, docs/implementation/ui-structure.md): everything about
/// yourself in one place, whatever team is active: the profile, your own
/// fees, contracts and trips, your team connections and codes, and the
/// app's settings. Inställningar holds only the app and the account.
class _MyZoneSurface extends StatelessWidget {
  const _MyZoneSurface({
    required this.contextValue,
    required this.contexts,
    required this.roster,
    required this.membership,
    required this.onContextsChanged,
    required this.onOpenOwnProfile,
  });

  final TeamZoneContext contextValue;
  final List<TeamZoneContext> contexts;
  final RosterServices roster;
  final MembershipServices membership;
  final Future<void> Function() onContextsChanged;

  /// The own member page in the active team; null when there is none
  /// (a guardian, or a club-only context).
  final VoidCallback? onOpenOwnProfile;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(strings.feature(text), style: theme.textTheme.titleMedium),
    );
    Widget row({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) => Card(
      child: ListTile(
        key: key,
        leading: Icon(icon),
        title: Text(strings.feature(title)),
        subtitle: Text(strings.feature(subtitle)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
    final router = GoRouter.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.feature('Min zon'))),
      body: SafeArea(
        child: ListView(
          key: const ValueKey('my-zone'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            if (onOpenOwnProfile case final open?)
              row(
                key: const ValueKey('my-zone-profile'),
                icon: Icons.person_outline,
                title: 'Min profil och statistik',
                subtitle:
                    'Dina uppgifter, din närvaro och dina kallelser i laget.',
                onTap: open,
              ),
            row(
              key: const ValueKey('my-zone-settings'),
              icon: Icons.settings_outlined,
              title: 'Inställningar',
              subtitle:
                  'Språk, utseende, kalender, notiser, integritet och konto.',
              onTap: () => router.push(ProductRouteContract.settings),
            ),
            // Mina avgifter for everyone with fees; Mina kontrakt and Mina
            // resor come with the package Styrelse & ekonomi.
            FutureBuilder<PackageAccess>(
              future: ClubPackages.boardEconomy(contextValue.clubId),
              initialData: ClubPackages.known(contextValue.clubId),
              builder: (context, snapshot) {
                final fees = membership is ClubFeesProvider;
                final package = snapshot.data?.visible == true;
                if (!fees && !package) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading('Mitt i klubben'),
                    if (fees)
                      row(
                        key: const ValueKey('my-zone-fees'),
                        icon: Icons.receipt_long_outlined,
                        title: 'Mina avgifter',
                        subtitle:
                            'Medlems- och lagavgifter för dig och dina barn, och hur du betalar.',
                        onTap: () => router.push(ProductRouteContract.fees),
                      ),
                    if (package) ...[
                      row(
                        key: const ValueKey('my-zone-contracts'),
                        icon: Icons.description_outlined,
                        title: 'Mina kontrakt',
                        subtitle: 'Dina avtal med klubben.',
                        onTap: () =>
                            router.push(ProductRouteContract.myContracts),
                      ),
                      row(
                        key: const ValueKey('my-zone-trips'),
                        icon: Icons.directions_car_outlined,
                        title: 'Mina resor',
                        subtitle:
                            'Dina resor till träningar, matcher och möten, och reseersättning från klubben.',
                        onTap: () => router.push(ProductRouteContract.trips),
                      ),
                    ],
                  ],
                );
              },
            ),
            heading('Mina lag och koder'),
            Text(
              strings.feature(
                'Vilka lag och roller du är kopplad till. Har du fått en '
                'inbjudan eller lagkod lägger du till den här.',
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('my-zone-use-code'),
                onPressed: () => _showUseCodeDialog(
                  context,
                  roster: roster,
                  onClaimed: onContextsChanged,
                ),
                icon: const Icon(Icons.vpn_key_outlined),
                label: Text(strings.feature('Använd kod')),
              ),
            ),
            const SizedBox(height: 12),
            if (contexts.isEmpty)
              Text(strings.feature('Du har inga lagkopplingar ännu.'))
            else
              for (final item in contexts)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: Text(item.teamName ?? item.clubName),
                    subtitle: Text(
                      item.teamName == null
                          ? _contextRolesLabel(strings, item)
                          : '${item.clubName} · '
                                '${_contextRolesLabel(strings, item)}',
                    ),
                  ),
                ),
            // attendance-export:hook (temporary laget.se export)
            ...AttendanceExportFeature.teamSettingsEntries(context, contexts),
          ],
        ),
      ),
    );
  }
}
