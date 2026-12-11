import 'package:flutter/foundation.dart';

enum AuthEntryEvent { passwordRecovery }

enum EmailChallengePurpose { signIn, signUp }

/// Konto direkt från inbjudan (invitation-signup).
enum InvitationSignUpResult { created, accountExists, invalid, weakPassword }

class PasswordSignUpResult {
  const PasswordSignUpResult({required this.verificationRequired});

  final bool verificationRequired;
}

abstract interface class AuthEntryServices {
  Stream<AuthEntryEvent> get entryEvents;

  // [invited] is set when the account is created from an invitation: the
  // verification e-mail says so. Only a flag, never text, since anyone can
  // call sign-up and the e-mail goes out from TeamZone.

  Future<PasswordSignUpResult> signUpWithPassword({
    required String email,
    required String password,
    bool invited = false,
  });

  Future<void> requestEmailChallenge({
    required String email,
    required EmailChallengePurpose purpose,
    bool invited = false,
  });

  Future<void> verifyEmailChallenge({
    required String email,
    required String code,
  });

  /// Creates an already verified account for the address a mailed
  /// invitation went to; [token] is its code. The caller then signs in.
  Future<InvitationSignUpResult> signUpFromInvitation({
    required String token,
    required String password,
  });

  Future<void> requestPasswordReset({required String email});

  Future<void> updatePassword({required String password});
}

class UnconfiguredAuthEntryServices implements AuthEntryServices {
  const UnconfiguredAuthEntryServices();

  Never get _unavailable =>
      throw StateError('Authentication is not configured.');

  @override
  Stream<AuthEntryEvent> get entryEvents => const Stream.empty();

  @override
  Future<void> requestEmailChallenge({
    required String email,
    required EmailChallengePurpose purpose,
    bool invited = false,
  }) async => _unavailable;

  @override
  Future<void> requestPasswordReset({required String email}) async =>
      _unavailable;

  @override
  Future<InvitationSignUpResult> signUpFromInvitation({
    required String token,
    required String password,
  }) async => _unavailable;

  @override
  Future<PasswordSignUpResult> signUpWithPassword({
    required String email,
    required String password,
    bool invited = false,
  }) async => _unavailable;

  @override
  Future<void> updatePassword({required String password}) async => _unavailable;

  @override
  Future<void> verifyEmailChallenge({
    required String email,
    required String code,
  }) async => _unavailable;
}

class EmailChallengeController extends ChangeNotifier {
  EmailChallengeController({
    DateTime Function()? now,
    this.cooldown = const Duration(seconds: 60),
    this.validFor = const Duration(minutes: 10),
  }) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final Duration cooldown;
  final Duration validFor;
  DateTime? _sentAt;

  bool get hasChallenge => _sentAt != null;
  bool get isExpired {
    final sent = _sentAt;
    return sent != null && !_now().isBefore(sent.add(validFor));
  }

  Duration get resendWait {
    final sent = _sentAt;
    if (sent == null) return Duration.zero;
    final remaining = sent.add(cooldown).difference(_now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool get canResend => hasChallenge && resendWait == Duration.zero;

  void markSent() {
    _sentAt = _now();
    notifyListeners();
  }

  void tick() => notifyListeners();

  void clear() {
    _sentAt = null;
    notifyListeners();
  }
}
