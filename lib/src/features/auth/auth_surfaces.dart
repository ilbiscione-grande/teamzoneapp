part of '../../app/teamzone_app.dart';

class _SignInScreen extends StatefulWidget {
  const _SignInScreen({
    required this.identity,
    required this.authEntry,
    required this.environment,
    required this.isConfigured,
    required this.sessionEnded,
    this.initialEmail,
    this.startCreatingAccount = false,
    this.invited = false,
    this.invitationToken,
  });

  final IdentityServices identity;
  final AuthEntryServices authEntry;
  final AppEnvironment environment;
  final bool isConfigured;
  final bool sessionEnded;

  /// From an invitation: the address it was sent to, and whether that
  /// address has no account yet (create account) or has one (sign in).
  final String? initialEmail;
  final bool startCreatingAccount;

  /// Created from an invitation: the verification e-mail says so.
  final bool invited;

  /// The code of a mailed invitation only TeamZone knew: an account for
  /// [initialEmail] is then created without a verification e-mail.
  final String? invitationToken;

  @override
  State<_SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<_SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _submission = AppFormController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _code = TextEditingController();
  final _challenge = EmailChallengeController();
  Timer? _challengeTimer;
  _AuthStartMode _mode = _AuthStartMode.signIn;
  _AuthMethod _method = _AuthMethod.password;
  String? _error;
  String? _message;
  bool _sharedDevice = false;
  bool _accountRemoved = false;

