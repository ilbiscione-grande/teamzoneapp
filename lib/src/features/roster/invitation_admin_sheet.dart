part of '../../app/teamzone_app.dart';

// Inbjudningar och lagkoder: the leader's sheet for targeted, guardian and
// team-code invitations. With an address, TeamZone makes, issues and mails
// the invitation itself (invitation-email, mode issue) and the leader never
// sees that code, so the recipient creates an account straight from it. The
// leader can still make a separate code to share by hand.

class _InvitationAdminSheet extends StatefulWidget {
  const _InvitationAdminSheet({
    required this.contextValue,
    required this.roster,
    required this.people,
    this.initialPersonId,
  });
  final TeamZoneContext contextValue;
  final RosterServices roster;
  final List<RosterPersonSummary> people;
  // Set when opened directly from a player's profile: jumps straight to the
  // targeted-invite form with this person preselected instead of the menu.
  final String? initialPersonId;
  @override
  State<_InvitationAdminSheet> createState() => _InvitationAdminSheetState();
}

enum _InviteStep { menu, list, form, confirm }

enum _InviteKind { targeted, guardian, teamCode }

class _InvitationAdminSheetState extends State<_InvitationAdminSheet> {
  late Future<List<InvitationAdminItem>> _load = _reload();
  bool _pending = false;

  var _step = _InviteStep.menu;
  _InviteKind? _kind;
  String? _createdToken;

  // Bjud in spelare eller ledare (targeted invitation).
  String? _targetedPersonId;
  String _targetedEmail = '';
  String? _targetedEmailError;
  final _targetedEmailField = TextEditingController();
  // Whether the address field still holds what was prefilled (or nothing):
  // a typed address is never replaced when another person is picked.
  bool _targetedEmailTyped = false;

  // Koppla vårdnadshavare (guardian invitation). The invitation is mailed
  // only to the guardian's registered e-mail.
  String? _guardianPersonId;
  String? _guardianChildId;
  String? _guardianEmail;
  bool _guardianEmailLoading = false;

  // Skapa lagkod (team code).
  String _teamCodeRole = 'player';

  // Mailing the created invitation (targeted and guardian): TeamZone made
  // and mailed it, and the leader has no code unless they ask for one.
  bool _mailed = false;
  String? _emailTo;
  InvitationEmailOutcome? _emailOutcome;
  bool _emailSending = false;

  // Former/archived roster people (assignmentState != 'active') can't
  // sensibly claim an identity, be called up as a guardian, or represent
  // another team — every person picker in this sheet stays scoped to the
  // active roster only.
  List<RosterPersonSummary> get _activePeople => widget.people
      .where((person) => person.assignmentState == 'active')
      .toList(growable: false);

  // A targeted invite claims a roster identity — pointless (and refused by
  // the server as a conflict once redeemed) for someone who already has an
  // account linked to it. Guardian invites don't use this: an
  // already-claimed guardian legitimately gets invited again for a second
  // child, so _guardianCandidates stays on _activePeople.
  List<RosterPersonSummary> get _invitablePeople {
    final players = _activePeople
        .where((person) => !person.accountLinked)
        .toList();
    final ids = {for (final person in players) person.id};
    return [
      ...players,
      ..._leaders.where((leader) => !ids.contains(leader.id)),
    ];
  }

  // The team's leaders without an account. A person added as a leader only
  // is not in the squad list but can be invited like a player.
  List<RosterPersonSummary> _leaders = const [];
  Set<String> get _leaderIds => {for (final leader in _leaders) leader.id};

  @override
  void initState() {
    super.initState();
    _openInitialPerson();
    unawaited(_loadLeaders());
  }

  void _openInitialPerson() {
    final initialPersonId = widget.initialPersonId;
    if (initialPersonId != null &&
        _step == _InviteStep.menu &&
        _invitablePeople.any((person) => person.id == initialPersonId)) {
      _kind = _InviteKind.targeted;
      _step = _InviteStep.form;
      _targetedPersonId = initialPersonId;
      _prefillTargetedEmail(initialPersonId);
    }
  }

