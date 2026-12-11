part of '../../app/teamzone_app.dart';

String? invitationTokenFromUri(Uri? uri) {
  if (uri == null) return null;
  final isInvitePath =
      uri.path == '/invite' ||
      (uri.scheme == 'teamzone' && uri.host == 'app' && uri.path == '/invite');
  if (!isInvitePath) return null;
  final token = uri.queryParameters['token']?.trim();
  if (token == null || token.length < 32 || token.length > 512) return null;
  return token;
}

class _InvitationFlow extends StatefulWidget {
  const _InvitationFlow({
    required this.token,
    required this.authenticated,
    required this.roster,
    required this.onAuthenticate,
    required this.onComplete,
    required this.onCancel,
    this.onSignOut,
    this.takeAutoClaim,
  });

  /// Accept by itself once signed in: the person came back from signing in
  /// or creating an account for this invitation. True at most once per
  /// sign-in, also when the page is built twice (initial route plus /).
  final bool Function()? takeAutoClaim;

  final String token;
  final bool authenticated;
  final RosterServices roster;
  final VoidCallback onComplete, onCancel;

  /// Opens sign-in; the preview says who the invitation is for.
  final ValueChanged<InvitationPreview> onAuthenticate;

  /// Signs out so the invitation can be accepted with another account; the
  /// invitation stays open.
  final Future<void> Function()? onSignOut;

  @override
  State<_InvitationFlow> createState() => _InvitationFlowState();
}

class _InvitationFlowState extends State<_InvitationFlow> {
  late Future<InvitationPreview> _preview = _loadPreview();
  bool _pending = false;
  InvitationClaimResult? _result;
  String? _error;
  bool _autoClaimed = false;

  @override
  void didUpdateWidget(covariant _InvitationFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Signed out or in as someone else: the old answer no longer applies.
    if (oldWidget.authenticated != widget.authenticated) {
      _result = null;
      _autoClaimed = false;
    }
    if (oldWidget.token == widget.token) return;
    _preview = _loadPreview();
    _pending = false;
    _result = null;
    _error = null;
  }

  Future<InvitationPreview> _loadPreview() => widget.roster
      .previewInvitation(token: widget.token)
      .timeout(const Duration(seconds: 15));

  Future<void> _claim() async {
    if (_pending || !widget.authenticated) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      final preview = await _preview;
      if (preview.isGuardian) {
        await widget.roster
            .acceptGuardianInvite(
              token: widget.token,
              idempotencyKey: _newUuid(),
            )
            .timeout(const Duration(seconds: 15));
        if (mounted) widget.onComplete();
        return;
      }
      final result = await widget.roster
          .claimInvitation(token: widget.token, idempotencyKey: _newUuid())
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      setState(() => _result = result);
      if (result.status == InvitationClaimStatus.claimed) widget.onComplete();
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      if (mounted) {
        setState(
          () => _error = AppStrings.of(context).feature(
            'Inbjudan kunde inte accepteras. Kontrollera att den fortfarande gäller.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.feature('Inbjudan')),
        leading: IconButton(
          tooltip: strings.cancel,
          onPressed: widget.onCancel,
          icon: const Icon(Icons.close),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: FutureBuilder<InvitationPreview>(
            future: _preview,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return AppLoadingIndicator(label: strings.loading);
              }
              final preview = snapshot.data;
              if (snapshot.hasError || preview == null || !preview.isValid) {
                return _StateCard(
                  icon: Icons.link_off,
                  title: strings.feature('Inbjudan är inte tillgänglig'),
                  message: strings.feature(
                    'Länken är ogiltig, återkallad eller har gått ut.',
                  ),
                  action: FilledButton(
                    onPressed: () => setState(() => _preview = _loadPreview()),
                    child: Text(strings.retry),
                  ),
                );
              }
              if (widget.authenticated &&
                  !_autoClaimed &&
                  _result == null &&
                  (widget.takeAutoClaim?.call() ?? false)) {
                _autoClaimed = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) unawaited(_claim());
                });
              }
              if (_result?.status == InvitationClaimStatus.reviewRequired &&
                  _result?.reviewReason == 'recipient_mismatch') {
                return _StateCard(
                  icon: Icons.alternate_email,
                  title: strings.feature(
                    'Inbjudan gäller en annan e-postadress',
                  ),
                  message: strings.feature(
                    'Inbjudan skickades till en annan e-postadress än den du är inloggad med. Logga ut och logga in, eller skapa ett konto, med adressen som inbjudan skickades till. Öppna sedan länken i mejlet igen.',
                  ),
                  action: Column(
                    children: [
                      if (widget.onSignOut != null)
                        FilledButton(
                          key: const ValueKey('invitation-sign-out'),
                          onPressed: _pending
                              ? null
                              : () async {
                                  setState(() => _pending = true);
                                  try {
                                    await widget.onSignOut!();
                                  } finally {
                                    if (mounted) {
                                      setState(() {
                                        _pending = false;
                                        _result = null;
                                      });
                                    }
                                  }
                                },
                          child: Text(
                            strings.feature('Logga ut och byt konto'),
                          ),
                        ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: widget.onCancel,
                        child: Text(strings.feature('Avbryt')),
                      ),
                    ],
                  ),
                );
              }
              if (_result?.status == InvitationClaimStatus.reviewRequired &&
                  _result?.reviewReason == 'person_already_linked') {
                return _StateCard(
                  icon: Icons.link,
                  title: strings.feature('Personen har redan ett konto'),
                  message: strings.feature(
                    'Personen i inbjudan är redan kopplad till ett annat konto. Kontakta lagets ledare om det är fel.',
                  ),
                  action: FilledButton(
                    onPressed: widget.onComplete,
                    child: Text(strings.feature('Klart')),
                  ),
                );
              }
              if (_result?.status == InvitationClaimStatus.reviewRequired) {
                return _StateCard(
                  icon: Icons.fact_check_outlined,
                  title: strings.feature('Manuell granskning krävs'),
                  message: strings.feature(
                    'Vi kunde inte koppla inbjudan automatiskt. TeamZone visar inga kontouppgifter medan ärendet granskas.',
                  ),
                  action: FilledButton(
                    onPressed: widget.onComplete,
                    child: Text(strings.feature('Klart')),
                  ),
                );
              }
              return _StateCard(
                icon: Icons.mark_email_read_outlined,
                title: strings.feature('Du har blivit inbjuden'),
                message: [
                  preview.clubName,
                  preview.teamName,
                  preview.personName,
                  if (preview.isGuardian && preview.childName != null)
                    '${strings.feature('Vårdnadshavare till')} ${preview.childName}'
                  else if (preview.rolePackage != null)
                    strings.feature(preview.rolePackage!),
                  preview.expiresAt == null
                      ? null
                      : '${strings.feature('Giltig till')} '
                            '${MaterialLocalizations.of(context).formatMediumDate(preview.expiresAt!.toLocal())}',
                ].whereType<String>().join('\n'),
                action: Column(
                  children: [
                    if (_error != null) ...[
                      Semantics(liveRegion: true, child: Text(_error!)),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      onPressed: _pending
                          ? null
                          : widget.authenticated
                          ? _claim
                          : () => widget.onAuthenticate(preview),
                      child: Text(
                        widget.authenticated
                            ? strings.feature('Acceptera inbjudan')
                            : strings.feature('Logga in för att fortsätta'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
