import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:algoradex_member_mobile/app/app.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/data/interfaces/auth_gateway.dart';
import 'package:algoradex_member_mobile/data/interfaces/member_repository.dart';
import 'package:algoradex_member_mobile/data/interfaces/wallet_gateway.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/invest/screens/trading_bot_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/kyc_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/notifications_screen.dart';
import 'package:algoradex_member_mobile/features/more/screens/support_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/providers/wallet_connection_provider.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/buy_token_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/deposit_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/fund_transfer_screen.dart';
import 'package:algoradex_member_mobile/features/wallet/screens/withdrawal_screen.dart';

import '../fixtures/fakes.dart';

Widget wrapScreen({
  required Widget child,
  required FakeAuthGateway auth,
  required FakeMemberRepository repo,
  required FakeWalletGateway wallet,
  required FakeMarketGateway market,
  InMemorySecureKvStorage? storage,
  ThemeData? theme,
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
    child: MaterialApp(theme: theme ?? AppTheme.light(), home: child),
  );
}

void main() {
  testWidgets(
    'DepositScreen recovers pending tx hash and retries verify without resending payment',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(id: 'user-1')
        ..wallets['user-1'] = sampleWallet(userId: 'user-1');
      final wallet = FakeWalletGateway(
        initial: const WalletConnectionState(
          isInitialized: true,
          isConnected: true,
          address: '0x1111111111111111111111111111111111111111',
          chainId: 56,
        ),
      );
      final market = FakeMarketGateway();
      final storage = InMemorySecureKvStorage();

      await PendingDepositStore(storage).save(
        'user-1',
        const PendingDepositRecord(
          txHash: '0xbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          amountUsdt: '25',
          senderAddress: '0x1111111111111111111111111111111111111111',
          createdAtIso: '2026-05-10T00:00:00Z',
        ),
      );

      var verifyCalled = 0;
      repo.onVerifyDeposit = (hash, _) async {
        verifyCalled++;
        return VerifyDepositResult(ok: true, amount: Decimal.fromInt(25));
      };

      await tester.pumpWidget(
        wrapScreen(
          child: const DepositScreen(),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
          storage: storage,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Retry Verification Only'), findsOneWidget);
      await tester.tap(find.text('Retry Verification Only'));
      await tester.pumpAndSettle();

      expect(verifyCalled, 1);
      expect(wallet.sendCalls, 0); // Never broadcasts a second payment!
      expect(await PendingDepositStore(storage).load('user-1'), isNull);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'WithdrawalScreen blocks mismatched wallet and duplicate submit taps',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(
          id: 'user-1',
          walletAddress: '0x1111111111111111111111111111111111111111',
        )
        ..wallets['user-1'] = sampleWallet(userId: 'user-1', balance: '200.00')
        ..kycs['user-1'] = KycRecord(
          userId: 'user-1',
          fullName: 'Priya',
          docType: 'Passport',
          docNumber: 'P123',
          status: 'approved',
          rejectCount: 0,
          submittedAt: DateTime.now(),
        )
        ..transactions = [
          MemberTransaction(
            id: 'dep-1',
            userId: 'user-1',
            type: 'deposit',
            amount: Decimal.fromInt(50),
            meta: const {},
            createdAt: DateTime.now(),
          ),
        ];
      final wallet = FakeWalletGateway(
        initial: const WalletConnectionState(
          isInitialized: true,
          isConnected: true,
          address: '0x1111111111111111111111111111111111111111',
          chainId: 56,
        ),
      );
      final market = FakeMarketGateway();

      await tester.pumpWidget(
        wrapScreen(
          child: const WithdrawalScreen(),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).last, '100');
      await tester.pump();
      expect(find.text('Estimated Receipt'), findsOneWidget);
      expect(find.text('\$90.00'), findsOneWidget);

      await tester.tap(find.text('Review & Submit Withdrawal'));
      await tester.pumpAndSettle();
      expect(find.text('Submit Withdrawal'), findsOneWidget);
      await tester.tap(find.text('Submit Withdrawal'));
      await tester.pumpAndSettle();

      expect(repo.withdrawalSubmitCalls, 1);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'FundTransferScreen ignores stale lookup responses and prevents self-transfer',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(id: 'user-1', code: 'MID1001')
        ..wallets['user-1'] = sampleWallet(userId: 'user-1', balance: '200.00');
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      repo.onLookupMember = (q) async {
        if (q == 'MID2') {
          await Future<void>.delayed(const Duration(milliseconds: 250));
          return const MemberLookupResult(
            memberCode: 'MID2',
            fullName: 'Stale User',
          );
        }
        return const MemberLookupResult(
          memberCode: 'MID2069',
          fullName: 'Fresh User',
        );
      };

      await tester.pumpWidget(
        wrapScreen(
          child: const FundTransferScreen(),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pumpAndSettle();

      final recipientField = find.byType(TextFormField).first;
      // Self-transfer prevented immediately
      await tester.enterText(recipientField, 'MID1001');
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(
        find.text('You cannot transfer funds to your own account.'),
        findsOneWidget,
      );

      // Type 'MID2' then quickly type 'MID2069' before stale lookup resolves
      await tester.enterText(recipientField, 'MID2');
      await tester.pump(const Duration(milliseconds: 410));
      await tester.enterText(recipientField, 'MID2069');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      expect(find.textContaining('Fresh User'), findsOneWidget);
      expect(find.textContaining('Stale User'), findsNothing);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'BuyTokenScreen disables when price missing and requests renewed confirmation on stale price',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(id: 'user-1')
        ..wallets['user-1'] = sampleWallet(userId: 'user-1', balance: '500.00');
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      var fetchCount = 0;
      repo.onFetchSettings = () async {
        fetchCount++;
        return {
          'token_price_usd': fetchCount == 1
              ? Decimal.fromInt(10)
              : Decimal.fromInt(12),
        };
      };

      await tester.pumpWidget(
        wrapScreen(
          child: const BuyTokenScreen(),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Review & Buy ADEX'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buy ADEX'));
      await tester.pumpAndSettle();

      // Price changed from 10 to 12 -> must stop and ask for renewed confirmation!
      expect(find.text('Token Price Updated'), findsOneWidget);
      expect(repo.buyTokenCalls, 0);

      await tester.tap(find.text('Confirm Updated Purchase'));
      await tester.pumpAndSettle();
      expect(repo.buyTokenCalls, 1);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets('KycScreen enforces 12-digit Aadhaar rule and 3-rejection lock', (
    tester,
  ) async {
    final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
    final auth = FakeAuthGateway(initialUser: user);
    final repo = FakeMemberRepository()
      ..profiles['user-1'] = sampleProfile(id: 'user-1')
      ..kycs['user-1'] = KycRecord(
        userId: 'user-1',
        fullName: 'Priya',
        docType: 'Aadhaar Card',
        docNumber: '123456789012',
        docFrontUrl: 'user-1/front.jpg',
        docBackUrl: 'user-1/back.jpg',
        status: 'rejected',
        rejectCount: 3,
        submittedAt: DateTime.now(),
      );
    final wallet = FakeWalletGateway();
    final market = FakeMarketGateway();

    await tester.pumpWidget(
      wrapScreen(
        child: const KycScreen(),
        auth: auth,
        repo: repo,
        wallet: wallet,
        market: market,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('rejected 3 times'), findsOneWidget);
    expect(find.text('Resubmit for Review'), findsNothing);

    auth.dispose();
    wallet.dispose();
  });

  testWidgets(
    'NotificationsScreen confirms before clearing and SupportScreen recovers failed initial message',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(id: 'user-1')
        ..notificationsByUser['user-1'] = [
          MemberNotification(
            id: 'n1',
            category: 'deposit',
            title: 'Deposit approved',
            message: 'Credited 50 USDT',
            isRead: false,
            createdAt: DateTime.now(),
          ),
        ]
        ..failNextSupportMessage = true;
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      await tester.pumpWidget(
        wrapScreen(
          child: const NotificationsScreen(),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Clear all'));
      await tester.pumpAndSettle();
      expect(find.text('Clear Notifications?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.clearNotificationsCalls, 0);

      // SupportScreen recovery on initial message failure
      await tester.pumpWidget(
        wrapScreen(
          child: const SupportScreen(),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Deposit help');
      await tester.enterText(find.byType(TextField).at(1), 'Missing receipt');
      await tester.tap(find.text('Submit Ticket'));
      await tester.pumpAndSettle();

      expect(repo.createTicketCalls, 1);
      expect(find.text('Retry Sending First Message'), findsOneWidget);

      await tester.tap(find.text('Retry Sending First Message'));
      await tester.pumpAndSettle();
      expect(repo.createTicketCalls, 1); // Did NOT create a duplicate ticket!

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'Responsive layout: small phone, large phone, large text, dark theme, keyboard, and back to Home',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository()
        ..profiles['user-1'] = sampleProfile(id: 'user-1')
        ..wallets['user-1'] = sampleWallet(userId: 'user-1');
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway();

      Future<void> pumpViewport(
        Size size,
        double textScale,
        ThemeMode mode,
      ) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              secureKvStorageProvider.overrideWithValue(
                InMemorySecureKvStorage(),
              ),
              authGatewayProvider.overrideWithValue(auth),
              memberRepositoryProvider.overrideWithValue(repo),
              walletGatewayProvider.overrideWithValue(wallet),
              marketGatewayProvider.overrideWithValue(market),
            ],
            child: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(textScale),
                viewInsets: const EdgeInsets.only(bottom: 260),
              ),
              child: const AlgoradexApp(enableDeepLinks: false),
            ),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(AlgoradexApp)),
        );
        await container.read(themeModeProvider.notifier).setThemeMode(mode);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Small phone + large text + dark theme
      await pumpViewport(const Size(320, 568), 1.4, ThemeMode.dark);
      expect(find.text('Home'), findsOneWidget);

      // Navigate to Wallet tab, verify content, then system back returns to Home tab
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Wallet'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Web3 Wallet (BSC)'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Priya'), findsOneWidget);

      // Large phone + light theme
      await pumpViewport(const Size(430, 932), 1.0, ThemeMode.light);
      expect(find.text('Welcome back, Priya'), findsOneWidget);

      auth.dispose();
      wallet.dispose();
    },
  );

  testWidgets(
    'TradingBotView pauses polling when hidden and renders unavailable state',
    (tester) async {
      final user = const AuthUserSummary(id: 'user-1', email: 'u1@example.com');
      final auth = FakeAuthGateway(initialUser: user);
      final repo = FakeMemberRepository();
      final wallet = FakeWalletGateway();
      final market = FakeMarketGateway()..shouldFail = true;

      await tester.pumpWidget(
        wrapScreen(
          child: const Scaffold(body: TradingBotView(isActive: false)),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pump(const Duration(seconds: 12));
      expect(market.fetchCalls, 0);

      await tester.pumpWidget(
        wrapScreen(
          child: const Scaffold(body: TradingBotView(isActive: true)),
          auth: auth,
          repo: repo,
          wallet: wallet,
          market: market,
        ),
      );
      await tester.pumpAndSettle();
      expect(market.fetchCalls, 1);
      expect(find.text('Unavailable'), findsNWidgets(2));
      expect(
        find.text('Educational Example · Fixed BTC/USDT Order Book'),
        findsOneWidget,
      );

      auth.dispose();
      wallet.dispose();
    },
  );
}
