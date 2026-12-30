import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/data/models/investment.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/data/models/profile.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/data/models/wallet.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';

final currentUserIdProvider = Provider<String?>((ref) {
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthAccessStatus.authenticated) return null;
  return auth.user?.id;
});

final profileProvider = FutureProvider.autoDispose<MemberProfile?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  return ref.read(memberRepositoryProvider).fetchProfile(uid);
});

final walletProvider = FutureProvider.autoDispose<MemberWallet?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  return ref.read(memberRepositoryProvider).fetchWallet(uid);
});

final settingsProvider = FutureProvider.autoDispose<Map<String, Decimal>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const {};
  return ref.read(memberRepositoryProvider).fetchSettings();
});

final activeOfferProvider = FutureProvider.autoDispose<OfferItem?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  return ref.read(memberRepositoryProvider).fetchActiveDashboardOffer();
});

final dismissedOfferIdsProvider = StateProvider<Set<String>>(
  (ref) => <String>{},
);

final balanceHiddenProvider = StateProvider<bool>((ref) => false);

final investmentTypesProvider =
    FutureProvider.autoDispose<List<InvestmentType>>((ref) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      return ref.read(memberRepositoryProvider).fetchInvestmentTypes();
    });

final myInvestmentsProvider =
    FutureProvider.autoDispose<List<MemberInvestment>>((ref) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      return ref.read(memberRepositoryProvider).fetchInvestments(uid);
    });

final recent14DayTransactionsProvider =
    FutureProvider.autoDispose<List<MemberTransaction>>((ref) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      return ref
          .read(memberRepositoryProvider)
          .fetchRecent14DayTransactions(uid);
    });

final recentWalletTransactionsProvider =
    FutureProvider.autoDispose<List<MemberTransaction>>((ref) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      return ref
          .read(memberRepositoryProvider)
          .fetchTransactions(uid, offset: 0, limit: 20);
    });

final depositsProvider = FutureProvider.autoDispose<List<MemberDeposit>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).fetchDeposits(uid);
});

final withdrawalsProvider = FutureProvider.autoDispose<List<MemberWithdrawal>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).fetchWithdrawals(uid);
});

final hasPositiveDepositProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return false;
  return ref.read(memberRepositoryProvider).hasPositiveDeposit(uid);
});

final myTransfersProvider = FutureProvider.autoDispose<List<TransferRow>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).listMyTransfers();
});

final tokenPurchasesProvider = FutureProvider.autoDispose<List<TokenPurchase>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).fetchTokenPurchases(uid);
});

final dailyCheckinsProvider = FutureProvider.autoDispose<List<DailyCheckin>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).fetchDailyCheckins(uid);
});

final downlineProvider = FutureProvider.autoDispose<List<DownlineMember>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).fetchDownline(uid);
});

final referralIncomeHistoryProvider =
    FutureProvider.autoDispose<List<MemberTransaction>>((ref) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      return ref.read(memberRepositoryProvider).fetchReferralIncomeHistory(uid);
    });

final kycProvider = FutureProvider.autoDispose<KycRecord?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  return ref.read(memberRepositoryProvider).fetchKyc(uid);
});

final supportTicketsProvider = FutureProvider.autoDispose<List<SupportTicket>>((
  ref,
) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.read(memberRepositoryProvider).fetchSupportTickets(uid);
});

final ticketMessagesProvider = FutureProvider.autoDispose
    .family<List<SupportMessage>, String>((ref, ticketId) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      return ref.read(memberRepositoryProvider).fetchTicketMessages(ticketId);
    });

/// Member-scoped notifications with Realtime invalidation subscription.
final notificationsProvider =
    FutureProvider.autoDispose<List<MemberNotification>>((ref) async {
      final uid = ref.watch(currentUserIdProvider);
      if (uid == null) return const [];
      final repo = ref.read(memberRepositoryProvider);
      VoidCallback? unsubscribe;
      try {
        unsubscribe = repo.subscribeNotifications(uid, () {
          ref.invalidateSelf();
        });
      } catch (_) {
        // Realtime unavailable: manual refresh & resume refresh remain functional.
      }
      ref.onDispose(() {
        unsubscribe?.call();
      });
      return repo.fetchNotifications(uid, limit: 200);
    });

final unreadNotificationsCountProvider = Provider.autoDispose<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull;
  if (list == null) return 0;
  return list.where((n) => !n.isRead).length;
});

void invalidateFinancialProviders(WidgetRef ref) {
  ref.invalidate(walletProvider);
  ref.invalidate(myInvestmentsProvider);
  ref.invalidate(recent14DayTransactionsProvider);
  ref.invalidate(recentWalletTransactionsProvider);
  ref.invalidate(depositsProvider);
  ref.invalidate(withdrawalsProvider);
  ref.invalidate(hasPositiveDepositProvider);
  ref.invalidate(myTransfersProvider);
  ref.invalidate(tokenPurchasesProvider);
  ref.invalidate(dailyCheckinsProvider);
  ref.invalidate(notificationsProvider);
}
