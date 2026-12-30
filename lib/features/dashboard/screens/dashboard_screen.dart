import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/algoradex_logo.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/features/dashboard/widgets/balance_card.dart';
import 'package:algoradex_member_mobile/features/dashboard/widgets/earnings_chart.dart';
import 'package:algoradex_member_mobile/features/dashboard/widgets/offer_dialog.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';
import 'package:algoradex_member_mobile/features/wallet/providers/wallet_connection_provider.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String? _shownOfferId;

  Future<void> _refresh() async {
    ref.invalidate(profileProvider);
    ref.invalidate(walletProvider);
    ref.invalidate(myInvestmentsProvider);
    ref.invalidate(recent14DayTransactionsProvider);
    ref.invalidate(recentWalletTransactionsProvider);
    ref.invalidate(settingsProvider);
    ref.invalidate(activeOfferProvider);
    ref.invalidate(notificationsProvider);
    await Future.wait([
      ref.read(profileProvider.future),
      ref.read(walletProvider.future),
    ]).catchError((_) => <dynamic>[]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profileAsync = ref.watch(profileProvider);
    final walletAsync = ref.watch(walletProvider);
    final invAsync = ref.watch(myInvestmentsProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final chartTxsAsync = ref.watch(recent14DayTransactionsProvider);
    final recentTxsAsync = ref.watch(recentWalletTransactionsProvider);
    final offerAsync = ref.watch(activeOfferProvider);
    final dismissedOffers = ref.watch(dismissedOfferIdsProvider);
    final balanceHidden = ref.watch(balanceHiddenProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final walletConn = ref.watch(walletBindingProvider);

    final offer = offerAsync.valueOrNull;
    if (offer != null &&
        !dismissedOffers.contains(offer.id) &&
        _shownOfferId != offer.id) {
      _shownOfferId = offer.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showOfferModalDialog(
          context: context,
          offer: offer,
          onDismiss: () {
            ref
                .read(dismissedOfferIdsProvider.notifier)
                .update((s) => {...s, offer.id});
          },
          onNavigate: (route) => context.push(route),
        );
      });
    }

    final profile = profileAsync.valueOrNull;
    final wallet = walletAsync.valueOrNull;
    final investments = invAsync.valueOrNull ?? const [];
    final settings = settingsAsync.valueOrNull ?? const {};

    final totalInvestSum = investments.fold<Decimal>(
      Decimal.zero,
      (sum, item) => sum + item.amount,
    );

    final tokenPrice = settings['token_price_usd'];
    final tokenBalance = wallet?.tokenBalance;
    final tokenValueUsd =
        (tokenPrice != null &&
            tokenPrice > Decimal.zero &&
            tokenBalance != null)
        ? tokenBalance * tokenPrice
        : null;

    final boundAddr = profile?.walletAddress;
    final isConnected = walletConn.connection.isConnected;
    final connAddr = walletConn.connection.address;

    return Scaffold(
      appBar: AppBar(
        title: const AlgoradexWordmark(),
        actions: [
          IconButton(
            tooltip: 'Daily Check-In',
            onPressed: () => context.push('/check-in'),
            icon: const Icon(Icons.card_giftcard_outlined),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => context.push('/notifications'),
                icon: const Icon(Icons.notifications_outlined),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 6,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      unreadCount > 9 ? '9+' : '$unreadCount',
                      style: TextStyle(
                        color: theme.colorScheme.onError,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              // Greeting + Wallet Status Chip
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile != null
                              ? 'Welcome back, ${profile.firstName}'
                              : 'Welcome back',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Portfolio, daily returns, and activity summary',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ActionChip(
                    avatar: Icon(
                      isConnected
                          ? Icons.account_balance_wallet
                          : Icons.account_balance_wallet_outlined,
                      size: 16,
                      color: isConnected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    label: Text(
                      isConnected && connAddr != null
                          ? Web3Constants.shortAddress(connAddr)
                          : (boundAddr != null && boundAddr.isNotEmpty)
                          ? '${Web3Constants.shortAddress(boundAddr)} · Linked'
                          : 'Connect Wallet',
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: walletConn.busy
                        ? null
                        : () => ref
                              .read(walletBindingProvider.notifier)
                              .connectAndMaybeBind(context),
                  ),
                ],
              ),
              if (walletConn.error != null) ...[
                const SizedBox(height: 10),
                _InlineAlert(message: walletConn.error!, isError: true),
              ] else if (walletConn.notice != null) ...[
                const SizedBox(height: 10),
                _InlineAlert(message: walletConn.notice!, isError: false),
              ],
              const SizedBox(height: 16),

              // Balance Card + Quick Actions directly beneath
              NavyBalanceCard(
                balance: wallet?.balance,
                hidden: balanceHidden,
                memberCode: profile?.memberCode,
                hasError: walletAsync.hasError,
                onRetry: () => ref.invalidate(walletProvider),
                onToggleHidden: () =>
                    ref.read(balanceHiddenProvider.notifier).state =
                        !balanceHidden,
                onDeposit: () => context.push('/deposit'),
                onWithdraw: () => context.push('/withdrawal'),
                onTransfer: () => context.push('/fund-transfer'),
              ),
              const SizedBox(height: 16),

              // Dismissible Offer Card (if not dismissed)
              if (offer != null && !dismissedOffers.contains(offer.id)) ...[
                OfferBannerCard(
                  offer: offer,
                  onDismiss: () {
                    ref
                        .read(dismissedOfferIdsProvider.notifier)
                        .update((s) => {...s, offer.id});
                  },
                  onNavigate: (route) => context.push(route),
                ),
                const SizedBox(height: 16),
              ],

              // 14-day UTC Earnings Overview Chart
              chartTxsAsync.when(
                data: (txs) =>
                    EarningsOverviewChart(points: build14DayUtcSeries(txs)),
                loading: () => const Card(
                  child: SizedBox(
                    height: 220,
                    child: AsyncStateView(
                      kind: ViewStateKind.loading,
                      title: 'Loading earnings chart…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Earnings chart unavailable',
                      message: 'Unable to load 14-day transaction series.',
                      onRetry: () =>
                          ref.invalidate(recent14DayTransactionsProvider),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Investment & Income Summary
              Text(
                'Investment & Income Summary',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (walletAsync.isLoading)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: AsyncStateView(
                      kind: ViewStateKind.loading,
                      title: 'Loading summary…',
                    ),
                  ),
                )
              else if (walletAsync.hasError)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Summary unavailable',
                      message: 'Could not load wallet totals.',
                      onRetry: () => ref.invalidate(walletProvider),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = MediaQuery.textScalerOf(context).scale(1);
                    final cols =
                        constraints.maxWidth < 300 ||
                            (constraints.maxWidth < 340 && scale > 1.3)
                        ? 1
                        : 2;
                    final aspect = cols == 1
                        ? 2.6
                        : (scale > 1.2 ? 1.25 : 1.55);
                    return GridView.count(
                      crossAxisCount: cols,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: aspect,
                      children: [
                        _SummaryMetricTile(
                          label: 'Investment Income',
                          value: DecimalUtils.formatUsd(wallet?.totalProfit),
                          icon: Icons.trending_up_outlined,
                        ),
                        _SummaryMetricTile(
                          label: 'Referral Income',
                          value: DecimalUtils.formatUsd(wallet?.totalReferral),
                          icon: Icons.people_outline,
                        ),
                        _SummaryMetricTile(
                          label: 'Level Income',
                          value: DecimalUtils.formatUsd(
                            wallet?.totalLevel,
                            decimals: 5,
                          ),
                          icon: Icons.account_tree_outlined,
                        ),
                        _SummaryMetricTile(
                          label: 'Total Invested',
                          value: invAsync.hasError
                              ? 'Unavailable'
                              : DecimalUtils.formatUsd(totalInvestSum),
                          icon: Icons.pie_chart_outline,
                        ),
                        _SummaryMetricTile(
                          label: 'Total Deposits',
                          value: DecimalUtils.formatUsd(wallet?.totalDeposit),
                          icon: Icons.arrow_downward_outlined,
                        ),
                        _SummaryMetricTile(
                          label: 'Total Withdrawals',
                          value: DecimalUtils.formatUsd(wallet?.totalWithdraw),
                          icon: Icons.arrow_upward_outlined,
                        ),
                      ],
                    );
                  },
                ),
              const SizedBox(height: 16),

              // ADEX Holdings & Reward Points (strictly separated from money)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.token_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'ADEX Holdings',
                            style: theme.textTheme.titleMedium,
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => context.push('/buy-token'),
                            child: const Text('Buy Token'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AmountText(
                        wallet == null
                            ? '—'
                            : DecimalUtils.formatAdex(wallet.tokenBalance),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tokenPrice == null || tokenPrice <= Decimal.zero
                            ? 'Configured ADEX valuation unavailable'
                            : tokenValueUsd != null
                            ? '≈ ${DecimalUtils.formatUsd(tokenValueUsd)} at ${DecimalUtils.formatUsd(tokenPrice)} / ADEX'
                            : 'Rate: ${DecimalUtils.formatUsd(tokenPrice)} / ADEX',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.stars_outlined,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  title: const Text('Reward Points (Non-Cash)'),
                  subtitle: const Text(
                    'Earned from daily check-in streaks · separate from wallet USDT',
                  ),
                  trailing: AmountText(
                    wallet == null
                        ? '—'
                        : DecimalUtils.formatPoints(wallet.checkinPoints),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => context.push('/check-in'),
                ),
              ),
              const SizedBox(height: 16),

              // Recent Activity
              Row(
                children: [
                  Text('Recent Activity', style: theme.textTheme.titleLarge),
                  const Spacer(),
                  TextButton(
                    onPressed: () => context.go('/transactions'),
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              recentTxsAsync.when(
                data: (txs) {
                  if (txs.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No activity yet',
                          message: 'Deposits, investments, and payouts will appear here.',
                        ),
                      ),
                    );
                  }
                  final preview = txs.take(5).toList();
                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: preview.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final tx = preview[i];
                        final pos = tx.amount >= Decimal.zero;
                        return ListTile(
                          title: Text(tx.displayLabel),
                          subtitle: Text(
                            AppDateUtils.formatLocalDateTime(tx.createdAt),
                          ),
                          trailing: AmountText(
                            tx.formatSignedAmount(),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: tx.isPoints
                                  ? theme.colorScheme.primary
                                  : pos
                                  ? AppColors.successLight
                                  : theme.colorScheme.error,
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
                loading: () => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: AsyncStateView(
                      kind: ViewStateKind.loading,
                      title: 'Loading activity…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Activity unavailable',
                      onRetry: () =>
                          ref.invalidate(recentWalletTransactionsProvider),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            AmountText(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineAlert extends StatelessWidget {
  const _InlineAlert({required this.message, required this.isError});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isError ? theme.colorScheme.error : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(color: color),
      ),
    );
  }
}
