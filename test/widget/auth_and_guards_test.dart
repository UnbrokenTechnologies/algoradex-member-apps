import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:algoradex_member_mobile/app/app.dart';
import 'package:algoradex_member_mobile/app/router.dart';
import 'package:algoradex_member_mobile/data/interfaces/auth_gateway.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';

import '../fixtures/fakes.dart';

Widget buildTestApp({
  required FakeAuthGateway auth,
  required FakeMemberRepository repo,
  required FakeWalletGateway wallet,
  required FakeMarketGateway market,
  InMemorySecureKvStorage? storage,
}) {
  return ProviderScope(
    overrides: [
      secureKvStorageProvider.overrideWithValue(
        storage ?? InMemorySecureKvStorage(),
      ),
      authGatewayProvider.overrideWithValue(auth),
      memberRepositoryProvider.overrideWithValue(repo),
      walletGatewayProvider.overrideWithValue(wallet),
      marketGatewayProvider.overrideWithValue(market),
    ],
    child: const AlgoradexApp(enableDeepLinks: false),
  );
}

void main() {
  testWidgets('unauthenticated launch routes to Member Sign In', (
    tester,
  ) async {
    final auth = FakeAuthGateway();
    final repo = FakeMemberRepository();
    final wallet = FakeWalletGateway();
    final market = FakeMarketGateway();

    await tester.pumpWidget(
      buildTestApp(auth: auth, repo: repo, wallet: wallet, market: market),
    );
    await tester.pumpAndSettle();

    expect(find.text('Member Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    auth.dispose();
    wallet.dispose();
  });

  testWidgets(
    'blocked user sees BlockedAccountScreen with reason and Sign Out only',
    (tester) async {
      final user = const AuthUserSummary(
        id: 'blocked-1',
        email: 'b@example.com',
      );
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['blocked-1'] = sampleProfile(
          id: 'blocked-1',
          isBlocked: true,
          blockedReason: 'KYC rejected 3 times',
        );
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      await tester.pumpWidget(
        buildTestApp(auth: auth, repo: repo, wallet: wallet, market: market),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account Blocked'), findsOneWidget);
      expect(find.textContaining('KYC rejected 3 times'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
      expect(find.text('Available Wallet Balance'), findsNothing);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'access verification failure locks protected actions and allows Retry',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..throwOnProfileFetch = true
        ..profiles['user-1'] = sampleProfile(id: 'user-1')
        ..wallets['user-1'] = sampleWallet(userId: 'user-1');
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      await tester.pumpWidget(
        buildTestApp(auth: auth, repo: repo, wallet: wallet, market: market),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unable to Verify Account Access'), findsOneWidget);
      expect(find.text('Retry Verification'), findsOneWidget);

      repo.throwOnProfileFetch = false;
      await tester.tap(find.text('Retry Verification'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back, Priya'), findsOneWidget);
      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'recovery event routes to Set New Password and /admin is never exposed',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(id: 'user-1')
        ..wallets['user-1'] = sampleWallet(userId: 'user-1');
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      await tester.pumpWidget(
        buildTestApp(auth: auth, repo: repo, wallet: wallet, market: market),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AlgoradexApp)),
      );

      // Attempt navigating to /admin -> guarded away to /dashboard
      container.read(appRouterProvider).go('/admin');
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Priya'), findsOneWidget);

      // Password recovery event -> /reset-password
      auth.emitEvent(AuthEventKind.passwordRecovery, user);
      await tester.pumpAndSettle();
      expect(find.text('Set New Password'), findsOneWidget);
      expect(find.text('Choose a new password'), findsOneWidget);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets('account switch clears prior member state and loads new member', (
    tester,
  ) async {
    final u1 = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
    final u2 = const AuthUserSummary(id: 'user-2', email: 'u2@example.com');
    final auth = FakeAuthGateway(initialUser: u1);
    final repo = FakeMemberRepository()
      ..profiles['user-1'] = sampleProfile(id: 'user-1', name: 'Priya Sharma')
      ..wallets['user-1'] = sampleWallet(userId: 'user-1', balance: '500.00')
      ..profiles['user-2'] = sampleProfile(
        id: 'user-2',
        name: 'Rahul Verma',
        code: 'MID2002',
      )
      ..wallets['user-2'] = sampleWallet(userId: 'user-2', balance: '99.50');
    final wallet = FakeWalletGateway();
    final market = FakeMarketGateway();

    await tester.pumpWidget(
      buildTestApp(auth: auth, repo: repo, wallet: wallet, market: market),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome back, Priya'), findsOneWidget);
    expect(find.text('\$500.00'), findsOneWidget);

    auth.emitEvent(AuthEventKind.signedOut);
    await tester.pumpAndSettle();
    expect(find.text('Member Sign In'), findsOneWidget);
    expect(wallet.disconnectCalls, greaterThanOrEqualTo(1));

    auth.emitEvent(AuthEventKind.signedIn, u2);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Rahul'), findsOneWidget);
    expect(find.text('\$99.50'), findsOneWidget);
    expect(find.text('Welcome back, Priya'), findsNothing);

    auth.dispose();
    wallet.dispose();
  });
}
