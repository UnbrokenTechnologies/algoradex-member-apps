import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:algoradex_member_mobile/features/activity/screens/transactions_screen.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/auth/screens/blocked_account_screen.dart';
import 'package:algoradex_member_mobile/features/auth/screens/forgot_password_screen.dart';
import 'package:algoradex_member_mobile/features/auth/screens/login_screen.dart';
import 'package:algoradex_member_mobile/features/auth/screens/register_screen.dart';
import 'package:algoradex_member_mobile/features/auth/screens/reset_password_screen.dart';
import 'package:algoradex_member_mobile/features/auth/screens/splash_screen.dart';
import 'package:algoradex_member_mobile/features/dashboard/screens/dashboard_screen.dart';
import 'package:algoradex_member_mobile/features/invest/screens/invest_hub_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/change_password_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/check_in_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/kyc_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/more_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/notifications_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/profile_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/refer_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/support_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/teams_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/white_paper_screen.dart';
import 'package:algoradex_member_mobile/features/shell/member_shell.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/buy_token_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/deposit_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/fund_transfer_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/wallet_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/withdrawal_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthSessionState>(authControllerProvider, (_, _) {
      notifyListeners();
    });
  }
}

Page<void> _motionPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 210),
    reverseTransitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 180),
    child: child,
    transitionsBuilder: (ctx, animation, _, pageChild) {
      if (reduced) return pageChild;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(opacity: curved, child: pageChild);
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshListenable.dispose);

  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      // Never expose admin routes under any circumstance.
      if (loc == '/admin' || loc.startsWith('/admin/')) {
        return auth.status == AuthAccessStatus.authenticated
            ? '/dashboard'
            : '/login';
      }

      switch (auth.status) {
        case AuthAccessStatus.restoring:
        case AuthAccessStatus.verifyingAccess:
          return loc == '/splash' ? null : '/splash';
        case AuthAccessStatus.passwordRecovery:
          return loc == '/reset-password' ? null : '/reset-password';
        case AuthAccessStatus.blocked:
          return loc == '/blocked' ? null : '/blocked';
        case AuthAccessStatus.verificationFailed:
          return loc == '/access-error' ? null : '/access-error';
        case AuthAccessStatus.unauthenticated:
          const publicAuthRoutes = {
            '/login',
            '/register',
            '/forgot-password',
            '/reset-password',
          };
          return publicAuthRoutes.contains(loc) ? null : '/login';
        case AuthAccessStatus.authenticated:
          const nonMemberRoutes = {
            '/splash',
            '/login',
            '/register',
            '/forgot-password',
            '/reset-password',
            '/blocked',
            '/access-error',
          };
          if (nonMemberRoutes.contains(loc)) return '/dashboard';
          return null;
      }
    },
    errorBuilder: (context, state) => const DashboardScreen(),
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (c, s) => _motionPage(c, s, const SplashScreen()),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (c, s) => _motionPage(c, s, const LoginScreen()),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (c, s) => _motionPage(
          c,
          s,
          RegisterScreen(initialReferralCode: s.uri.queryParameters['ref']),
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (c, s) => _motionPage(c, s, const ForgotPasswordScreen()),
      ),
      GoRoute(
        path: '/reset-password',
        pageBuilder: (c, s) => _motionPage(c, s, const ResetPasswordScreen()),
      ),
      GoRoute(
        path: '/blocked',
        pageBuilder: (c, s) => _motionPage(c, s, const BlockedAccountScreen()),
      ),
      GoRoute(
        path: '/access-error',
        pageBuilder: (c, s) =>
            _motionPage(c, s, const AccessVerificationScreen()),
      ),

      // 5 Bottom Tabs with independent navigation stacks and preserved scroll state
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MemberShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                pageBuilder: (c, s) =>
                    _motionPage(c, s, const DashboardScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wallet',
                pageBuilder: (c, s) => _motionPage(c, s, const WalletScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/investment',
                pageBuilder: (c, s) =>
                    _motionPage(c, s, const InvestHubScreen(initialSection: 0)),
              ),
              GoRoute(
                path: '/trading-bot',
                pageBuilder: (c, s) =>
                    _motionPage(c, s, const InvestHubScreen(initialSection: 1)),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                pageBuilder: (c, s) =>
                    _motionPage(c, s, const TransactionsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                pageBuilder: (c, s) => _motionPage(c, s, const MoreScreen()),
              ),
            ],
          ),
        ],
      ),

      // Member detail routes
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/deposit',
        pageBuilder: (c, s) => _motionPage(c, s, const DepositScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/withdrawal',
        pageBuilder: (c, s) => _motionPage(c, s, const WithdrawalScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/fund-transfer',
        pageBuilder: (c, s) => _motionPage(c, s, const FundTransferScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/buy-token',
        pageBuilder: (c, s) => _motionPage(c, s, const BuyTokenScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/profile',
        pageBuilder: (c, s) => _motionPage(c, s, const ProfileScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/change-password',
        pageBuilder: (c, s) => _motionPage(c, s, const ChangePasswordScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/kyc',
        pageBuilder: (c, s) => _motionPage(c, s, const KycScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/refer',
        pageBuilder: (c, s) => _motionPage(c, s, const ReferScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/teams',
        pageBuilder: (c, s) => _motionPage(c, s, const TeamsScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/check-in',
        pageBuilder: (c, s) => _motionPage(c, s, const CheckInScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/notifications',
        pageBuilder: (c, s) => _motionPage(c, s, const NotificationsScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/support',
        pageBuilder: (c, s) => _motionPage(c, s, const SupportScreen()),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: '/white-paper',
        pageBuilder: (c, s) => _motionPage(c, s, const WhitePaperScreen()),
      ),
    ],
  );
});
