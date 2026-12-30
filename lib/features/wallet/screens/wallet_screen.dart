import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/features/dashboard/widgets/balance_card.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';
import 'package:algoradex_member_mobile/features/wallet/providers/wallet_connection_provider.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(profileProvider);
    ref.invalidate(walletProvider);
    ref.invalidate(recentWalletTransactionsProvider);
    await ref.read(walletProvider.future).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final walletAsync = ref.watch(walletProvider);
    final txsAsync = ref.watch(recentWalletTransactionsProvider);
    final hidden = ref.watch(balanceHiddenProvider);
    final walletConn = ref.watch(walletBindingProvider);

    final wallet = walletAsync.valueOrNull;
    final boundAddr = profile?.walletAddress;
    final isConnected = walletConn.connection.isConnected;
    final connAddr = walletConn.connection.address;

    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              NavyBalanceCard(
                balance: wallet?.balance,
                hidden: hidden,
                memberCode: profile?.memberCode,
                hasError: walletAsync.hasError,
                onRetry: () => ref.invalidate(walletProvider),
                onToggleHidden: () =>
                    ref.read(balanceHiddenProvider.notifier).state = !hidden,
                onDeposit: () => context.push('/deposit'),
                onWithdraw: () => context.push('/withdrawal'),
                onTransfer: () => context.push('/fund-transfer'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.push('/buy-token'),
                icon: const Icon(Icons.token_outlined),
                label: const Text('Buy ADEX Token'),
              ),
              const SizedBox(height: 16),

              // Linked / Connected EVM Wallet Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.account_balance_wallet_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Web3 Wallet (BSC)',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _WalletStatusRow(
                        label: 'Account Binding',
                        value: (boundAddr != null && boundAddr.isNotEmpty)
                            ? Web3Constants.shortAddress(boundAddr)
                            : 'Not bound yet',
                      ),
                      const SizedBox(height: 6),
                      _WalletStatusRow(
                        label: 'Live Session',
                        value: isConnected && connAddr != null
                            ? '${Web3Constants.shortAddress(connAddr)} · Connected'
                            : 'Disconnected',
                      ),
                      if (walletConn.error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          walletConn.error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ] else if (walletConn.notice != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          walletConn.notice!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            onPressed: walletConn.busy
                                ? null
                                : () => ref
                                      .read(walletBindingProvider.notifier)
                                      .connectAndMaybeBind(context),
                            child: Text(
                              isConnected
                                  ? 'Switch / Reconnect'
                                  : (boundAddr != null && boundAddr.isNotEmpty)
                                  ? 'Reconnect Bound Wallet'
                                  : 'Connect & Bind Wallet',
                            ),
                          ),
                          if (isConnected)
                            OutlinedButton(
                              onPressed: walletConn.busy
                                  ? null
                                  : () => ref
                                        .read(walletBindingProvider.notifier)
                                        .disconnectSessionOnly(),
                              child: const Text('Disconnect'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Text(
                    'Recent Transactions',
                    style: theme.textTheme.titleLarge,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => context.go('/transactions'),
                    child: const Text('See Activity'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              txsAsync.when(
                data: (txs) {
                  if (txs.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No transactions yet',
                          message: 'Your wallet transactions will appear here.',
                        ),
                      ),
                    );
                  }
                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: txs.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final tx = txs[i];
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
                      title: 'Loading recent transactions…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Transactions unavailable',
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

class _WalletStatusRow extends StatelessWidget {
  const _WalletStatusRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: Text(label, style: theme.textTheme.bodySmall)),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