  Future<void> _loadLeaders() async {
    final teamId = widget.contextValue.teamId;
    if (teamId == null) return;
    List<RosterPersonSummary> leaders;
    try {
      leaders = await widget.roster
          .listInvitableTeamLeaders(
            clubId: widget.contextValue.clubId,
            teamId: teamId,
          )
          .timeout(const Duration(seconds: 15));
    } catch (error) {
      AppErrors.caught('invitation_admin_sheet._loadLeaders', error);
      return;
    }
    if (!mounted || leaders.isEmpty) return;
    setState(() {
      _leaders = leaders;
      _openInitialPerson();
      // The targeted form opened before the leaders arrived with nobody to
      // pick: pick the first now.
      if (_kind == _InviteKind.targeted &&
          _step == _InviteStep.form &&
          _targetedPersonId == null &&
          _invitablePeople.isNotEmpty) {
        _targetedPersonId = _invitablePeople.first.id;
        _prefillTargetedEmail(_targetedPersonId);
      }
    });
  }

  @override
  void dispose() {
    _targetedEmailField.dispose();
    super.dispose();
  }

  // Fills the address with the person's registered e-mail unless the leader
  // has typed one.
  Future<void> _prefillTargetedEmail(String? personId) async {
    if (personId == null) return;
    String? email;
    try {
      email = await widget.roster.invitationContactEmail(personId: personId);
    } catch (error) {
      AppErrors.caught('invitation_admin_sheet._prefillTargetedEmail', error);
    }
    if (!mounted || _targetedPersonId != personId || _targetedEmailTyped) {
      return;
    }
    setState(() {
      _targetedEmailField.text = email ?? '';
      _targetedEmail = email ?? '';
      _targetedEmailError = null;
    });
  }

  Future<void> _loadGuardianEmail() async {
    final guardianId = _guardianPersonId;
    final childId = _guardianChildId;
    if (guardianId == null || childId == null) {
      setState(() => _guardianEmail = null);
      return;
    }
    setState(() {
      _guardianEmail = null;
      _guardianEmailLoading = true;
    });
    String? email;
    try {
      email = await widget.roster.invitationContactEmail(
        personId: guardianId,
        childPersonId: childId,
      );
    } catch (error) {
      AppErrors.caught('invitation_admin_sheet._loadGuardianEmail', error);
    }
    if (!mounted ||
        _guardianPersonId != guardianId ||
        _guardianChildId != childId) {
      return;
    }
    setState(() {
      _guardianEmail = email;
      _guardianEmailLoading = false;
    });
  }

  List<RosterPersonSummary> get _children => _activePeople
      .where((person) => person.safeguardingRequired)
      .toList(growable: false);

  List<RosterPersonSummary> get _guardianCandidates => _activePeople
      .where((person) => person.id != _guardianChildId)
      .toList(growable: false);

  Future<List<InvitationAdminItem>> _reload() => widget.roster
      .listInvitationAdmin(
        clubId: widget.contextValue.clubId,
        teamId: widget.contextValue.teamId!,
      )
      .timeout(const Duration(seconds: 15));

  void _refresh() => setState(() {
    _load = _reload();
  });

  void _openForm(_InviteKind kind) {
    setState(() {
      _kind = kind;
      _step = _InviteStep.form;
      switch (kind) {
        case _InviteKind.targeted:
          _targetedPersonId = _invitablePeople.isEmpty
              ? null
              : _invitablePeople.first.id;
          _targetedEmail = '';
          _targetedEmailField.clear();
          _targetedEmailTyped = false;
          _targetedEmailError = null;
        case _InviteKind.guardian:
          final children = _children;
          _guardianChildId = children.isEmpty ? null : children.first.id;
          final guardians = _guardianCandidates;
          _guardianPersonId = guardians.isEmpty ? null : guardians.first.id;
        case _InviteKind.teamCode:
          _teamCodeRole = 'player';
      }
    });
    switch (kind) {
      case _InviteKind.targeted:
        _prefillTargetedEmail(_targetedPersonId);
      case _InviteKind.guardian:
        _loadGuardianEmail();
      case _InviteKind.teamCode:
        break;
    }
  }

