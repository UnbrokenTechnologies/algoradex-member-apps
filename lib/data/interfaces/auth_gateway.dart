enum AuthEventKind {
  initial,
  signedIn,
  signedOut,
  tokenRefreshed,
  passwordRecovery,
  userUpdated,
}

class AuthUserSummary {
  const AuthUserSummary({required this.id, this.email});

  final String id;
  final String? email;
}

class AuthSessionEvent {
  const AuthSessionEvent({required this.kind, this.user});

  final AuthEventKind kind;
  final AuthUserSummary? user;
}

class SignUpOutcome {
  const SignUpOutcome({
    required this.hasActiveSession,
    required this.requiresEmailConfirmation,
    this.user,
  });

  final bool hasActiveSession;
  final bool requiresEmailConfirmation;
  final AuthUserSummary? user;
}

abstract class AuthGateway {
  Stream<AuthSessionEvent> get authChanges;
  AuthUserSummary? get currentUser;
  Future<AuthUserSummary?> restoreSession();

  Future<AuthUserSummary> signIn({
    required String email,
    required String password,
  });

  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String fullName,
    required String countryName,
    required String phone,
    String? sponsorCode,
    String? redirectTo,
  });

  Future<void> resetPasswordForEmail({
    required String email,
    String? redirectTo,
  });

  Future<void> updatePassword(String newPassword);

  Future<void> verifyCurrentAndChangePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  });

  Future<bool> handleAuthDeepLink(Uri uri);

  Future<void> signOut();
}
