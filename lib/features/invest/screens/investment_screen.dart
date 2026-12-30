import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/confirm_sheet.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/data/models/investment.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class InvestmentPlansView extends ConsumerStatefulWidget {
  const InvestmentPlansView({super.key});

  @override
  ConsumerState<InvestmentPlansView> createState() =>
      _InvestmentPlansViewState();
}

class _InvestmentPlansViewState extends ConsumerState<InvestmentPlansView> {
  final _amountCtrl = TextEditingController();
  InvestmentType? _selectedPlan;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(InvestmentType plan, Decimal balance) async {
    if (_busy) return;
    final amt = DecimalUtils.tryParsePositive(_amountCtrl.text);
    if (amt == null) {
      setState(() => _error = 'Enter a valid investment amount.');
      return;
    }
    if (amt < plan.minAmount || amt > plan.maxAmount) {
      setState(
        () => _error =
            'Amount must be between ${DecimalUtils.formatUsd(plan.minAmount)} and ${DecimalUtils.formatUsd(plan.maxAmount)}.',
      );
      return;
    }
    if (amt > balance) {
      setState(() => _error = 'Insufficient wallet balance.');
      return;
    }

    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    final confirmed = await showActionReviewSheet(
      context: context,
      title: 'Confirm Investment Plan',
      subtitle: 'Funds are debited from your wallet immediately.',
      confirmLabel: 'Activate Plan',
      rows: [
        ReviewRow(label: 'Plan', value: plan.name),
        ReviewRow(
          label: 'Amount',
          value: DecimalUtils.formatUsd(amt),
          highlight: true,
        ),
        ReviewRow(label: 'Schedule', value: plan.termsLabel),
        ReviewRow(
          label: 'Principal',
          value: plan.principalLocked
              ? 'Locked until maturity'
              : 'No lock flag shown (see policy)',
        ),
        ReviewRow(
          label: 'Balance After',
          value: DecimalUtils.formatUsd(balance - amt),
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
      await ref
          .read(memberRepositoryProvider)
          .createInvestment(userId: uid, typeId: plan.id, amount: amt);
      invalidateFinancialProviders(ref);
      if (!mounted) return;
      _amountCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${plan.name} investment activated')),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showInvestmentDetail(MemberInvestment inv) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    inv.planName,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                StatusBadge.fromStatus(inv.status),
              ],
            ),
            const SizedBox(height: 12),
            _InvDetailRow(label: 'Investment ID', value: inv.displayId ?? '—'),
            _InvDetailRow(
              label: 'Started',
              value: AppDateUtils.formatLocalDateTime(inv.startedAt),
            ),
            _InvDetailRow(
              label: 'Principal Amount',
              value: DecimalUtils.formatUsd(inv.amount),
            ),
            _InvDetailRow(
              label: 'Rate',
              value:
                  '${DecimalUtils.formatPlain(inv.dailyRoiPct)}% (${inv.intervalLabel})',
            ),
            _InvDetailRow(
              label: 'Payout Progress',
              value: '${inv.daysCredited} / ${inv.totalPeriods} periods',
            ),
            _InvDetailRow(
              label: 'Total Profit Earned',
              value: DecimalUtils.formatUsd(inv.totalProfit),
            ),
            _InvDetailRow(
              label: 'Principal Lock',
              value: inv.principalLocked ? 'Locked until maturity' : 'Unlocked',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final walletAsync = ref.watch(walletProvider);
    final typesAsync = ref.watch(investmentTypesProvider);
    final listAsync = ref.watch(myInvestmentsProvider);

    final balance = walletAsync.valueOrNull?.balance ?? Decimal.zero;
    final plans = typesAsync.valueOrNull ?? const <InvestmentType>[];
    if (_selectedPlan == null && plans.isNotEmpty) {
      _selectedPlan = plans.first;
    } else if (_selectedPlan != null &&
        plans.isNotEmpty &&
        !plans.any((p) => p.id == _selectedPlan!.id)) {
      _selectedPlan = plans.first;
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(walletProvider);
        ref.invalidate(investmentTypesProvider);
        ref.invalidate(myInvestmentsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Text('Active Investment Plans', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          typesAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: AsyncStateView(
                      kind: ViewStateKind.empty,
                      title: 'No active plans available',
                    ),
                  ),
                );
              }
              return Column(
                children: items.map((p) {
                  final selected = _selectedPlan?.id == p.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radius),
                        side: BorderSide(
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppSpacing.radius),
                        onTap: () => setState(() {
                          _selectedPlan = p;
                          _error = null;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  StatusBadge(
                                    label: p.shortRateLabel,
                                    tone: BadgeTone.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                p.termsLabel,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Range: ${DecimalUtils.formatUsd(p.minAmount)} – ${DecimalUtils.formatUsd(p.maxAmount)} · ${p.principalLocked ? 'Principal locked until maturity' : 'Standard schedule'}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
            loading: () => const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: AsyncStateView(
                  kind: ViewStateKind.loading,
                  title: 'Loading plans…',
                ),
              ),
            ),
            error: (_, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AsyncStateView(
                  kind: ViewStateKind.error,
                  title: 'Plans unavailable',
                  onRetry: () => ref.invalidate(investmentTypesProvider),
                ),
              ),
            ),
          ),

          if (_selectedPlan != null) ...[
            const SizedBox(height: 6),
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
                          'Start ${_selectedPlan!.name}',
                          style: theme.textTheme.titleMedium,
                        ),
                        AmountText(
                          walletAsync.hasError
                              ? 'Balance unavailable'
                              : 'Available: ${DecimalUtils.formatUsd(balance)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountCtrl,
                      enabled: !_busy && !walletAsync.hasError,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Investment Amount (USDT)',
                        hintText:
                            '${DecimalUtils.formatPlain(_selectedPlan!.minAmount)} – ${DecimalUtils.formatPlain(_selectedPlan!.maxAmount)}',
                        suffixText: 'USDT',
                      ),
                    ),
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
                      onPressed: (_busy || walletAsync.hasError)
                          ? null
                          : () => _submit(_selectedPlan!, balance),
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Review & Start Investment'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),

          Text('My Investments', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          listAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: AsyncStateView(
                      kind: ViewStateKind.empty,
                      title: 'No investments yet',
                      message: 'Select a plan above to start an investment.',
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
                    final inv = items[i];
                    return ListTile(
                      onTap: () => _showInvestmentDetail(inv),
                      title: Row(
                        children: [
                          Expanded(child: Text(inv.planName)),
                          StatusBadge.fromStatus(inv.status),
                        ],
                      ),
                      subtitle: Text(
                        '${inv.displayId ?? '—'} · ${AppDateUtils.formatLocalDate(inv.startedAt)} · ${DecimalUtils.formatPlain(inv.dailyRoiPct)}% (${inv.intervalLabel})',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          AmountText(
                            DecimalUtils.formatUsd(inv.amount),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          AmountText(
                            '+${DecimalUtils.formatUsd(inv.totalProfit)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.successLight,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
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
                  title: 'Loading investments…',
                ),
              ),
            ),
            error: (_, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AsyncStateView(
                  kind: ViewStateKind.error,
                  title: 'Investments unavailable',
                  onRetry: () => ref.invalidate(myInvestmentsProvider),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InvDetailRow extends StatelessWidget {
  const _InvDetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const Spacer(),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