  void _backToMenu() => setState(() {
    _step = _InviteStep.menu;
    _kind = null;
    _createdToken = null;
    _mailed = false;
    _emailTo = null;
    _emailOutcome = null;
  });

  // The address the created invitation is mailed to; null for a team code
  // or a guardian without a registered e-mail.
  String? get _mailRecipient => switch (_kind) {
    _InviteKind.targeted => _targetedEmail.trim(),
    _InviteKind.guardian => _guardianEmail,
    _ => null,
  };

  // TeamZone makes, issues and mails the invitation. Sending again makes a
  // new one (the code was never kept).
  Future<void> _issueMailed() async {
    final email = _emailTo;
    final kind = _kind;
    if (email == null || kind == null || _emailSending) return;
    setState(() {
      _emailSending = true;
      _emailOutcome = null;
    });
    var outcome = InvitationEmailOutcome.failed;
    try {
      outcome = await widget.roster
          .issueMailedInvitation(
            kind: kind == _InviteKind.guardian ? 'guardian' : 'targeted',
            personId: kind == _InviteKind.guardian
                ? _guardianPersonId!
                : _targetedPersonId!,
            childPersonId: kind == _InviteKind.guardian
                ? _guardianChildId
                : null,
            email: email,
          )
          .timeout(const Duration(seconds: 30));
    } catch (error) {
      AppErrors.caught('invitation_admin_sheet._issueMailed', error);
    }
    if (!mounted) return;
    setState(() {
      _emailSending = false;
      _emailOutcome = outcome;
    });
    _refresh();
  }

  // A separate code the leader shares by hand. The recipient then verifies
  // the address with Supabase as for any sign-up.
  Future<void> _createShareCode() async {
    if (_pending) return;
    setState(() => _pending = true);
    final token = '${_newUuid()}${_newUuid()}';
    try {
      final shown = await _issueWithToken(token);
      if (mounted) setState(() => _createdToken = shown);
      _refresh();
    } catch (error) {
      AppErrors.caught('invitation_admin_sheet._createShareCode', error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).feature('Inbjudan kunde inte skapas.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  void _backOneStep() => setState(() {
    if (_createdToken != null || _mailed) {
      _backToMenu();
      return;
    }
    _step = switch (_step) {
      _InviteStep.confirm => _InviteStep.form,
      _InviteStep.form => _InviteStep.menu,
      _InviteStep.list => _InviteStep.menu,
      _InviteStep.menu => _InviteStep.menu,
    };
    if (_step == _InviteStep.menu) _kind = null;
  });

  bool get _canAdvanceFromForm => switch (_kind) {
    _InviteKind.targeted => _targetedPersonId != null,
    _InviteKind.guardian =>
      _guardianPersonId != null &&
          _guardianChildId != null &&
          _guardianPersonId != _guardianChildId,
    _InviteKind.teamCode => true,
    null => false,
  };

  void _advanceFromForm() {
    if (_kind == _InviteKind.targeted) {
      final normalized = _targetedEmail.trim();
      final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalized);
      if (!valid) {
        setState(
          () => _targetedEmailError = AppStrings.of(
            context,
          ).feature('Ange en giltig e-postadress.'),
        );
        return;
      }
    }
    if (!_canAdvanceFromForm) return;
    setState(() => _step = _InviteStep.confirm);
  }

