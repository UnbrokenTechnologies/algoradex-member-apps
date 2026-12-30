import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/confirm_sheet.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class BuyTokenScreen extends ConsumerStatefulWidget {
  const BuyTokenScreen({super.key});

  @override
  ConsumerState<BuyTokenScreen> createState() => _BuyTokenScreenState();
}

class _BuyTokenScreenState extends ConsumerState<BuyTokenScreen> {
  final _qtyCtrl = TextEditingController(text: '1');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(Decimal reviewedPrice, Decimal balance) async {
    if (_busy) return;
    final qty = DecimalUtils.tryParsePositive(_qtyCtrl.text);
    if (qty == null || !DecimalUtils.isValidTokenIncrement(qty)) {
      setState(() {
        _error = 'Enter a positive ADEX quantity in 0.0001 increments.';
      });
      return;
    }

    final initialCost = (qty * reviewedPrice).round(scale: 2);
    if (initialCost > balance) {
      setState(() => _error = 'Insufficient wallet balance.');
      return;
    }

    var confirmed = await showActionReviewSheet(
      context: context,
      title: 'Confirm ADEX Purchase',
      confirmLabel: 'Buy ADEX',
      rows: [
        ReviewRow(label: 'Quantity', value: DecimalUtils.formatAdex(qty)),
        ReviewRow(
          label: 'Token Price',
          value: DecimalUtils.formatUsd(reviewedPrice),
        ),
        ReviewRow(
          label: 'Total Cost',
          value: DecimalUtils.formatUsd(initialCost),
          highlight: true,
        ),
      ],
    );
    if (!confirmed) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();

      // Re-fetch token_price_usd before executing purchase.
      final freshSettings = await ref
          .read(memberRepositoryProvider)
          .fetchSettings();
      final freshPrice = freshSettings['token_price_usd'];
      if (freshPrice == null || freshPrice <= Decimal.zero) {
        ref.invalidate(settingsProvider);
        setState(() {
          _busy = false;
          _error = 'Token price is currently unavailable.';
        });
        return;
      }

      if (freshPrice != reviewedPrice) {
        ref.invalidate(settingsProvider);
        if (!mounted) return;
        setState(() => _busy = false);
        final updatedCost = (qty * freshPrice).round(scale: 2);
        final renew = await showActionReviewSheet(
          context: context,
          title: 'Token Price Updated',
          subtitle: 'The configured token price changed before submission. Confirm with the updated price.',
          confirmLabel: 'Confirm Updated Purchase',
          rows: [
            ReviewRow(label: 'Quantity', value: DecimalUtils.formatAdex(qty)),
            ReviewRow(
              label: 'Previous Price',
              value: DecimalUtils.formatUsd(reviewedPrice),
            ),
            ReviewRow(
              label: 'Updated Price',
              value: DecimalUtils.formatUsd(freshPrice),
              highlight: true,
            ),
            ReviewRow(
              label: 'Updated Total',
              value: DecimalUtils.formatUsd(updatedCost),
              highlight: true,
            ),
          ],
        );
        if (!renew) return;
        if (updatedCost > balance) {
          setState(
            () => _error = 'Insufficient wallet balance at updated price.',
          );
          return;
        }
        setState(() => _busy = true);
      }

      final res = await ref.read(memberRepositoryProvider).buyTokens(qty);
      invalidateFinancialProviders(ref);
      if (!mounted) return;
      final displayId = res['display_id']?.toString() ?? '';
      _qtyCtrl.text = '1';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Purchased ${DecimalUtils.formatAdex(res['tokens'] ?? qty)}${displayId.isNotEmpty ? ' · $displayId' : ''}',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final walletAsync = ref.watch(walletProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final purchasesAsync = ref.watch(tokenPurchasesProvider);

    final wallet = walletAsync.valueOrNull;
    final price = settingsAsync.valueOrNull?['token_price_usd'];
    final priceAvailable =
        !settingsAsync.isLoading &&
        !settingsAsync.hasError &&
        price != null &&
        price > Decimal.zero;

    final balance = wallet?.balance ?? Decimal.zero;
    final qty = DecimalUtils.tryParsePositive(_qtyCtrl.text);
    final validIncrement =
        qty != null && DecimalUtils.isValidTokenIncrement(qty);
    final cost = (priceAvailable && qty != null)
        ? (qty * price).round(scale: 2)
        : Decimal.zero;
    final insufficient = priceAvailable && qty != null && cost > balance;

    return Scaffold(
      appBar: AppBar(title: const Text('Buy ADEX Token')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(walletProvider);
            ref.invalidate(settingsProvider);
            ref.invalidate(tokenPurchasesProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ADEX Holdings',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            AmountText(
                              wallet == null
                                  ? '—'
                                  : DecimalUtils.formatAdex(
                                      wallet.tokenBalance,
                                    ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Configured Price',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            AmountText(
                              priceAvailable
                                  ? '${DecimalUtils.formatUsd(price)} / ADEX'
                                  : settingsAsync.isLoading
                                  ? 'Loading…'
                                  : 'Unavailable',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Purchase ADEX',
                            style: theme.textTheme.titleMedium,
                          ),
                          AmountText(
                            walletAsync.hasError
                                ? 'Balance unavailable'
                                : 'Balance: ${DecimalUtils.formatUsd(balance)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _qtyCtrl,
                        enabled: !_busy && priceAvailable,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Token Quantity (0.0001 steps)',
                          suffixText: 'ADEX',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [1, 5, 10, 25]
                            .map(
                              (n) => ActionChip(
                                label: Text('$n ADEX'),
                                onPressed: (!_busy && priceAvailable)
                                    ? () => setState(() => _qtyCtrl.text = '$n')
                                    : null,
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.colorScheme.outline),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Payable',
                              style: theme.textTheme.titleMedium,
                            ),
                            AmountText(
                              priceAvailable
                                  ? DecimalUtils.formatUsd(cost)
                                  : 'Price unavailable',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!priceAvailable && !settingsAsync.isLoading) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Token purchases are disabled because the configured token price is unavailable.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ] else if (insufficient) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Insufficient wallet balance. Deposit funds first.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ] else if (_qtyCtrl.text.isNotEmpty &&
                          !validIncrement) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Enter a positive quantity up to 4 decimal places (0.0001).',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed:
                            (!_busy &&
                                priceAvailable &&
                                validIncrement &&
                                !insufficient &&
                                !walletAsync.hasError)
                            ? () => _submit(price, balance)
                            : null,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Review & Buy ADEX'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text('Purchase History', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              purchasesAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No token purchases yet',
                          message:
                              'Your ADEX token purchases will appear here.',
                        ),
                      ),
                    );
                  }
                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final p = items[i];
                        return ListTile(
                          title: AmountText(
                            DecimalUtils.formatAdex(p.tokens),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '${p.displayId ?? '—'} · Rate ${DecimalUtils.formatUsd(p.priceUsd)}\n${AppDateUtils.formatLocalDateTime(p.createdAt)}',
                          ),
                          isThreeLine: true,
                          trailing: AmountText(
                            DecimalUtils.formatUsd(p.totalUsd),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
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
                      title: 'Loading purchases…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Purchase history unavailable',
                      onRetry: () => ref.invalidate(tokenPurchasesProvider),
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
