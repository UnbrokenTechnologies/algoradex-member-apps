import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:algoradex_member_mobile/data/interfaces/auth_gateway.dart';

class SupabaseAuthGateway implements AuthGateway {
  SupabaseAuthGateway(this._client);

  final SupabaseClient _client;

  @override
  Stream<AuthSessionEvent> get authChanges {
    return _client.auth.onAuthStateChange.map((state) {
      final user = state.session?.user;
      final summary = user == null
          ? null
          : AuthUserSummary(id: user.id, email: user.email);
      final kind = switch (state.event) {
        AuthChangeEvent.initialSession => AuthEventKind.initial,
        AuthChangeEvent.signedIn => AuthEventKind.signedIn,
        AuthChangeEvent.signedOut => AuthEventKind.signedOut,
        AuthChangeEvent.tokenRefreshed => AuthEventKind.tokenRefreshed,
        AuthChangeEvent.passwordRecovery => AuthEventKind.passwordRecovery,
        AuthChangeEvent.userUpdated => AuthEventKind.userUpdated,
        AuthChangeEvent.mfaChallengeVerified => AuthEventKind.signedIn,
        _ => AuthEventKind.tokenRefreshed,
      };
      return AuthSessionEvent(kind: kind, user: summary);
    });
  }

  @override
  AuthUserSummary? get currentUser {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return AuthUserSummary(id: user.id, email: user.email);
  }

  @override
  Future<AuthUserSummary?> restoreSession() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    if (session.isExpired) {
      try {
        final refreshed = await _client.auth.refreshSession();
        final user = refreshed.session?.user;
        return user == null
            ? null
            : AuthUserSummary(id: user.id, email: user.email);
      } catch (_) {
        return null;
      }
    }
    return AuthUserSummary(id: session.user.id, email: session.user.email);
  }

  @override
  Future<AuthUserSummary> signIn({
    required String email,
    required String password,
  }) async {
    final res = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw const AuthException('Unable to sign in. Please try again.');
    }
    return AuthUserSummary(id: user.id, email: user.email);
  }

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String fullName,
    required String countryName,
    required String phone,
    String? sponsorCode,
    String? redirectTo,
  }) async {
    final normalizedSponsor = sponsorCode?.trim().toUpperCase();
    final res = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: redirectTo,
      data: <String, dynamic>{
        'full_name': fullName.trim(),
        'country': countryName,
        'phone': phone.trim(),
        'sponsor_code': (normalizedSponsor == null || normalizedSponsor.isEmpty)
            ? null
            : normalizedSponsor,
      },
    );
    final user = res.user;
    final hasSession = res.session != null;
    return SignUpOutcome(
      hasActiveSession: hasSession,
      requiresEmailConfirmation: user != null && !hasSession,
      user: user == null
          ? null
          : AuthUserSummary(id: user.id, email: user.email),
    );
  }

  @override
  Future<void> resetPasswordForEmail({
    required String email,
    String? redirectTo,
  }) async {
    await _client.auth.resetPasswordForEmail(
      email.trim().toLowerCase(),
      redirectTo: redirectTo,
    );
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<void> verifyCurrentAndChangePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: currentPassword,
      );
    } on AuthException {
      throw Exception('Current password is incorrect.');
    }
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<bool> handleAuthDeepLink(Uri uri) async {
    try {
      await _client.auth.getSessionFromUrl(uri);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
