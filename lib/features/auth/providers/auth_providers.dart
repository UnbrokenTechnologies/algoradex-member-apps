import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:algoradex_member_mobile/core/storage/secure_kv_storage.dart';
import 'package:algoradex_member_mobile/data/interfaces/auth_gateway.dart';
import 'package:algoradex_member_mobile/data/interfaces/market_gateway.dart';
import 'package:algoradex_member_mobile/data/interfaces/member_repository.dart';
import 'package:algoradex_member_mobile/data/interfaces/wallet_gateway.dart';
import 'package:algoradex_member_mobile/data/models/profile.dart';
import 'package:algoradex_member_mobile/data/repositories/binance_market_gateway.dart';
import 'package:algoradex_member_mobile/data/repositories/reown_wallet_gateway.dart';
import 'package:algoradex_member_mobile/data/repositories/supabase_auth_gateway.dart';
import 'package:algoradex_member_mobile/data/repositories/supabase_member_repository.dart';

final secureKvStorageProvider = Provider<SecureKvStorage>(
  (ref) => FlutterSecureKvStorage(),
);

final authGatewayProvider = Provider<AuthGateway>(
  (ref) => SupabaseAuthGateway(Supabase.instance.client),
);

final memberRepositoryProvider = Provider<MemberRepository>(
  (ref) => SupabaseMemberRepository(Supabase.instance.client),
);

final walletGatewayProvider = Provider<WalletGateway>(
  (ref) => ReownWalletGateway(),
);

final marketGatewayProvider = Provider<MarketGateway>(
  (ref) => BinanceMarketGateway(),
);

