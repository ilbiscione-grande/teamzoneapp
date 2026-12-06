part of '../../app/teamzone_app.dart';

/// Who sees Laget → Inställningar: those who manage the team or publish
/// for it (UI-01: the team's settings have one home).
bool _canOpenTeamSettings(TeamZoneContext context) =>
    context.can('club.admin') ||
    context.can('team.roster.manage') ||
    context.can('publication.manage');

/// Laget → Inställningar: the team profile, how activities work, leaders
/// and members, and what the team shows publicly. The club's own settings
/// live in Klubben, the person's own in Min zon.
class _TeamSettingsTab extends StatefulWidget {
  const _TeamSettingsTab({
    required this.contextValue,
    required this.contexts,
    required this.roster,
    required this.calendar,
    required this.editorial,
    required this.onOpenRoles,
    required this.onOpenInvitations,
    required this.onOpenApplications,
    required this.onProfileChanged,
  });

  final TeamZoneContext contextValue;
  final List<TeamZoneContext> contexts;
  final RosterServices roster;
  final CalendarServices calendar;
  final EditorialServices editorial;
  final VoidCallback onOpenRoles;
  final Future<void> Function() onOpenInvitations;
  final Future<void> Function() onOpenApplications;

  /// The overview shows the profile, so it reloads after a save.
  final VoidCallback onProfileChanged;

  @override
  State<_TeamSettingsTab> createState() => _TeamSettingsTabState();
}

class _TeamSettingsTabState extends State<_TeamSettingsTab> {
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final value = widget.contextValue;
    final teamId = value.teamId!;
    final canManage =
        value.can('club.admin') || value.can('team.roster.manage');
    final canPublish = value.can('publication.manage');
    // The club's communicators publish from Klubben → Kommunikation.
    final publishesInClub = canPublish && _canOpenClub(value, widget.contexts);
    // The tiles paint their ink on this, not on the page's background.
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        key: const ValueKey('team-settings'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (canManage) ...[
            _TeamSectionHeader(title: strings.feature('Laget')),
            ListTile(
              key: const ValueKey('team-settings-profile'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.edit_outlined),
              title: Text(strings.feature('Lagprofil')),
              subtitle: Text(
                strings.feature(
                  'Lagbild, presentation, idrott och matchformat.',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _editTeamProfile,
            ),
          ],
          // Each shows itself only to those who may change it.
          _TeamEventSettingsTile(calendar: widget.calendar, teamId: teamId),
          _TeamCallupVisibilityTile(calendar: widget.calendar, teamId: teamId),
          if (canManage) ...[
            _TeamSectionHeader(title: strings.feature('Ledare och medlemmar')),
            ListTile(
              key: const ValueKey('team-settings-roles'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.shield_outlined),
              title: Text(strings.feature('Ledare och roller')),
              subtitle: Text(
                strings.feature(
                  'Lägg till ledare, även dig själv eller klubbens befintliga ledare.',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onOpenRoles,
            ),
            ListTile(
              key: const ValueKey('team-settings-invitations'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.mark_email_unread_outlined),
              title: Text(strings.feature('Inbjudningar och lagkoder')),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onOpenInvitations,
            ),
            ListTile(
              key: const ValueKey('team-settings-applications'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.how_to_reg_outlined),
              title: Text(strings.feature('Medlemsansökningar')),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onOpenApplications,
            ),
          ],
          if (canManage || canPublish) ...[
            _TeamSectionHeader(title: strings.feature('Publikt')),
            if (!publishesInClub)
              ListTile(
                key: const ValueKey('team-settings-public-page'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.public),
                title: Text(strings.feature('Publik lagsida')),
                subtitle: Text(
                  strings.feature(
                    'Ansök om lagsida, webbadress och vad som visas publikt.',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    GoRouter.of(context).push(ProductRouteContract.publication),
              ),
            ListTile(
              key: const ValueKey('team-settings-public-events'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_available_outlined),
              title: Text(strings.feature('Publika aktiviteter')),
              subtitle: Text(
                strings.feature('Publika matcher, resultat och träningstider'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _TeamEventVisibilitySurface(
                    teamId: teamId,
                    teamName: value.teamName ?? value.clubName,
                    editorial: widget.editorial,
                  ),
                ),
              ),
            ),
            if (canPublish && !publishesInClub)
              ListTile(
                key: const ValueKey('team-settings-news'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.newspaper_outlined),
                title: Text(strings.feature('Nyhetsredaktion')),
                subtitle: Text(
                  strings.feature('Skriv och publicera lagets nyheter.'),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    GoRouter.of(context).push(ProductRouteContract.editorial),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _editTeamProfile() async {
    final teamId = widget.contextValue.teamId;
    if (teamId == null) return;
    final strings = AppStrings.of(context);
    try {
      final value = await widget.roster
          .getTeamProfileEdit(teamId: teamId)
          .timeout(const Duration(seconds: 15));
      TeamRoles? roles;
      try {
        roles = await widget.roster
            .listTeamRoles(clubId: widget.contextValue.clubId, teamId: teamId)
            .timeout(const Duration(seconds: 15));
      } catch (error) {
        AppErrors.caught('team_settings_tab._editTeamProfile', error);
      }
      TeamMatchFormat? matchFormat;
      try {
        matchFormat = await widget.roster.getTeamMatchFormat(teamId);
      } catch (error) {
        AppErrors.caught('team_settings_tab._editTeamProfile', error);
      }
      if (!mounted) return;
      final sportKey = _newUuid();
      final formatKey = _newUuid();
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _TeamProfileEditDialog(
          value: value,
          initialSport: roles?.sport,
          matchFormat: matchFormat,
          onMatchFormatSave: matchFormat?.canEdit == true
              ? (format) => widget.roster.setTeamMatchFormat(
                  teamId: teamId,
                  format: format,
                  idempotencyKey: formatKey,
                )
              : null,
          onSportSave: roles?.canSetSport == true
              ? (sport) => widget.roster.setTeamSport(
                  clubId: widget.contextValue.clubId,
                  teamId: teamId,
                  sport: sport,
                  idempotencyKey: sportKey,
                )
              : null,
          onSave:
              ({
                required teamType,
                required ageClass,
                required summary,
                required imageBytes,
                required imageMimeType,
                required removeImage,
              }) async {
                String? stagedImageId;
                if (imageBytes != null && imageMimeType != null) {
                  stagedImageId = await widget.roster.uploadTeamImage(
                    teamId: teamId,
                    mimeType: imageMimeType,
                    bytes: imageBytes,
                    idempotencyKey: _newUuid(),
                  );
                }
                return widget.roster.updateTeamProfile(
                  teamId: teamId,
                  teamType: teamType,
                  ageClass: ageClass,
                  summary: summary,
                  imageAction: stagedImageId != null
                      ? 'replace'
                      : removeImage
                      ? 'remove'
                      : 'keep',
                  stagedImageId: stagedImageId,
                  expectedRevision: value.revision,
                  idempotencyKey: _newUuid(),
                );
              },
        ),
      );
      if (saved == true && mounted) widget.onProfileChanged();
    } catch (error) {
      AppErrors.caught('team_settings_tab._editTeamProfile', error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(strings.feature('Lagprofilen kunde inte laddas.')),
          ),
        );
      }
    }
  }
}