  // Issues with a long code and returns the six-character code to show
  // (Sexteckenskod); the long code only if the short one cannot be read.
  Future<String> _issueWithToken(String token) async {
    final String inviteId;
    switch (_kind!) {
      case _InviteKind.targeted:
        inviteId = await widget.roster.issueTargetedInvitation(
          personId: _targetedPersonId!,
          intendedEmail: _targetedEmail.trim(),
          token: token,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 7)),
          idempotencyKey: _newUuid(),
        );
      case _InviteKind.guardian:
        inviteId = await widget.roster.issueGuardianInvitation(
          guardianPersonId: _guardianPersonId!,
          childPersonId: _guardianChildId!,
          token: token,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 7)),
          idempotencyKey: _newUuid(),
        );
      case _InviteKind.teamCode:
        inviteId = await widget.roster.issueTeamCode(
          clubId: widget.contextValue.clubId,
          teamId: widget.contextValue.teamId!,
          requestedRole: _teamCodeRole,
          token: token,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 30)),
          maxUses: 100,
          idempotencyKey: _newUuid(),
        );
    }
    try {
      return await widget.roster.invitationShortCode(inviteId: inviteId);
    } catch (error) {
      AppErrors.caught('invitation_admin_sheet._issueWithToken', error);
      return token;
    }
  }

  Future<void> _confirmCreate() async {
    if (_pending || _kind == null) return;
    final recipient = _mailRecipient;
    if (recipient != null) {
      setState(() {
        _mailed = true;
        _emailTo = recipient;
      });
      await _issueMailed();
      return;
    }
    setState(() => _pending = true);
    final token = '${_newUuid()}${_newUuid()}';
    try {
      final shown = await _issueWithToken(token);
      if (!mounted) return;
      setState(() {
        _createdToken = shown;
        _emailTo = null;
        _emailOutcome = null;
      });
      _refresh();
    } catch (error) {
      AppErrors.caught('roster_surface._confirmCreate', error);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).feature('Inbjudan kunde inte skapas.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _copyCreatedToken() async {
    final token = _createdToken;
    if (token == null) return;
    await Clipboard.setData(ClipboardData(text: token));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.of(context).feature('Inbjudningskoden har kopierats.'),
        ),
      ),
    );
  }

  Future<void> _revoke(InvitationAdminItem item) async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      await widget.roster.revokeInvitation(
        kind: item.kind,
        invitationId: item.id,
        expectedRevision: item.revision,
        idempotencyKey: _newUuid(),
      );
      _refresh();
    } catch (error) {
      AppErrors.caught('roster_surface._revoke', error);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).feature('Inbjudan kunde inte återkallas.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _showTeamCode(InvitationAdminItem item) async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      final code = await widget.roster.revealTeamCode(codeId: item.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppStrings.of(dialogContext).feature('Lagkod')),
          content: SelectableText(code),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppStrings.of(
                        dialogContext,
                      ).feature('Lagkoden har kopierats.'),
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.copy_outlined),
              label: Text(AppStrings.of(dialogContext).feature('Kopiera')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppStrings.of(dialogContext).feature('Stäng')),
            ),
          ],
        ),
      );
    } catch (error) {
      AppErrors.caught('roster_surface._showTeamCode', error);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).feature(
                'Lagkoden kan inte visas. Återkalla den och skapa en ny kod.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _endRelation(InvitationAdminItem item) async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      await widget.roster.endGuardianRelation(
        relationId: item.id,
        expectedRevision: item.revision,
        idempotencyKey: _newUuid(),
      );
      _refresh();
    } catch (error) {
      AppErrors.caught('roster_surface._endRelation', error);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(
                context,
              ).feature('Guardianrelationen kunde inte avslutas.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Widget _stepHeader(String title) => Row(
    children: [
      if (_step != _InviteStep.menu)
        IconButton(
          onPressed: _pending ? null : _backOneStep,
          icon: const Icon(Icons.arrow_back),
          tooltip: AppStrings.of(context).feature('Tillbaka'),
        ),
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
    ],
  );

  Widget _buildMenuStep(BuildContext context) => ListView(
    children: [
      ListTile(
        title: Text(
          AppStrings.of(context).feature('Inbjudningar och lagkoder'),
        ),
        subtitle: Text(
          AppStrings.of(context).feature(
            'Välj vad du vill skapa. Nästa steg förklarar vad som händer '
            'innan något skapas.',
          ),
        ),
      ),
      _BigChoiceCard(
        icon: Icons.person_add_alt_outlined,
        title: AppStrings.of(context).feature('Bjud in spelare eller ledare'),
        subtitle: AppStrings.of(context).feature(
          'TeamZone mejlar en personlig länk till en spelare eller ledare i laget.',
        ),
        onTap: _pending ? null : () => _openForm(_InviteKind.targeted),
      ),
      _BigChoiceCard(
        icon: Icons.family_restroom_outlined,
        title: AppStrings.of(context).feature('Koppla vårdnadshavare'),
        subtitle: AppStrings.of(
          context,
        ).feature('Länka en vuxen till ett barn som redan finns i truppen.'),
        onTap: _pending ? null : () => _openForm(_InviteKind.guardian),
      ),
      _BigChoiceCard(
        icon: Icons.qr_code_outlined,
        title: AppStrings.of(context).feature('Skapa lagkod'),
        subtitle: AppStrings.of(context).feature(
          'En delbar kod som flera kan använda för att ansöka om en roll.',
        ),
        onTap: _pending ? null : () => _openForm(_InviteKind.teamCode),
      ),
      const Divider(),
      ListTile(
        leading: const Icon(Icons.mail_outline),
        title: Text(
          AppStrings.of(context).feature('Aktiva inbjudningar och koder'),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => setState(() => _step = _InviteStep.list),
      ),
    ],
  );

  Widget _buildListStep(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _stepHeader(
        AppStrings.of(context).feature('Aktiva inbjudningar och koder'),
      ),
      Expanded(
        child: FutureBuilder<List<InvitationAdminItem>>(
          future: _load,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return AppLoadingIndicator(
                label: AppStrings.of(context).feature('Laddar inbjudningar'),
              );
            }
            if (!snapshot.hasData) {
              return _StateCard(
                icon: Icons.sync_problem,
                title: AppStrings.of(
                  context,
                ).feature('Inbjudningarna kunde inte laddas'),
                message: AppStrings.of(context).feature('Försök igen.'),
              );
            }
            if (snapshot.data!.isEmpty) {
              return _StateCard(
                icon: Icons.mail_outline,
                title: AppStrings.of(context).feature('Inga inbjudningar'),
                message: AppStrings.of(context).feature(
                  'Skapa en riktad inbjudan, guardianinbjudan eller lagkod.',
                ),
              );
            }
            final active = snapshot.data!
                .where((item) => item.isActive)
                .toList(growable: false);
            final inactive = snapshot.data!
                .where((item) => !item.isActive)
                .toList(growable: false);
            Widget invitationTile(InvitationAdminItem item) => ListTile(
              title: Text(item.subjectName),
              subtitle: item.expiresAt == null
                  ? null
                  : Text(
                      [
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(item.expiresAt!.toLocal()),
                        if (item.emailedAt != null)
                          '${AppStrings.of(context).feature('Mejlad')} '
                              '${MaterialLocalizations.of(context).formatMediumDate(item.emailedAt!.toLocal())}',
                      ].join(' · '),
                    ),
              leading: Chip(
                avatar: Icon(
                  item.isActive
                      ? Icons.schedule_outlined
                      : Icons.history_outlined,
                  size: 18,
                ),
                label: Text(
                  AppStrings.of(context).domainValue(item.displayState),
                ),
              ),
              trailing: item.kind == 'team_code' && item.canRevoke
                  ? Wrap(
                      spacing: 0,
                      children: [
                        IconButton(
                          tooltip: AppStrings.of(context).feature('Visa kod'),
                          onPressed: _pending
                              ? null
                              : () => _showTeamCode(item),
                          icon: const Icon(Icons.visibility_outlined),
                        ),
                        IconButton(
                          tooltip: AppStrings.of(context).feature('Återkalla'),
                          onPressed: _pending ? null : () => _revoke(item),
                          icon: const Icon(Icons.block_outlined),
                        ),
                      ],
                    )
                  : item.canEndRelation
                  ? TextButton(
                      onPressed: _pending ? null : () => _endRelation(item),
                      child: Text(AppStrings.of(context).feature('Avsluta')),
                    )
                  : item.canRevoke
                  ? TextButton(
                      onPressed: _pending ? null : () => _revoke(item),
                      child: Text(AppStrings.of(context).feature('Återkalla')),
                    )
                  : null,
            );
            return ListView(
              children: [
                if (active.isNotEmpty) ...[
                  _InvitationSectionHeader(
                    label: AppStrings.of(
                      context,
                    ).feature('Aktiva inbjudningar'),
                    count: active.length,
                  ),
                  ...active.map(invitationTile),
                ],
                if (inactive.isNotEmpty) ...[
                  _InvitationSectionHeader(
                    label: AppStrings.of(
                      context,
                    ).feature('Tidigare inbjudningar'),
                    count: inactive.length,
                  ),
                  ...inactive.map(invitationTile),
                ],
              ],
            );
          },
        ),
      ),
    ],
  );

  Widget _buildFormStep(BuildContext context) {
    final strings = AppStrings.of(context);
    late final String title;
    late final String explanation;
    late final Widget fields;
    switch (_kind!) {
      case _InviteKind.targeted:
        title = strings.feature('Bjud in spelare eller ledare');
        if (_invitablePeople.isEmpty) {
          explanation = strings.feature(
            'Alla aktiva personer i truppen har redan ett kopplat konto. '
            'Lägg till en ny person i truppen om du vill bjuda in någon '
            'ytterligare.',
          );
          fields = const SizedBox.shrink();
          break;
        }
        explanation = strings.feature(
          'En riktad inbjudan skickas till en specifik person via e-post och '
          'kopplas till en vald rosterpost. Mottagaren öppnar länken, '
          'verifierar sin e-post och kontot binds automatiskt till rätt '
          'person i laget. Länken fungerar en gång och är giltig i 7 dagar. '
          'TeamZone mejlar länken till adressen nedan, som hämtas från '
          'personens registrerade e-post.',
        );
        fields = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _targetedPersonId,
              decoration: InputDecoration(
                labelText: strings.feature('Vem gäller inbjudan?'),
              ),
              items: _invitablePeople
                  .map(
                    (person) => DropdownMenuItem(
                      value: person.id,
                      // The invitation is for the person: the account gets
                      // every role they have in the team.
                      child: Text(switch ((
                        _leaderIds.contains(person.id),
                        _activePeople.any((p) => p.id == person.id),
                      )) {
                        (true, true) =>
                          '${person.displayName} · ${strings.feature('Spelare och ledare')}',
                        (true, false) =>
                          '${person.displayName} · ${strings.feature('Ledare')}',
                        _ => person.displayName,
                      }),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() => _targetedPersonId = value);
                _prefillTargetedEmail(value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('invitation-targeted-email'),
              controller: _targetedEmailField,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              onChanged: (value) => setState(() {
                _targetedEmail = value;
                _targetedEmailTyped = value.trim().isNotEmpty;
                _targetedEmailError = null;
              }),
              decoration: InputDecoration(
                labelText: strings.feature('Mottagarens e-post'),
                errorText: _targetedEmailError,
              ),
            ),
          ],
        );
      case _InviteKind.guardian:
        title = strings.feature('Koppla vårdnadshavare');
        if (_children.isEmpty) {
          explanation = strings.feature(
            'Inga barn i truppen är markerade som i behov av '
            'vårdnadshavarkoppling än. Öppna barnets personuppgifter och slå '
            'på "Behöver vårdnadshavarkoppling" innan du fortsätter här.',
          );
          fields = const SizedBox.shrink();
        } else {
          explanation = strings.feature(
            'En guardian-koppling länkar en vuxen som redan finns i laget '
            'till ett barn som är markerat som i behov av '
            'vårdnadshavarkoppling. Efter att koden använts kan '
            'vårdnadshavaren se information och svara på kallelser för '
            'barnets räkning.',
          );
          fields = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _guardianChildId,
                decoration: InputDecoration(labelText: strings.feature('Barn')),
                items: _children
                    .map(
                      (person) => DropdownMenuItem(
                        value: person.id,
                        child: Text(person.displayName),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _guardianChildId = value;
                    if (_guardianPersonId == value) _guardianPersonId = null;
                    final guardians = _guardianCandidates;
                    _guardianPersonId ??= guardians.isEmpty
                        ? null
                        : guardians.first.id;
                  });
                  _loadGuardianEmail();
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _guardianPersonId,
                decoration: InputDecoration(
                  labelText: strings.feature('Vårdnadshavare'),
                ),
                items: _guardianCandidates
                    .map(
                      (person) => DropdownMenuItem(
                        value: person.id,
                        child: Text(person.displayName),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() => _guardianPersonId = value);
                  _loadGuardianEmail();
                },
              ),
              const SizedBox(height: 12),
              if (_guardianEmailLoading)
                const LinearProgressIndicator()
              else
                Row(
                  children: [
                    Icon(
                      _guardianEmail == null
                          ? Icons.key_outlined
                          : Icons.mark_email_read_outlined,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _guardianEmail == null
                            ? strings.feature(
                                'Ingen e-post är registrerad för '
                                'vårdnadshavaren. Du får en kod att dela själv.',
                              )
                            : '${strings.feature('Inbjudan mejlas till')} '
                                  '${_guardianEmail!}.',
                      ),
                    ),
                  ],
                ),
            ],
          );
        }
      case _InviteKind.teamCode:
        title = strings.feature('Skapa lagkod');
        explanation = strings.feature(
          'En lagkod är en delbar kod som flera personer kan använda för '
          'att ansöka om en vald roll i laget. En behörig ledare granskar '
          'ändå varje ansökan innan personen läggs till. Koden är giltig i '
          '30 dagar och kan användas upp till 100 gånger.',
        );
        fields = DropdownButtonFormField<String>(
          initialValue: _teamCodeRole,
          decoration: InputDecoration(
            labelText: strings.feature('Ansökningsroll'),
          ),
          items: const ['player', 'leader', 'guardian', 'club_functionary']
              .map(
                (value) => DropdownMenuItem(
                  value: value,
                  child: Text(strings.domainValue(value)),
                ),
              )
              .toList(),
          onChanged: (value) =>
              setState(() => _teamCodeRole = value ?? _teamCodeRole),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader(title),
        const SizedBox(height: 8),
        Text(explanation, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        fields,
        const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _backToMenu,
              child: Text(strings.feature('Avbryt')),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _canAdvanceFromForm ? _advanceFromForm : null,
              child: Text(strings.feature('Nästa')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildConfirmStep(BuildContext context) {
    final strings = AppStrings.of(context);
    if (_createdToken != null || _mailed) {
      final mailed = _mailed;
      final sent = _emailOutcome == InvitationEmailOutcome.sent;
      final token = _createdToken;
      final usageHint = switch (_kind!) {
        _InviteKind.teamCode => strings.feature(
          'Dela koden fritt — den kan användas flera gånger fram till '
          'utgångsdatumet.',
        ),
        _ when sent => strings.feature(
          'Kommer mejlet inte fram kan du dela koden själv. Mottagaren '
          'anger den under Min zon → Använd kod.',
        ),
        _ => strings.feature(
          'Dela koden med mottagaren. De klistrar in den under '
          'Min zon → Använd kod.',
        ),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepHeader(
            sent
                ? strings.feature('Inbjudan är skickad')
                : mailed
                ? strings.feature('Inbjudan')
                : strings.feature('Koden är skapad'),
          ),
          const SizedBox(height: 8),
          if (mailed) ...[
            _InvitationEmailStatus(
              email: _emailTo!,
              sending: _emailSending,
              outcome: _emailOutcome,
              onRetry:
                  _emailSending ||
                      _emailOutcome == InvitationEmailOutcome.tooMany
                  ? null
                  : _issueMailed,
            ),
            const SizedBox(height: 16),
            if (sent && token == null)
              Text(
                strings.feature(
                  'Mottagaren skapar sitt konto direkt från länken i mejlet.',
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            if (token == null && !_emailSending) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                key: const ValueKey('invitation-share-code'),
                onPressed: _pending ? null : _createShareCode,
                icon: const Icon(Icons.key_outlined),
                label: Text(strings.feature('Visa en kod att dela själv')),
              ),
            ],
          ],
          if (token != null) ...[
            SelectableText(token),
            const SizedBox(height: 8),
            Text(
              mailed
                  ? strings.feature(
                      'Dela koden med mottagaren. De klistrar in den under '
                      'Min zon → Använd kod.',
                    )
                  : usageHint,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (token != null) ...[
                TextButton.icon(
                  onPressed: _copyCreatedToken,
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(strings.feature('Kopiera')),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton(
                onPressed: _backToMenu,
                child: Text(strings.feature('Klar')),
              ),
            ],
          ),
        ],
      );
    }
    final summary = switch (_kind!) {
      _InviteKind.targeted =>
        '${strings.feature('Du bjuder in')} ${_targetedEmail.trim()} '
            '${strings.feature('att gå med som')} '
            '${_invitablePeople.firstWhere((p) => p.id == _targetedPersonId).displayName}.',
      _InviteKind.guardian =>
        '${strings.feature('Du kopplar')} '
            '${widget.people.firstWhere((p) => p.id == _guardianPersonId).displayName} '
            '${strings.feature('som vårdnadshavare till')} '
            '${widget.people.firstWhere((p) => p.id == _guardianChildId).displayName}.',
      _InviteKind.teamCode =>
        '${strings.feature('Du skapar en lagkod för rollen')} '
            '${strings.domainValue(_teamCodeRole)}.',
    };
    final recipient = _mailRecipient;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader(strings.feature('Bekräfta')),
        const SizedBox(height: 8),
        Text(summary, style: Theme.of(context).textTheme.bodyMedium),
        if (recipient != null) ...[
          const SizedBox(height: 8),
          Text(
            '${strings.feature('TeamZone mejlar inbjudan till')} '
            '$recipient.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _pending ? null : _backOneStep,
              child: Text(strings.feature('Tillbaka')),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _pending ? null : _confirmCreate,
              child: Text(
                recipient != null
                    ? strings.feature('Skapa och skicka')
                    : strings.feature('Bekräfta och skapa'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .88,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: switch (_step) {
        _InviteStep.menu => _buildMenuStep(context),
        _InviteStep.list => _buildListStep(context),
        _InviteStep.form => _buildFormStep(context),
        _InviteStep.confirm => _buildConfirmStep(context),
      },
    ),
  );
}

class _BigChoiceCard extends StatelessWidget {
  const _BigChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 4),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    ),
  );
}

/// Whether TeamZone has mailed the invitation, with a retry.
class _InvitationEmailStatus extends StatelessWidget {
  const _InvitationEmailStatus({
    required this.email,
    required this.sending,
    required this.outcome,
    required this.onRetry,
  });

  final String email;
  final bool sending;
  final InvitationEmailOutcome? outcome;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (sending || outcome == null) {
      return Row(
        children: [
          const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('${strings.feature('Skickar till')} $email …')),
        ],
      );
    }
    final (icon, color, message) = switch (outcome!) {
      InvitationEmailOutcome.sent => (
        Icons.mark_email_read_outlined,
        scheme.primary,
        '${strings.feature('Mejlad till')} $email.',
      ),
      InvitationEmailOutcome.tooMany => (
        Icons.mark_email_unread_outlined,
        scheme.error,
        strings.feature(
          'Inbjudan har redan mejlats flera gånger. Dela koden själv.',
        ),
      ),
      InvitationEmailOutcome.failed || InvitationEmailOutcome.tooSoon => (
        Icons.mark_email_unread_outlined,
        scheme.error,
        strings.feature(
          'Mejlet kunde inte skickas. Försök igen eller dela koden själv.',
        ),
      ),
    };
    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(child: Text(message)),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            child: Text(strings.feature('Skicka igen')),
          ),
      ],
    );
  }
}

class _InvitationSectionHeader extends StatelessWidget {
  const _InvitationSectionHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        Text('$count'),
      ],
    ),
  );
}