/// Theme mode preference persisted in OS-protected storage (light / dark / system).
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._storage) : super(ThemeMode.system) {
    _load();
  }

  final SecureKvStorage _storage;
  static const _key = 'algoradex_theme_mode';

  Future<void> _load() async {
    try {
      final raw = await _storage.read(_key);
      if (raw == 'light') state = ThemeMode.light;
      if (raw == 'dark') state = ThemeMode.dark;
      if (raw == 'system') state = ThemeMode.system;
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final val = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    try {
      await _storage.write(_key, val);
    } catch (_) {}
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(ref.watch(secureKvStorageProvider)),
);

enum AuthAccessStatus {
  restoring,
  unauthenticated,
  passwordRecovery,
  verifyingAccess,
  authenticated,
  blocked,
  verificationFailed,
}

class AuthSessionState {
  const AuthSessionState({
    required this.status,
    this.user,
    this.profile,
    this.blockedReason,
    this.errorMessage,
    this.pendingReferralCode,
  });

  final AuthAccessStatus status;
  final AuthUserSummary? user;
  final MemberProfile? profile;
  final String? blockedReason;
  final String? errorMessage;
  final String? pendingReferralCode;

  bool get isSignedIn =>
      status == AuthAccessStatus.authenticated ||
      status == AuthAccessStatus.blocked ||
      status == AuthAccessStatus.verifyingAccess ||
      status == AuthAccessStatus.verificationFailed;

  AuthSessionState copyWith({
    AuthAccessStatus? status,
    AuthUserSummary? user,
    MemberProfile? profile,
    String? blockedReason,
    String? errorMessage,
    String? pendingReferralCode,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      profile: clearUser ? null : (profile ?? this.profile),
      blockedReason: clearUser ? null : (blockedReason ?? this.blockedReason),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pendingReferralCode: pendingReferralCode ?? this.pendingReferralCode,
    );
  }
}

class AuthController extends StateNotifier<AuthSessionState> {
  AuthController({
    required AuthGateway authGateway,
    required MemberRepository memberRepository,
    required WalletGateway walletGateway,
    required SecureKvStorage secureStorage,
  }) : _auth = authGateway,
       _repo = memberRepository,
       _wallet = walletGateway,
       _storage = secureStorage,
       super(const AuthSessionState(status: AuthAccessStatus.restoring)) {
    _init();
  }

  final AuthGateway _auth;
  final MemberRepository _repo;
  final WalletGateway _wallet;
  final SecureKvStorage _storage;
  StreamSubscription<AuthSessionEvent>? _sub;
  String? _activeUserId;

  Future<void> _init() async {
    _sub = _auth.authChanges.listen((event) async {
      if (event.kind == AuthEventKind.passwordRecovery) {
        state = AuthSessionState(
          status: AuthAccessStatus.passwordRecovery,
          user: event.user,
          pendingReferralCode: state.pendingReferralCode,
        );
        return;
      }
      if (event.kind == AuthEventKind.signedOut) {
        await _clearMemberRuntimeState();
        state = AuthSessionState(
          status: AuthAccessStatus.unauthenticated,
          pendingReferralCode: state.pendingReferralCode,
        );
        return;
      }
      if (event.user != null &&
          state.status != AuthAccessStatus.passwordRecovery) {
        await _verifyUserAccess(event.user!);
      } else if (event.user == null && event.kind == AuthEventKind.initial) {
        state = AuthSessionState(
          status: AuthAccessStatus.unauthenticated,
          pendingReferralCode: state.pendingReferralCode,
        );
      }
    });

    final restored = await _auth.restoreSession();
    if (state.status == AuthAccessStatus.passwordRecovery) return;
    if (restored == null) {
      state = AuthSessionState(
        status: AuthAccessStatus.unauthenticated,
        pendingReferralCode: state.pendingReferralCode,
      );
    } else {
      await _verifyUserAccess(restored);
    }
  }

  Future<void> _verifyUserAccess(AuthUserSummary user) async {
    final switchedAccount = _activeUserId != null && _activeUserId != user.id;
    if (switchedAccount) {
      await _clearMemberRuntimeState();
    }
    _activeUserId = user.id;

    if (state.status != AuthAccessStatus.authenticated) {
      state = AuthSessionState(
        status: AuthAccessStatus.verifyingAccess,
        user: user,
        pendingReferralCode: state.pendingReferralCode,
      );
    }

    try {
      final profile = await _repo.fetchProfile(user.id);
      if (profile == null) {
        state = AuthSessionState(
          status: AuthAccessStatus.verificationFailed,
          user: user,
          errorMessage:
              'Unable to load your member profile. Please retry or sign out.',
          pendingReferralCode: state.pendingReferralCode,
        );
        return;
      }
      if (profile.isBlocked) {
        state = AuthSessionState(
          status: AuthAccessStatus.blocked,
          user: user,
          profile: profile,
          blockedReason: profile.blockedReason,
          pendingReferralCode: state.pendingReferralCode,
        );
        return;
      }
      state = AuthSessionState(
        status: AuthAccessStatus.authenticated,
        user: user,
        profile: profile,
        pendingReferralCode: state.pendingReferralCode,
      );
    } catch (_) {
      // Never assume unblocked when verification fails; lock protected actions until verified.
      state = AuthSessionState(
        status: AuthAccessStatus.verificationFailed,
        user: user,
        errorMessage:
            'Could not verify account status. Check your connection and retry.',
        pendingReferralCode: state.pendingReferralCode,
      );
    }
  }

  Future<void> refreshAccessCheck() async {
    final current = state.user ?? _auth.currentUser;
    if (current == null) {
      state = AuthSessionState(
        status: AuthAccessStatus.unauthenticated,
        pendingReferralCode: state.pendingReferralCode,
      );
      return;
    }
    await _verifyUserAccess(current);
  }

  /// Verifies that the signed-in member is still unblocked before sensitive operations.
  Future<MemberProfile> ensureUnblockedBeforeAction() async {
    final user = state.user;
    if (user == null) {
      throw Exception('You are not signed in.');
    }
    final profile = await _repo.fetchProfile(user.id);
    if (profile == null) {
      throw Exception('Could not verify your account access. Please retry.');
    }
    if (profile.isBlocked) {
      state = AuthSessionState(
        status: AuthAccessStatus.blocked,
        user: user,
        profile: profile,
        blockedReason: profile.blockedReason,
        pendingReferralCode: state.pendingReferralCode,
      );
      throw Exception(
        profile.blockedReason?.isNotEmpty == true
            ? 'Your account is blocked: ${profile.blockedReason}'
            : 'Your account is blocked. Please contact support.',
      );
    }
    state = state.copyWith(
      profile: profile,
      status: AuthAccessStatus.authenticated,
    );
    return profile;
  }

  void setPendingReferralCode(String? code) {
    state = state.copyWith(pendingReferralCode: code);
  }

  void enterRecoveryMode([AuthUserSummary? user]) {
    state = AuthSessionState(
      status: AuthAccessStatus.passwordRecovery,
      user: user ?? state.user,
      pendingReferralCode: state.pendingReferralCode,
    );
  }

  Future<void> signOut() async {
    await _clearMemberRuntimeState();
    await _auth.signOut();
    _activeUserId = null;
    state = AuthSessionState(
      status: AuthAccessStatus.unauthenticated,
      pendingReferralCode: state.pendingReferralCode,
    );
  }

  Future<void> _clearMemberRuntimeState() async {
    try {
      await _wallet.disconnect();
    } catch (_) {}
    if (_activeUserId != null) {
      try {
        await _storage.delete('kyc_signed_cache_$_activeUserId');
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthSessionState>(
      (ref) => AuthController(
        authGateway: ref.watch(authGatewayProvider),
        memberRepository: ref.watch(memberRepositoryProvider),
        walletGateway: ref.watch(walletGatewayProvider),
        secureStorage: ref.watch(secureKvStorageProvider),
      ),
    );