  Future<void> _prepareSessionPersistence() async {
    final identity = widget.identity;
    if (identity is SessionPersistenceControl) {
      await (identity as SessionPersistenceControl).setSessionPersistence(
        persist: !_sharedDevice,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null) _email.text = widget.initialEmail!;
    if (widget.startCreatingAccount) _mode = _AuthStartMode.createAccount;
    _email.addListener(_submission.markDirty);
    _password.addListener(_submission.markDirty);
    _confirmPassword.addListener(_submission.markDirty);
    _code.addListener(_submission.markDirty);
    // Signed out because the account was deleted: say so once.
    _accountRemoved = accountRemovedNotice.value;
    accountRemovedNotice.value = false;
    _challengeTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _challenge.tick(),
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _code.dispose();
    _challengeTimer?.cancel();
    _challenge.dispose();
    _submission.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!widget.isConfigured || !_submission.canSubmit) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    try {
      await _prepareSessionPersistence();
      await _submission.run(
        () => widget.identity
            .signIn(email: _email.text.trim(), password: _password.text)
            .timeout(const Duration(seconds: 15)),
      );
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _error = AppStrings.of(context).signInTimeout);
    } on SignInRateLimitedException {
      if (!mounted) return;
      setState(() => _error = AppStrings.of(context).signInRateLimited);
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      if (!mounted) return;
      setState(() => _error = AppStrings.of(context).signInFailed);
    }
  }

  bool _validEmail() => _formKey.currentState?.validate() ?? false;

  bool _emailValueIsValid() =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());

  Future<void> _submitPassword() async {
    if (_mode == _AuthStartMode.signIn) {
      return _signIn();
    }
    if (!widget.isConfigured || !_submission.canSubmit || !_validEmail()) {
      return;
    }
    setState(() {
      _error = null;
      _message = null;
    });
    try {
      await _prepareSessionPersistence();
      // From a mailed invitation, for its address: no verification e-mail.
      final token = widget.invitationToken;
      final initialEmail = widget.initialEmail?.trim().toLowerCase();
      if (token != null &&
          initialEmail != null &&
          _email.text.trim().toLowerCase() == initialEmail) {
        final outcome = await _run(
          () => widget.authEntry.signUpFromInvitation(
            token: token,
            password: _password.text,
          ),
        );
        if (!mounted || outcome == null) return;
        switch (outcome) {
          case InvitationSignUpResult.created:
            await _signIn();
            return;
          case InvitationSignUpResult.accountExists:
            _changeMode(_AuthStartMode.signIn);
            setState(
              () => _message = AppStrings.of(context).feature(
                'Det finns redan ett konto med adressen. Logga in med det.',
              ),
            );
            return;
          case InvitationSignUpResult.weakPassword:
            setState(
              () => _error = AppStrings.of(context).feature(
                'Lösenordet måste innehålla liten och stor bokstav, siffra och specialtecken, till exempel ! ? # %.',
              ),
            );
            return;
          case InvitationSignUpResult.invalid:
            // The code no longer allows it: the usual sign-up below.
            break;
        }
      }
      final result = await _run(
        () => widget.authEntry.signUpWithPassword(
          email: _email.text.trim(),
          password: _password.text,
          invited: widget.invited,
        ),
      );
      if (result != null && mounted) {
        setState(
          () => _message = AppStrings.of(context).feature(
            'Kontrollera din e-post och verifiera adressen innan du loggar in.',
          ),
        );
      }
    } on AuthException catch (error) {
      _safeAuthFailure(error);
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      _safeFailure();
    }
  }

  Future<T?> _run<T>(Future<T> Function() action) async {
    T? value;
    final completed = await _submission.run(() async {
      value = await action().timeout(const Duration(seconds: 15));
    });
    return completed ? value : null;
  }

  Future<void> _requestChallenge() async {
    if (!widget.isConfigured || !_submission.canSubmit || !_validEmail()) {
      return;
    }
    setState(() {
      _error = null;
      _message = null;
    });
    try {
      await _prepareSessionPersistence();
      await _run(
        () => widget.authEntry.requestEmailChallenge(
          email: _email.text.trim(),
          purpose: _mode == _AuthStartMode.signIn
              ? EmailChallengePurpose.signIn
              : EmailChallengePurpose.signUp,
          invited: widget.invited,
        ),
      );
      _challenge.markSent();
      if (mounted) {
        setState(
          () => _message = AppStrings.of(
            context,
          ).feature('Vi har skickat en e-postkod eller säker inloggningslänk.'),
        );
      }
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      _safeFailure();
    }
  }

  Future<void> _verifyChallenge() async {
    if (_challenge.isExpired) {
      setState(
        () => _error = AppStrings.of(
          context,
        ).feature('Koden har gått ut. Skicka en ny kod.'),
      );
      return;
    }
    if (_code.text.trim().length < 6 || !_submission.canSubmit) {
      return;
    }
    setState(() => _error = null);
    try {
      await _run(
        () => widget.authEntry.verifyEmailChallenge(
          email: _email.text.trim(),
          code: _code.text.trim(),
        ),
      );
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      _safeFailure();
    }
  }

  Future<void> _requestReset() async {
    if (!_emailValueIsValid() || !_submission.canSubmit) {
      _formKey.currentState?.validate();
      return;
    }
    try {
      await _run(
        () => widget.authEntry.requestPasswordReset(email: _email.text.trim()),
      );
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      // The same response prevents account enumeration.
    }
    if (mounted) {
      setState(
        () => _message = AppStrings.of(context).feature(
          'Om adressen är registrerad skickas instruktioner för att återställa lösenordet.',
        ),
      );
    }
  }

  void _safeFailure() {
    if (!mounted) return;
    setState(
      () => _error = AppStrings.of(context).feature(
        'Det gick inte att slutföra åtgärden. Kontrollera uppgifterna och försök igen.',
      ),
    );
  }

  void _safeAuthFailure(AuthException error) {
    if (!mounted) return;
    final message = switch (error.code) {
      'weak_password' =>
        'Lösenordet uppfyller inte säkerhetskraven. Välj ett längre och mindre vanligt lösenord.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'För många försök har gjorts. Vänta en stund innan du försöker igen.',
      'email_address_invalid' || 'validation_failed' =>
        'E-postadressen kan inte användas. Kontrollera adressen eller använd en annan.',
      'email_exists' || 'user_already_exists' =>
        'Det gick inte att skapa kontot. Prova att logga in eller återställa lösenordet.',
      'signup_disabled' || 'email_provider_disabled' =>
        'Det går inte att skapa konto med e-post just nu.',
      _ =>
        'Det gick inte att slutföra åtgärden. Kontrollera uppgifterna och försök igen.',
    };
    setState(() => _error = AppStrings.of(context).feature(message));
  }

  void _changeMode(_AuthStartMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      _message = null;
      _challenge.clear();
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_submission, _challenge]),
      builder: (context, _) {
        final pending = _submission.isPending;
        final creating = _mode == _AuthStartMode.createAccount;
        final palette = AppPalette.of(context);
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: AutofillGroup(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _AuthHero(
                            title: creating
                                ? strings.feature('Skapa ditt konto')
                                : strings.feature('Välkommen tillbaka'),
                            message: creating
                                ? strings.feature(
                                    'Ett konto räcker för alla lag du är med i, som spelare, ledare eller förälder.',
                                  )
                                : strings.feature(
                                    'Logga in för att se kallelser, träningar och matcher för dina lag.',
                                  ),
                            chip: widget.environment.name == 'production'
                                ? null
                                : strings.environment(widget.environment.name),
                          ),
                          const SizedBox(height: 16),
                          if (!widget.isConfigured)
                            _StateCard(
                              icon: Icons.construction,
                              title: strings.backendNotConnected,
                              message: strings.backendInstructions,
                            )
                          else ...[
                            if (_accountRemoved) ...[
                              _StateCard(
                                icon: Icons.person_off_outlined,
                                title: strings.feature('Kontot är raderat'),
                                message: strings.feature(
                                  'Du har loggats ut. Kontot och dina uppgifter är borttagna. Du kan skapa ett nytt konto om du vill börja om.',
                                ),
                              ),
                              const SizedBox(height: 16),
                            ] else if (widget.sessionEnded) ...[
                              _StateCard(
                                icon: Icons.lock_clock_outlined,
                                title: strings.feature(
                                  'Sessionen har avslutats',
                                ),
                                message: strings.feature(
                                  'Logga in igen för att fortsätta. Ingen skyddad data visas.',
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            _AuthPillToggle<_AuthStartMode>(
                              key: const ValueKey('auth-mode'),
                              options: [
                                (
                                  _AuthStartMode.signIn,
                                  strings.signIn,
                                  Icons.login,
                                ),
                                (
                                  _AuthStartMode.createAccount,
                                  strings.feature('Skapa konto'),
                                  Icons.person_add_alt_1,
                                ),
                              ],
                              selected: _mode,
                              onChanged: pending ? null : _changeMode,
                            ),
                            const SizedBox(height: 16),
                            Card(
                              margin: EdgeInsets.zero,
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: _formFields(
                                    context,
                                    strings,
                                    pending,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  creating
                                      ? strings.feature(
                                          'Har du redan ett konto?',
                                        )
                                      : strings.feature('Ny i TeamZone?'),
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(color: palette.muted),
                                ),
                                TextButton(
                                  key: const ValueKey('auth-switch-mode'),
                                  onPressed: pending
                                      ? null
                                      : () => _changeMode(
                                          creating
                                              ? _AuthStartMode.signIn
                                              : _AuthStartMode.createAccount,
                                        ),
                                  child: Text(
                                    creating
                                        ? strings.feature('Logga in här')
                                        : strings.feature('Skapa ett konto'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The card's content: how to sign in, the fields, any error or message,
  /// the main button and the links under it.
  List<Widget> _formFields(
    BuildContext context,
    AppStrings strings,
    bool pending,
  ) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final creating = _mode == _AuthStartMode.createAccount;
    return [
      Text(
        creating
            ? strings.feature('Skapa konto med')
            : strings.feature('Logga in med'),
        style: theme.textTheme.labelLarge?.copyWith(color: palette.muted),
      ),
      const SizedBox(height: 8),
      _AuthPillToggle<_AuthMethod>(
        key: const ValueKey('auth-method'),
        options: [
          (_AuthMethod.password, strings.password, Icons.password),
          (
            _AuthMethod.emailCode,
            strings.feature('E-postkod/länk'),
            Icons.mark_email_unread_outlined,
          ),
        ],
        selected: _method,
        onChanged: pending
            ? null
            : (method) => setState(() {
                _method = method;
                _error = null;
                _message = null;
              }),
      ),
      const SizedBox(height: 20),
      TextFormField(
        controller: _email,
        enabled: !pending,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        validator: (value) {
          final email = value?.trim() ?? '';
          if (email.isEmpty) return strings.emailRequired;
          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
            return strings.emailInvalid;
          }
          return null;
        },
        decoration: InputDecoration(
          labelText: strings.email,
          prefixIcon: const Icon(Icons.mail_outline),
        ),
      ),
      if (_method == _AuthMethod.password) ...[
        const SizedBox(height: 12),
        _AuthPasswordField(
          controller: _password,
          label: strings.password,
          enabled: !pending,
          textInputAction: creating
              ? TextInputAction.next
              : TextInputAction.done,
          autofillHints: [
            creating ? AutofillHints.newPassword : AutofillHints.password,
          ],
          onFieldSubmitted: (_) {
            if (!creating) _submitPassword();
          },
          validator: (value) {
            if (value?.isEmpty ?? true) return strings.passwordRequired;
            if (creating) return _newPasswordProblem(strings, value!);
            return null;
          },
        ),
        if (creating) ...[
          const SizedBox(height: 12),
          _AuthPasswordField(
            controller: _confirmPassword,
            label: strings.feature('Bekräfta lösenord'),
            enabled: !pending,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            validator: (value) => value != _password.text
                ? strings.feature('Lösenorden måste vara identiska.')
                : null,
            onFieldSubmitted: (_) => _submitPassword(),
          ),
        ] else
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: pending ? null : _requestReset,
              child: Text(strings.feature('Glömt lösenord?')),
            ),
          ),
      ] else if (_challenge.hasChallenge) ...[
        const SizedBox(height: 12),
        TextFormField(
          controller: _code,
          enabled: !pending,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          onFieldSubmitted: (_) => _verifyChallenge(),
          decoration: InputDecoration(
            labelText: strings.feature('E-postkod'),
            prefixIcon: const Icon(Icons.pin_outlined),
            helperText: _challenge.isExpired
                ? strings.feature('Koden har gått ut.')
                : strings.feature(
                    'Koden gäller i 10 minuter. Du kan också använda länken i mejlet.',
                  ),
            helperMaxLines: 2,
          ),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 16),
        _AuthNotice(text: _error!, error: true),
      ],
      if (_message != null) ...[
        const SizedBox(height: 16),
        _AuthNotice(text: _message!),
      ],
      const SizedBox(height: 20),
      FilledButton(
        style: _authPrimaryStyle(context),
        onPressed: pending
            ? null
            : _method == _AuthMethod.password
            ? _submitPassword
            : _challenge.hasChallenge
            ? _verifyChallenge
            : _requestChallenge,
        child: pending
            ? SizedBox.square(
                dimension: 20,
                child: Semantics(
                  label: strings.loading,
                  liveRegion: true,
                  child: const ExcludeSemantics(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            : Text(
                _method == _AuthMethod.emailCode
                    ? _challenge.hasChallenge
                          ? strings.feature('Verifiera kod')
                          : strings.feature('Skicka e-postkod/länk')
                    : creating
                    ? strings.feature('Skapa konto')
                    : strings.signIn,
              ),
      ),
      if (_method == _AuthMethod.emailCode && _challenge.hasChallenge)
        TextButton(
          onPressed: pending || !_challenge.canResend
              ? null
              : _requestChallenge,
          child: Text(
            _challenge.canResend
                ? strings.feature('Skicka ny kod')
                : strings
                      .feature('Skicka ny kod om {seconds} s')
                      .replaceFirst(
                        '{seconds}',
                        '${_challenge.resendWait.inSeconds + 1}',
                      ),
          ),
        ),
      if (kIsWeb) ...[
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _sharedDevice,
          onChanged: pending
              ? null
              : (value) => setState(() => _sharedDevice = value ?? false),
          title: Text(strings.feature('Delad enhet')),
          subtitle: Text(
            strings.feature('Spara inte inloggningen i den här webbläsaren.'),
          ),
        ),
      ],
    ];
  }
}

enum _AuthStartMode { signIn, createAccount }

enum _AuthMethod { password, emailCode }

class _ResetPasswordScreen extends StatefulWidget {
  const _ResetPasswordScreen({
    required this.authEntry,
    required this.onComplete,
  });
  final AuthEntryServices authEntry;
  final VoidCallback onComplete;
  @override
  State<_ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<_ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _submission = AppFormController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    _submission.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    try {
      await _submission.run(
        () => widget.authEntry.updatePassword(password: _password.text),
      );
      widget.onComplete();
    } catch (error) {
      AppErrors.caught('auth_surfaces._save', error);

      if (mounted) {
        setState(
          () => _error = AppStrings.of(context).feature(
            'Lösenordet kunde inte uppdateras. Begär en ny återställningslänk.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.feature('Nytt lösenord'))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AuthHero(
                      title: strings.feature('Välj ett nytt lösenord'),
                      message: strings.feature(
                        'Minst 8 tecken med liten och stor bokstav, siffra och specialtecken. Välj ett lösenord du inte använder någon annanstans.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _AuthPasswordField(
                              controller: _password,
                              label: strings.password,
                              enabled: !_submission.isPending,
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.next,
                              validator: (value) =>
                                  _newPasswordProblem(strings, value ?? ''),
                            ),
                            const SizedBox(height: 12),
                            _AuthPasswordField(
                              controller: _confirm,
                              label: strings.feature('Bekräfta lösenord'),
                              enabled: !_submission.isPending,
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.done,
                              validator: (value) => value != _password.text
                                  ? strings.feature(
                                      'Lösenorden måste vara identiska.',
                                    )
                                  : null,
                              onFieldSubmitted: (_) => _save(),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 16),
                              _AuthNotice(text: _error!, error: true),
                            ],
                            const SizedBox(height: 20),
                            FilledButton(
                              style: _authPrimaryStyle(context),
                              onPressed: _submission.isPending ? null : _save,
                              child: Text(strings.feature('Spara lösenord')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContextBootstrap extends StatefulWidget {
  const _ContextBootstrap({
    required this.services,
    required this.matchSpaceV2,
    required this.onSignOut,
  });

  final AppServices services;
  final bool matchSpaceV2;
  final Future<void> Function() onSignOut;

  @override
  State<_ContextBootstrap> createState() => _ContextBootstrapState();
}

class _ContextBootstrapState extends State<_ContextBootstrap>
    with WidgetsBindingObserver {
  late Future<({TeamZoneProfile profile, List<TeamZoneContext> contexts})>
  _load;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _retry();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back in the foreground: an account deleted meanwhile is signed out.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final identity = widget.services.identity;
    if (state == AppLifecycleState.resumed &&
        identity is AccountPresenceCheck) {
      unawaited((identity as AccountPresenceCheck).signOutIfAccountGone());
    }
  }

  void _retry() {
    _load =
        Future.wait<Object>([
              widget.services.identity.getProfile(),
              widget.services.identity.getContexts(),
            ])
            .timeout(const Duration(seconds: 15))
            .then(
              (values) => (
                profile: values[0] as TeamZoneProfile,
                contexts: values[1] as List<TeamZoneContext>,
              ),
            );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
      ({TeamZoneProfile profile, List<TeamZoneContext> contexts})
    >(
      future: _load,
      builder: (context, snapshot) {
        final strings = AppStrings.of(context);
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(body: AppLoadingIndicator(label: strings.loading));
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: _StateCard(
                icon: Icons.sync_problem,
                title: strings.startupFailed,
                message: strings.retryProfile,
                action: FilledButton(
                  onPressed: () => setState(_retry),
                  child: Text(strings.retry),
                ),
              ),
            ),
          );
        }
        final data = snapshot.requireData;
        if (data.contexts.isEmpty) {
          return _WaitingRoom(
            profile: data.profile,
            identity: widget.services.identity,
            contextPersistence: widget.services.contextPersistence,
            onSignOut: widget.onSignOut,
            roster: widget.services.roster,
            membership: widget.services.membership,
            onClaimed: () => setState(_retry),
          );
        }
        return _ContextSelector(
          key: ValueKey(data.contexts.map((context) => context.id).join('|')),
          profile: data.profile,
          contexts: data.contexts,
          identity: widget.services.identity,
          contextPersistence: widget.services.contextPersistence,
          onSignOut: widget.onSignOut,
          roster: widget.services.roster,
          membership: widget.services.membership,
          legal: widget.services.legal,
          profileServices: widget.services.profile,
          calendar: widget.services.calendar,
          calendarPreferences: widget.services.calendarPreferences,
          overview: widget.services.overview,
          messaging: widget.services.messaging,
          match: widget.services.match,
          development: widget.services.development,
          billing: widget.services.billing,
          modules: widget.services.modules,
          economy: widget.services.economy,
          board: widget.services.board,
          leaderGroups: widget.services.leaderGroups,
          editorial: widget.services.editorial,
          assistantIdentity: widget.services.assistantIdentity,
          assistantPresentation: widget.services.assistantPresentation,
          matchSpaceV2: widget.matchSpaceV2,
          push: widget.services.push,
        );
      },
    );
  }
}

class _WaitingRoom extends StatefulWidget {
  const _WaitingRoom({
    required this.profile,
    required this.identity,
    required this.contextPersistence,
    required this.onSignOut,
    required this.roster,
    required this.membership,
    required this.onClaimed,
  });

  final TeamZoneProfile profile;
  final IdentityServices identity;
  final ContextPersistence contextPersistence;
  final Future<void> Function() onSignOut;
  final RosterServices roster;
  final MembershipServices membership;
  final VoidCallback onClaimed;

  @override
  State<_WaitingRoom> createState() => _WaitingRoomState();
}

class _WaitingRoomState extends State<_WaitingRoom> {
  final _token = TextEditingController();
  bool _pending = false;
  String? _message;

  /// The message is a failure; otherwise it says what happened.
  bool _messageIsError = true;

  /// The name reviewers see; asked for before applying when the profile has
  /// none (2026-11-11), so an application never says only "Ny användare".
  late String _name = widget.profile.displayName.trim();
  final _nameField = TextEditingController();
  String? _nameError;

  bool get _needsName =>
      _name.isEmpty && widget.membership is DisplayNameServices;

  @override
  void dispose() {
    _token.dispose();
    _nameField.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final strings = AppStrings.of(context);
    final name = _nameField.text.trim();
    if (name.length < 2) {
      setState(
        () => _nameError = strings.feature('Skriv ditt för- och efternamn.'),
      );
      return;
    }
    setState(() {
      _pending = true;
      _nameError = null;
    });
    try {
      final saved = await (widget.membership as DisplayNameServices)
          .setMyDisplayName(name);
      if (mounted) setState(() => _name = saved);
    } catch (error) {
      AppErrors.caught('auth_surfaces._saveName', error);
      if (mounted) {
        setState(
          () => _nameError = strings.feature(
            'Namnet kunde inte sparas. Försök igen.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _claim() async {
    if (_pending || _token.text.trim().isEmpty) return;
    setState(() {
      _pending = true;
      _message = null;
    });
    final checked = await _checkShortCode(widget.roster, _token.text.trim());
    if (!mounted) return;
    if (checked.$2 != null) {
      setState(() {
        _pending = false;
        _messageIsError = true;
        _message = AppStrings.of(context).feature(checked.$2!);
      });
      return;
    }
    final token = checked.$1;
    try {
      await widget.roster.claim(token: token, idempotencyKey: _newUuid());
      widget.onClaimed();
      return;
    } catch (_) {
      // Not a club register invitation: it may be a team invitation.
    }
    try {
      // A player or leader invitation, whose code is also in its e-mail.
      final result = await widget.roster.claimInvitation(
        token: token,
        idempotencyKey: _newUuid(),
      );
      if (result.status == InvitationClaimStatus.claimed) {
        widget.onClaimed();
        return;
      }
      if (mounted) {
        setState(() {
          _messageIsError = true;
          _message = AppStrings.of(context).feature(
            result.reviewReason == 'recipient_mismatch'
                ? 'Inbjudan skickades till en annan e-postadress än den du är inloggad med.'
                : 'Personen i inbjudan är redan kopplad till ett annat konto. Kontakta lagets ledare om det är fel.',
          );
        });
      }
      return;
    } catch (_) {
      // Not a personal invitation: it may be a team code (2026-11-11).
    }
    try {
      // A team code asks to join; a leader approves it, so the person stays
      // here until then and is told so.
      await widget.roster.claimTeamCode(
        token: token,
        idempotencyKey: _newUuid(),
      );
      if (mounted) {
        _token.clear();
        setState(() {
          _messageIsError = false;
          _message = AppStrings.of(context).feature(
            'Ansökan är skickad till laget. Du kommer in när en ledare har godkänt den.',
          );
        });
      }
    } catch (_) {
      // Wrong passwords, codes and expired links are user errors, not app
      // defects; Auth outages are tracked server-side (critical flow "auth").

      if (mounted) {
        setState(() {
          _messageIsError = true;
          _message = AppStrings.of(
            context,
          ).feature('Inbjudan är ogiltig eller har gått ut.');
        });
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _acceptGuardianInvite() async {
    if (_pending || _token.text.trim().isEmpty) return;
    setState(() {
      _pending = true;
      _message = null;
    });
    final checked = await _checkShortCode(widget.roster, _token.text.trim());
    if (!mounted) return;
    if (checked.$2 != null) {
      setState(() {
        _pending = false;
        _messageIsError = true;
        _message = AppStrings.of(context).feature(checked.$2!);
      });
      return;
    }
    try {
      await widget.roster.acceptGuardianInvite(
        token: checked.$1,
        idempotencyKey: _newUuid(),
      );
      widget.onClaimed();
    } catch (error) {
      AppErrors.caught('auth_surfaces._acceptGuardianInvite', error);

      if (mounted) {
        setState(() {
          _messageIsError = true;
          _message = AppStrings.of(
            context,
          ).feature('Guardianinbjudan är ogiltig eller har gått ut.');
        });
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
        actions: [
          IconButton(
            tooltip: strings.signOut,
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              key: const ValueKey('waiting-room'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AuthHero(
                    title: strings.welcome(_name),
                    message: strings.waitingRoom,
                  ),
                  const SizedBox(height: 16),
                  if (_needsName) ...[
                    _AuthSection(
                      title: strings.feature('Vad heter du?'),
                      message: strings.feature(
                        'Ledaren som godkänner dig ser ditt namn. Skriv det innan du går med i ett lag.',
                      ),
                      children: [
                        TextField(
                          key: const ValueKey('waiting-room-name'),
                          controller: _nameField,
                          enabled: !_pending,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: strings.feature('För- och efternamn'),
                            prefixIcon: const Icon(Icons.person_outline),
                            errorText: _nameError,
                          ),
                          onSubmitted: (_) => _saveName(),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          key: const ValueKey('waiting-room-name-save'),
                          style: _authPrimaryStyle(context),
                          onPressed: _pending ? null : _saveName,
                          child: Text(strings.feature('Spara namn')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  _AuthSection(
                    title: strings.feature('Har du fått en inbjudan?'),
                    message: strings.feature(
                      'Klistra in koden från din ledare eller klubb.',
                    ),
                    children: [
                      TextField(
                        controller: _token,
                        enabled: !_pending,
                        decoration: InputDecoration(
                          labelText: strings.feature('Säker inbjudningskod'),
                          prefixIcon: const Icon(Icons.key_outlined),
                        ),
                      ),
                      if (_message != null) ...[
                        const SizedBox(height: 12),
                        _AuthNotice(
                          key: const ValueKey('waiting-room-message'),
                          text: _message!,
                          error: _messageIsError,
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        style: _authPrimaryStyle(context),
                        onPressed: _pending || _needsName ? null : _claim,
                        child: Text(
                          _pending ? 'Verifierar…' : 'Acceptera inbjudan',
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: _pending || _needsName
                            ? null
                            : _acceptGuardianInvite,
                        child: Text(strings.feature('Acceptera som guardian')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _AuthSection(
                    title: strings.feature('Kom igång på egen hand'),
                    children: [
                      _AuthActionTile(
                        icon: Icons.search,
                        title: strings.feature('Hitta klubb eller lag'),
                        message: strings.feature(
                          'Sök upp ditt lag och skicka en ansökan.',
                        ),
                        onTap: _pending || _needsName
                            ? null
                            : () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (_) => _MembershipJoinSheet(
                                  membership: widget.membership,
                                  onApproved: widget.onClaimed,
                                ),
                              ),
                      ),
                      _AuthActionTile(
                        icon: Icons.add_business_outlined,
                        title: strings.feature('Skapa klubb och första lag'),
                        message: strings.feature(
                          'För dig som startar upp en ny klubb i TeamZone.',
                        ),
                        onTap: _pending || _needsName
                            ? null
                            : () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (_) => _CreateClubSheet(
                                  membership: widget.membership,
                                  onCreated: (_) {
                                    Navigator.pop(context);
                                    widget.onClaimed();
                                  },
                                ),
                              ),
                      ),
                      _AuthActionTile(
                        icon: Icons.support_agent_outlined,
                        title: strings.feature('Mina supportärenden'),
                        message: strings.feature(
                          'Följ ärenden du har skickat till TeamZone.',
                        ),
                        onTap: _pending
                            ? null
                            : () => showModalBottomSheet<void>(
                                context: context,
                                useRootNavigator: true,
                                isScrollControlled: true,
                                useSafeArea: true,
                                showDragHandle: true,
                                builder: (_) =>
                                    _MyProtectedNameSupportCasesSheet(
                                      membership: widget.membership,
                                    ),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateClubSheet extends StatefulWidget {
  const _CreateClubSheet({required this.membership, required this.onCreated});

  final MembershipServices membership;
  final void Function(ClubCreationResult result) onCreated;

  @override
  State<_CreateClubSheet> createState() => _CreateClubSheetState();
}

class _CreateClubSheetState extends State<_CreateClubSheet> {
  final _formKey = GlobalKey<FormState>();
  final _clubName = TextEditingController();
  final _teamName = TextEditingController();
  String _teamRole = 'head_coach';
  bool _pending = false;
  String? _error;
  String? _notice;
  bool _reviewRequired = false;

  @override
  void dispose() {
    _clubName.dispose();
    _teamName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pending || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _pending = true;
      _error = null;
      _notice = null;
      _reviewRequired = false;
    });
    try {
      final nameCheck = await widget.membership
          .checkClubName(name: _clubName.text.trim())
          .timeout(const Duration(seconds: 15));
      if (nameCheck.status != ClubNameCheckStatus.available) {
        if (mounted) {
          setState(() {
            _reviewRequired =
                nameCheck.status == ClubNameCheckStatus.reviewRequired;
            _error = AppStrings.of(context).feature(
              _reviewRequired
                  ? 'Namnet är skyddat eller används redan. Välj ett tydligt alternativt namn eller kontakta TeamZone för granskning.'
                  : 'Klubbnamnet kan inte användas. Kontrollera namnet och försök igen.',
            );
          });
        }
        return;
      }
      final result = await widget.membership
          .createClubWithFirstTeam(
            clubName: _clubName.text.trim(),
            teamName: _teamName.text.trim(),
            teamRole: _creatorTeamRoleValue(_teamRole),
            idempotencyKey: _newUuid(),
          )
          .timeout(const Duration(seconds: 15));
      if (mounted) widget.onCreated(result);
    } catch (error) {
      AppErrors.caught('auth_surfaces._submit', error);
      // Until TeamZone opens, only invited accounts and a chosen few.
      final closed =
          error is PostgrestException &&
          error.message == 'club_creation_closed';
      if (mounted) {
        setState(
          () => _error = AppStrings.of(context).feature(
            closed
                ? 'TeamZone är inte öppet för nya klubbar än. Du kan gå med i en klubb när du blir inbjuden.'
                : 'Klubben kunde inte skapas. Kontrollera namnen och försök igen.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _openSupportCase() async {
    final clubName = _clubName.text.trim();
    final teamName = _teamName.text.trim();
    final strings = AppStrings.of(context);
    var message = strings.isSwedish
        ? 'Jag vill få klubbnamnet "$clubName" granskat. Det första laget ska heta "$teamName". Jag kan lämna underlag som styrker min koppling till klubben.'
        : 'I would like the club name "$clubName" reviewed. The first team will be named "$teamName". I can provide evidence of my connection to the club.';
    var submitting = false;
    String? dialogError;
    final formKey = GlobalKey<FormState>();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(strings.feature('Kontakta TeamZone')),
          content: SizedBox(
            width: 520,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    strings.feature(
                      'Ärendet skickas till TeamZones supportadministratörer.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: message,
                    enabled: !submitting,
                    minLines: 5,
                    maxLines: 9,
                    maxLength: 1000,
                    decoration: InputDecoration(
                      labelText: strings.feature('Meddelande'),
                      alignLabelWithHint: true,
                    ),
                    onChanged: (value) => message = value,
                    validator: (value) {
                      final length = value?.trim().length ?? 0;
                      return length < 20 || length > 1000
                          ? strings.feature(
                              'Ange ett meddelande med 20–1000 tecken.',
                            )
                          : null;
                    },
                  ),
                  if (dialogError != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        dialogError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: Text(strings.cancel),
            ),
            FilledButton.icon(
              onPressed: submitting
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      try {
                        await widget.membership
                            .submitProtectedNameSupportCase(
                              clubName: clubName,
                              teamName: teamName,
                              message: message.trim(),
                              idempotencyKey: _newUuid(),
                            )
                            .timeout(const Duration(seconds: 15));
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        AppErrors.caught(
                          'auth_surfaces._openSupportCase',
                          error,
                        );

                        if (dialogContext.mounted) {
                          setDialogState(() {
                            submitting = false;
                            dialogError = strings.feature(
                              'Ärendet kunde inte skickas. Försök igen.',
                            );
                          });
                        }
                      }
                    },
              icon: submitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.support_agent_outlined),
              label: Text(strings.feature('Skicka ärende')),
            ),
          ],
        ),
      ),
    );
    if (submitted == true && mounted) {
      setState(() {
        _error = null;
        _reviewRequired = false;
        _notice = strings.feature(
          'Ärendet är skickat. TeamZone granskar uppgifterna och återkommer i appen.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: ListView(
          children: [
            Text(
              strings.feature('Skapa klubb och första lag'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              strings.feature(
                'Klubben skapas som inofficiell. Du blir klubbadministratör och väljer din roll i laget.',
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _clubName,
              enabled: !_pending,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.feature('Klubbnamn'),
              ),
              validator: (value) {
                final length = value?.trim().length ?? 0;
                return length < 2 || length > 120
                    ? strings.feature('Ange ett klubbnamn med 2–120 tecken.')
                    : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _teamName,
              enabled: !_pending,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: strings.feature('Första lagets namn'),
              ),
              validator: (value) {
                final length = value?.trim().length ?? 0;
                return length < 1 || length > 120
                    ? strings.feature('Ange ett lagnamn med 1–120 tecken.')
                    : null;
              },
            ),
            const SizedBox(height: 12),
            _creatorTeamRoleField(
              strings: strings,
              value: _teamRole,
              enabled: !_pending,
              onChanged: (role) => setState(() => _teamRole = role),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(_error!)),
              if (_reviewRequired) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pending ? null : _openSupportCase,
                  icon: const Icon(Icons.support_agent_outlined),
                  label: Text(strings.feature('Kontakta TeamZone')),
                ),
              ],
            ],
            if (_notice != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(_notice!)),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _pending ? null : _submit,
              icon: _pending
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_business_outlined),
              label: Text(strings.feature('Skapa klubb och lag')),
            ),
          ],
        ),
      ),
    );
  }
}

class _MembershipJoinSheet extends StatefulWidget {
  const _MembershipJoinSheet({
    required this.membership,
    required this.onApproved,
  });

  final MembershipServices membership;
  final VoidCallback onApproved;

  @override
  State<_MembershipJoinSheet> createState() => _MembershipJoinSheetState();
}

class _MembershipJoinSheetState extends State<_MembershipJoinSheet> {
  final _query = TextEditingController();
  bool _pending = false;
  String? _error;
  String? _notice;
  List<ClubTeamSearchResult> _results = const [];
  List<MembershipApplication> _applications = const [];

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadApplications() async {
    try {
      final value = await widget.membership.listMine().timeout(
        const Duration(seconds: 15),
      );
      if (mounted) setState(() => _applications = value);
    } catch (error) {
      AppErrors.caught('auth_surfaces._loadApplications', error);

      if (mounted) {
        setState(
          () => _error = AppStrings.of(
            context,
          ).feature('Ansökningarna kunde inte hämtas.'),
        );
      }
    }
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (_pending || query.length < 3) return;
    setState(() {
      _pending = true;
      _error = null;
      _notice = null;
    });
    try {
      final value = await widget.membership
          .search(query: query)
          .timeout(const Duration(seconds: 15));
      if (mounted) setState(() => _results = value);
    } catch (error) {
      AppErrors.caught('auth_surfaces._search', error);

      if (mounted) {
        setState(
          () => _error = AppStrings.of(
            context,
          ).feature('Sökningen kunde inte genomföras. Försök igen.'),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _apply(ClubTeamSearchResult target) async {
    final strings = AppStrings.of(context);
    // The club itself takes members and functionaries; a team its players,
    // leaders and guardians (2026-11-11).
    final roles = target.isClub ? clubApplicationRoles : teamApplicationRoles;
    MembershipRole role = roles.first;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            '${target.clubName} – ${target.teamName ?? strings.feature('Klubben')}',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<MembershipRole>(
                key: const ValueKey('membership-apply-role'),
                initialValue: role,
                decoration: InputDecoration(
                  labelText: strings.feature('Ansök som'),
                ),
                items: [
                  for (final value in roles)
                    DropdownMenuItem(
                      value: value,
                      child: Text(membershipRoleLabel(strings, value)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => role = value);
                },
              ),
              if (role == MembershipRole.clubFunctionary) ...[
                const SizedBox(height: 12),
                Text(
                  strings.feature(
                    'Klubbadmin godkänner ansökan och ger sedan styrelseroll och behörigheter.',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.feature('Avbryt')),
            ),
            FilledButton(
              key: const ValueKey('membership-apply-send'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.feature('Skicka ansökan')),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _pending = true;
      _error = null;
      _notice = null;
    });
    try {
      final applicationId = target.isClub
          ? await (widget.membership as ClubJoinServices).applyToClub(
              clubId: target.clubId,
              role: role,
              idempotencyKey: _newUuid(),
            )
          : await widget.membership.apply(
              teamId: target.teamId!,
              role: role,
              idempotencyKey: _newUuid(),
            );
      final alreadyPending = _applications.any(
        (application) =>
            application.id == applicationId &&
            application.status == MembershipApplicationStatus.pending,
      );
      await _loadApplications();
      if (mounted && alreadyPending) {
        setState(
          () => _notice = AppStrings.of(context).feature(
            'Du har redan en väntande ansökan för den rollen. Vänta på svar eller dra tillbaka ansökan.',
          ),
        );
      }
    } catch (error) {
      AppErrors.caught('auth_surfaces._apply', error);

      if (mounted) {
        setState(
          () => _error = AppStrings.of(
            context,
          ).feature('Ansökan kunde inte skickas.'),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _withdraw(MembershipApplication application) async {
    setState(() => _pending = true);
    try {
      await widget.membership.withdraw(
        applicationId: application.id,
        idempotencyKey: _newUuid(),
      );
      await _loadApplications();
    } catch (error) {
      AppErrors.caught('auth_surfaces._withdraw', error);

      if (mounted) {
        setState(
          () => _error = AppStrings.of(
            context,
          ).feature('Ansökan kunde inte återkallas.'),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: ListView(
        children: [
          Text(
            strings.feature('Hitta klubb eller lag'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            strings.feature(
              'Sök med minst tre tecken. Endast grundläggande, offentlig organisationsinformation visas.',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _query,
            enabled: !_pending,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: strings.feature('Klubb eller lag'),
              suffixIcon: IconButton(
                onPressed: _pending ? null : _search,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(liveRegion: true, child: Text(_error!)),
            ),
          if (_notice != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(liveRegion: true, child: Text(_notice!)),
            ),
          if (_applications.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              strings.feature('Mina ansökningar'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ..._applications.map(
              (application) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${application.clubName} – ${application.teamName.isEmpty ? strings.feature('Klubben') : application.teamName}',
                ),
                subtitle: Text(
                  '${strings.statusLabel}: ${strings.domainValue(application.status.name)}',
                ),
                trailing:
                    application.status == MembershipApplicationStatus.pending
                    ? TextButton(
                        onPressed: _pending
                            ? null
                            : () => _withdraw(application),
                        child: Text(strings.feature('Dra tillbaka ansökan')),
                      )
                    : null,
              ),
            ),
          ],
          const SizedBox(height: 16),
          ..._results
              .where(
                (result) =>
                    !result.isClub || widget.membership is ClubJoinServices,
              )
              .map(
                (result) => Card(
                  key: ValueKey(
                    'membership-result-${result.clubId}-${result.teamId ?? 'club'}',
                  ),
                  child: ListTile(
                    leading: Icon(
                      result.clubIsOfficial
                          ? Icons.verified
                          : Icons.groups_outlined,
                    ),
                    title: Text(result.clubName),
                    subtitle: Text(
                      '${result.teamName ?? strings.feature('Klubben – medlem eller styrelse, utan lag')}\n${result.clubIsOfficial ? strings.feature('Officiell klubb') : strings.feature('Inofficiell klubb')}',
                    ),
                    isThreeLine: true,
                    trailing: FilledButton(
                      onPressed: _pending ? null : () => _apply(result),
                      child: Text(strings.feature('Ansök')),
                    ),
                  ),
                ),
              ),
          if (_pending)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

String _newUuid() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class _ContextSelector extends StatefulWidget {
  const _ContextSelector({
    required this.profile,
    required this.contexts,
    required this.identity,
    required this.contextPersistence,
    required this.onSignOut,
    required this.roster,
    required this.membership,
    required this.legal,
    required this.profileServices,
    required this.calendar,
    required this.calendarPreferences,
    required this.overview,
    required this.messaging,
    required this.match,
    required this.development,
    required this.billing,
    required this.economy,
    required this.board,
    this.leaderGroups = const UnconfiguredLeaderGroupServices(),
    required this.editorial,
    required this.assistantIdentity,
    required this.assistantPresentation,
    required this.matchSpaceV2,
    this.push = const UnconfiguredPushServices(),
    this.modules = const UnconfiguredModuleServices(),
    super.key,
  });

  final ModuleServices modules;
  final TeamZoneProfile profile;
  final List<TeamZoneContext> contexts;
  final IdentityServices identity;
  final ContextPersistence contextPersistence;
  final Future<void> Function() onSignOut;
  final RosterServices roster;
  final MembershipServices membership;
  final LegalServices legal;
  final ProfileServices profileServices;
  final CalendarServices calendar;
  final CalendarPreferences calendarPreferences;
  final OverviewServices overview;
  final MessagingServices messaging;
  final MatchServices match;
  final DevelopmentServices development;
  final BillingServices billing;
  final EconomyServices economy;
  final BoardServices board;
  final LeaderGroupServices leaderGroups;
  final EditorialServices editorial;
  final AssistantIdentityServices assistantIdentity;
  final AssistantPresentationServices assistantPresentation;
  final bool matchSpaceV2;
  final PushServices push;

  @override
  State<_ContextSelector> createState() => _ContextSelectorState();
}

class _ContextSelectorState extends State<_ContextSelector> {
  TeamZoneContext? _activeContext;
  // An assistant task from another context, opened after the switch to it.
  String? _openAfterSwitch;
  late List<TeamZoneContext> _contexts = widget.contexts;

  @override
  void initState() {
    super.initState();
    _restoreContext();
  }

  Future<void> _restoreContext() async {
    final stored = await widget.contextPersistence.readActiveContextId(
      widget.profile.id,
    );
    if (!mounted) return;
    final selected = selectValidContext(_contexts, stored);
    setState(() => _activeContext = selected);
    if (stored != selected.id) {
      await widget.contextPersistence.writeActiveContextId(
        widget.profile.id,
        selected.id,
      );
    }
  }

  // [openAfterSwitch] is set with the context, so the new shell gets it.
  Future<void> _changeContext(
    TeamZoneContext value, {
    String? openAfterSwitch,
  }) async {
    setState(() {
      _openAfterSwitch = openAfterSwitch;
      _activeContext = value;
    });
    await widget.contextPersistence.writeActiveContextId(
      widget.profile.id,
      value.id,
    );
  }

  Future<void> _reloadContexts() async {
    final contexts = await widget.identity.getContexts();
    if (!mounted || contexts.isEmpty) return;
    final currentId = _activeContext?.id;
    final guardianContexts = contexts
        .where((context) => context.rolePackage == 'guardian')
        .toList(growable: false);
    final selected = guardianContexts
        .where((context) => context.id != currentId)
        .firstOrNull;
    final next = selected ?? selectValidContext(contexts, currentId);
    setState(() {
      _contexts = contexts;
      _activeContext = next;
    });
    await widget.contextPersistence.writeActiveContextId(
      widget.profile.id,
      next.id,
    );
  }

  Future<void> _selectCreatedTeam(String teamId) async {
    final contexts = await widget.identity.getContexts();
    if (!mounted || contexts.isEmpty) return;
    final next = contexts
        .where((context) => context.teamId == teamId)
        .firstOrNull;
    if (next == null) {
      await _reloadContexts();
      return;
    }
    setState(() {
      _contexts = contexts;
      _activeContext = next;
    });
    await widget.contextPersistence.writeActiveContextId(
      widget.profile.id,
      next.id,
    );
  }

  Future<void> _signOut() async {
    await widget.contextPersistence.clear(widget.profile.id);
    await widget.onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final activeContext = _activeContext;
    if (activeContext == null) {
      return Scaffold(
        body: AppLoadingIndicator(label: AppStrings.of(context).loading),
      );
    }
    return _ProductShell(
      key: ValueKey(activeContext.id),
      profile: widget.profile,
      contextValue: activeContext,
      contexts: _contexts,
      onContextChanged: _changeContext,
      onOpenInContext: (value, location) =>
          _changeContext(value, openAfterSwitch: location),
      openAfterSwitch: _openAfterSwitch,
      onContextsChanged: _reloadContexts,
      onTeamCreated: _selectCreatedTeam,
      onSignOut: _signOut,
      roster: widget.roster,
      membership: widget.membership,
      legal: widget.legal,
      profileServices: widget.profileServices,
      calendar: widget.calendar,
      calendarPreferences: widget.calendarPreferences,
      overview: widget.overview,
      messaging: widget.messaging,
      match: widget.match,
      development: widget.development,
      billing: widget.billing,
      economy: widget.economy,
      board: widget.board,
      leaderGroups: widget.leaderGroups,
      editorial: widget.editorial,
      assistantIdentity: widget.assistantIdentity,
      assistantPresentation: widget.assistantPresentation,
      matchSpaceV2: widget.matchSpaceV2,
      push: widget.push,
      modules: widget.modules,
    );
  }
}

// Supabase Auth's lower_upper_letters_digits_symbols: only these count as
// symbols, so the form never passes a password the server turns down.
const _passwordSymbols = r'''!@#$%^&*()_+-=[]{};'\:"|<>?,./`~''';

String? _newPasswordProblem(AppStrings strings, String value) {
  if (value.length < 8) {
    return strings.feature('Lösenordet måste innehålla minst 8 tecken.');
  }
  final kinds = [
    RegExp('[a-z]').hasMatch(value),
    RegExp('[A-Z]').hasMatch(value),
    RegExp('[0-9]').hasMatch(value),
    value.split('').any(_passwordSymbols.contains),
  ];
  if (kinds.contains(false)) {
    return strings.feature(
      'Lösenordet måste innehålla liten och stor bokstav, siffra och specialtecken, till exempel ! ? # %.',
    );
  }
  return null;
}

/// A role one applies for, as people say it (2026-11-11).
String membershipRoleLabel(AppStrings strings, MembershipRole role) =>
    strings.feature(switch (role) {
      MembershipRole.player => 'Spelare',
      MembershipRole.leader => 'Ledare',
      MembershipRole.guardian => 'Vårdnadshavare',
      MembershipRole.clubFunctionary => 'Styrelse eller funktionär',
      MembershipRole.member => 'Medlem i klubben',
    });
