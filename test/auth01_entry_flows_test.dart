import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:teamzone_app/src/app/teamzone_app.dart';
import 'package:teamzone_app/src/core/config/app_environment.dart';
import 'package:teamzone_app/src/core/identity/auth_entry_services.dart';
import 'package:teamzone_app/src/core/identity/identity_models.dart';
import 'package:teamzone_app/src/core/identity/identity_services.dart';
import 'package:teamzone_app/src/core/supabase/supabase_bootstrap.dart';

void main() {
  testWidgets('offers separate sign-in/create-account and both methods', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_EntryFake()));
    await tester.pumpAndSettle();

    expect(find.text('Logga in'), findsWidgets);
    expect(find.text('Skapa konto'), findsOneWidget);
    expect(find.text('Lösenord'), findsWidgets);
    expect(find.text('E-postkod/länk'), findsOneWidget);
    expect(find.text('Glömt lösenord?'), findsOneWidget);
  });

  testWidgets(
    'password account creation requires matching password and verification',
    (tester) async {
      final entry = _EntryFake();
      await tester.pumpWidget(_app(entry));
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Skapa konto'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('E-post'), 'new@example.com');
      await tester.enterText(_field('Lösenord'), 'Correct-horse1');
      await tester.enterText(_field('Bekräfta lösenord'), 'Correct-horse1');
      await _tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Skapa konto'),
      );
      await tester.pumpAndSettle();

      expect(entry.signUpCalls, 1);
      expect(entry.lastEmail, 'new@example.com');
      expect(
        find.textContaining('verifiera adressen innan du loggar in'),
        findsOneWidget,
      );
    },
  );

  testWidgets('password signup shows a safe actionable auth error', (
    tester,
  ) async {
    final entry = _EntryFake()
      ..signUpError = const AuthException(
        'backend detail must stay hidden',
        statusCode: '422',
        code: 'weak_password',
      );
    await tester.pumpWidget(_app(entry));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Skapa konto'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('E-post'), 'new@example.com');
    await tester.enterText(_field('Lösenord'), 'Correct-horse1');
    await tester.enterText(_field('Bekräfta lösenord'), 'Correct-horse1');
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Skapa konto'));
    await tester.pumpAndSettle();

    expect(find.textContaining('säkerhetskraven'), findsOneWidget);
    expect(find.textContaining('backend detail'), findsNothing);
  });

  testWidgets('email sign-in explicitly forbids implicit account creation', (
    tester,
  ) async {
    final entry = _EntryFake();
    await tester.pumpWidget(_app(entry));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('E-postkod/länk'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('E-post'), 'member@example.com');
    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Skicka e-postkod/länk'),
    );
    await tester.pumpAndSettle();

    expect(entry.lastPurpose, EmailChallengePurpose.signIn);
    expect(find.text('E-postkod'), findsOneWidget);
    expect(find.textContaining('Skicka ny kod om'), findsOneWidget);
    final resend = tester.widget<TextButton>(
      find.ancestor(
        of: find.textContaining('Skicka ny kod om'),
        matching: find.byType(TextButton),
      ),
    );
    expect(resend.onPressed, isNull);
  });

  testWidgets('email account creation uses sign-up purpose and verifies code', (
    tester,
  ) async {
    final entry = _EntryFake();
    await tester.pumpWidget(_app(entry));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Skapa konto'));
    await _tapVisible(tester, find.text('E-postkod/länk'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('E-post'), 'new@example.com');
    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Skicka e-postkod/länk'),
    );
    await tester.pumpAndSettle();
    expect(entry.lastPurpose, EmailChallengePurpose.signUp);

    await tester.enterText(_field('E-postkod'), '123456');
    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Verifiera kod'),
    );
    await tester.pumpAndSettle();
    expect(entry.verifiedCode, '123456');
  });

  // Too many failed attempts gets its own message; other failures stay
  // generic so they reveal nothing about the account.
  for (final (error, message) in [
    (
      const SignInRateLimitedException(),
      'För många misslyckade försök. Vänta 15 minuter och försök igen.',
    ),
    (
      StateError('private detail'),
      'Inloggningen misslyckades. Kontrollera uppgifterna.',
    ),
  ]) {
    testWidgets('sign-in failure shows: $message', (tester) async {
      await tester.pumpWidget(_app(_EntryFake(), signInError: error));
      await tester.pumpAndSettle();
      await tester.enterText(_field('E-post'), 'member@example.com');
      await tester.enterText(_field('Lösenord'), 'wrong-password');
      await _tapVisible(tester, find.widgetWithText(FilledButton, 'Logga in'));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(find.textContaining('private detail'), findsNothing);
    });
  }

  testWidgets('forgot-password response remains neutral on backend failure', (
    tester,
  ) async {
    final entry = _EntryFake()..failReset = true;
    await tester.pumpWidget(_app(entry));
    await tester.pumpAndSettle();
    await tester.enterText(_field('E-post'), 'unknown@example.com');
    await _tapVisible(tester, find.text('Glömt lösenord?'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Om adressen är registrerad'), findsOneWidget);
  });

  testWidgets(
    'password recovery event takes precedence over authenticated shell',
    (tester) async {
      final entry = _EntryFake();
      await tester.pumpWidget(
        TeamZoneApp(
          environment: const AppEnvironment(name: 'test'),
          locale: const Locale('sv'),
          services: AppServices(
            identity: _Identity(status: SessionStatus.authenticated),
            authEntry: entry,
            isConfigured: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      entry.events.add(AuthEntryEvent.passwordRecovery);
      await tester.pumpAndSettle();
      expect(find.text('Nytt lösenord'), findsWidgets);
      await entry.events.close();
    },
  );

  test('OTP cooldown and expiry use deterministic time', () {
    var now = DateTime.utc(2026, 8, 23, 12);
    final controller = EmailChallengeController(now: () => now)..markSent();
    expect(controller.canResend, isFalse);
    expect(controller.isExpired, isFalse);
    now = now.add(const Duration(seconds: 61));
    expect(controller.canResend, isTrue);
    expect(controller.isExpired, isFalse);
    now = now.add(const Duration(minutes: 10));
    expect(controller.isExpired, isTrue);
    controller.dispose();
  });

  test('Supabase adapter uses exact safe Auth SDK contracts', () {
    final source = File(
      'lib/src/core/supabase/supabase_bootstrap.dart',
    ).readAsStringSync();
    expect(
      source,
      contains('shouldCreateUser: purpose == EmailChallengePurpose.signUp'),
    );
    expect(source, contains('type: OtpType.email'));
    expect(source, contains('resetPasswordForEmail'));
    expect(source, contains('AuthChangeEvent.passwordRecovery'));
    expect(source, contains("'teamzone://app/auth/callback'"));
    // Web follows the origin it runs on (test or production); Supabase Auth's
    // redirect allowlist decides which origins are accepted.
    expect(source, contains(r"'${Uri.base.origin}/auth/callback'"));
    expect(source, isNot(contains('service_role')));
  });
}

Finder _field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextFormField));

Widget _app(_EntryFake entry, {Object? signInError}) => TeamZoneApp(
  environment: const AppEnvironment(name: 'test'),
  locale: const Locale('sv'),
  services: AppServices(
    identity: _Identity(
      status: SessionStatus.unauthenticated,
      signInError: signInError,
    ),
    authEntry: entry,
    isConfigured: true,
  ),
);

class _EntryFake implements AuthEntryServices {
  final events = StreamController<AuthEntryEvent>.broadcast();
  int signUpCalls = 0;
  String? lastEmail;
  String? verifiedCode;
  EmailChallengePurpose? lastPurpose;
  bool failReset = false;
  AuthException? signUpError;

  @override
  Stream<AuthEntryEvent> get entryEvents => events.stream;

  @override
  Future<void> requestEmailChallenge({
    required String email,
    required EmailChallengePurpose purpose,
    bool invited = false,
  }) async {
    lastEmail = email;
    lastPurpose = purpose;
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    if (failReset) throw StateError('private detail');
  }

  int invitationSignUpCalls = 0;
  InvitationSignUpResult invitationSignUpResult =
      InvitationSignUpResult.created;

  @override
  Future<InvitationSignUpResult> signUpFromInvitation({
    required String token,
    required String password,
  }) async {
    invitationSignUpCalls += 1;
    return invitationSignUpResult;
  }

  @override
  Future<PasswordSignUpResult> signUpWithPassword({
    required String email,
    required String password,
    bool invited = false,
  }) async {
    signUpCalls += 1;
    lastEmail = email;
    if (signUpError case final error?) throw error;
    return const PasswordSignUpResult(verificationRequired: true);
  }

  @override
  Future<void> updatePassword({required String password}) async {}

  @override
  Future<void> verifyEmailChallenge({
    required String email,
    required String code,
  }) async {
    verifiedCode = code;
  }
}

class _Identity implements IdentityServices {
  _Identity({required this.status, this.signInError});
  final SessionStatus status;
  final Object? signInError;
  @override
  SessionStatus get sessionStatus => status;
  @override
  Stream<SessionStatus> get sessionChanges => const Stream.empty();
  @override
  Future<List<TeamZoneContext>> getContexts() async => const [];
  @override
  Future<TeamZoneProfile> getProfile() async =>
      const TeamZoneProfile(id: 'profile', displayName: 'Test', locale: 'sv');
  @override
  Future<void> signIn({required String email, required String password}) async {
    if (signInError case final error?) throw error;
  }

  @override
  Future<void> signOut() async {}
}

/// The sign-in pages scroll on the test screen; brings the target into
/// view before tapping it.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}
