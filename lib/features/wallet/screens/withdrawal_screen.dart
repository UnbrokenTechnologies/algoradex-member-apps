import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/confirm_sheet.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';
import 'package:algoradex_member_mobile/features/wallet/providers/wallet_connection_provider.dart';

class WithdrawalScreen extends ConsumerStatefulWidget {
  const WithdrawalScreen({super.key});

  @override
  ConsumerState<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends ConsumerState<WithdrawalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    final profile = ref.read(profileProvider).valueOrNull;
    final wallet = ref.read(walletProvider).valueOrNull;
    final kyc = ref.read(kycProvider).valueOrNull;
    final hasDeposit =
        ref.read(hasPositiveDepositProvider).valueOrNull ?? false;
    final withdrawals = ref.read(withdrawalsProvider).valueOrNull ?? const [];
    final walletConn = ref.read(walletBindingProvider).connection;

    if (kyc?.status != 'approved') {
      setState(
        () => _error = 'Complete and get your KYC approved before withdrawing.',
      );
      return;
    }
    if (!hasDeposit) {
      setState(
        () => _error =
            'Complete your first deposit before requesting a withdrawal.',
      );
      return;
    }
    if (withdrawals.any((w) => w.status.toLowerCase() == 'pending')) {
      setState(
        () => _error = 'Wait until your pending withdrawal is processed.',
      );
      return;
    }
    final bound = profile?.walletAddress ?? '';
    if (!walletConn.isConnected || walletConn.address == null) {
      await ref
          .read(walletBindingProvider.notifier)
          .connectAndMaybeBind(context);
      return;
    }
    final payoutAddress = walletConn.address!;
    if (bound.isEmpty || !Web3Constants.addressesEqual(bound, payoutAddress)) {
      setState(
        () => _error =
            'Connected wallet does not match your bound account wallet.',
      );
      return;
    }

    final amt = DecimalUtils.tryParsePositive(_amountCtrl.text);
    final balance = wallet?.balance ?? Decimal.zero;
    if (amt == null ||
        amt < Decimal.fromInt(DecimalUtils.minWithdrawal.toInt())) {
      setState(() => _error = 'Minimum withdrawal is \$10.00.');
      return;
    }
    if (amt > balance) {
      setState(() => _error = 'Insufficient wallet balance.');
      return;
    }

    final preview = DecimalUtils.withdrawalPreview(amt);
    final confirmed = await showActionReviewSheet(
      context: context,
      title: 'Review Withdrawal Request',
      subtitle:
          'Server settlement applies final verification and payout checks.',
      confirmLabel: 'Submit Withdrawal',
      rows: [
        ReviewRow(
          label: 'Requested Amount',
          value: DecimalUtils.formatUsd(amt),
        ),
        ReviewRow(
          label: 'Platform Charge (${DecimalUtils.withdrawalFeePct}%)',
          value: DecimalUtils.formatUsd(preview.fee),
        ),
        ReviewRow(
          label: 'Estimated Receipt',
          value: DecimalUtils.formatUsd(preview.receive),
          highlight: true,
        ),
        ReviewRow(label: 'Payout Address', value: payoutAddress),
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
          .submitWithdrawal(userId: uid, amount: amt, address: payoutAddress);
      invalidateFinancialProviders(ref);
      if (!mounted) return;
      _amountCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Withdrawal request submitted')),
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
    final profile = ref.watch(profileProvider).valueOrNull;
    final walletAsync = ref.watch(walletProvider);
    final kycAsync = ref.watch(kycProvider);
    final hasDepositAsync = ref.watch(hasPositiveDepositProvider);
    final listAsync = ref.watch(withdrawalsProvider);
    final walletConn = ref.watch(walletBindingProvider);

    final kycApproved = kycAsync.valueOrNull?.status == 'approved';
    final hasDeposit = hasDepositAsync.valueOrNull ?? false;
    final list = listAsync.valueOrNull ?? const [];
    final hasPending = list.any((w) => w.status.toLowerCase() == 'pending');
    final balance = walletAsync.valueOrNull?.balance ?? Decimal.zero;

    final boundAddr = profile?.walletAddress ?? '';
    final connectedAddr = walletConn.connection.address ?? '';
    final connected =
        walletConn.connection.isConnected && connectedAddr.isNotEmpty;
    final mismatch =
        connected &&
        boundAddr.isNotEmpty &&
        !Web3Constants.addressesEqual(boundAddr, connectedAddr);

    final parsedAmt =
        DecimalUtils.tryParsePositive(_amountCtrl.text) ?? Decimal.zero;
    final preview = DecimalUtils.withdrawalPreview(parsedAmt);

    final allPrerequisitesMet =
        kycApproved &&
        hasDeposit &&
        !hasPending &&
        connected &&
        boundAddr.isNotEmpty &&
        !mismatch &&
        !walletAsync.hasError;

    return Scaffold(
      appBar: AppBar(title: const Text('Withdraw')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(walletProvider);
            ref.invalidate(kycProvider);
            ref.invalidate(hasPositiveDepositProvider);
            ref.invalidate(withdrawalsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              // Eligibility Checklist Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Withdrawal Requirements',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      _CheckRow(
                        ok: kycApproved,
                        label: kycApproved
                            ? 'KYC approved'
                            : 'KYC approval required',
                        actionLabel: kycApproved ? null : 'Open KYC',
                        onAction: kycApproved
                            ? null
                            : () => context.push('/kyc'),
                      ),
                      const SizedBox(height: 8),
                      _CheckRow(
                        ok: hasDeposit,
                        label: hasDeposit
                            ? 'First positive deposit completed'
                            : 'At least one completed deposit required',
                        actionLabel: hasDeposit ? null : 'Deposit',
                        onAction: hasDeposit
                            ? null
                            : () => context.push('/deposit'),
                      ),
                      const SizedBox(height: 8),
                      _CheckRow(
                        ok: !hasPending,
                        label: hasPending
                            ? 'A pending withdrawal is already in review'
                            : 'No outstanding pending withdrawal',
                      ),
                      const SizedBox(height: 8),
                      _CheckRow(
                        ok: connected && !mismatch && boundAddr.isNotEmpty,
                        label: mismatch
                            ? 'Connected wallet does not match bound wallet'
                            : connected
                            ? 'Matching bound wallet connected'
                            : 'Connect your bound EVM wallet',
                        actionLabel: (connected && !mismatch)
                            ? null
                            : 'Connect',
                        onAction: (connected && !mismatch)
                            ? null
                            : () => ref
                                  .read(walletBindingProvider.notifier)
                                  .connectAndMaybeBind(context),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Withdrawal Form
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Request Withdrawal',
                              style: theme.textTheme.titleMedium,
                            ),
                            AmountText(
                              walletAsync.hasError
                                  ? 'Balance unavailable'
                                  : 'Available: ${DecimalUtils.formatUsd(balance)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          readOnly: true,
                          initialValue: connected
                              ? connectedAddr
                              : boundAddr.isNotEmpty
                              ? '${Web3Constants.shortAddress(boundAddr)} (Connect to use)'
                              : 'Not connected',
                          decoration: const InputDecoration(
                            labelText: 'Payout Address (Read-only)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _amountCtrl,
                          enabled: !_busy && allPrerequisitesMet,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Withdrawal Amount (USDT)',
                            hintText: 'Minimum 10.00',
                            suffixText: 'USDT',
                          ),
                          validator: (v) {
                            final d = DecimalUtils.tryParsePositive(v ?? '');
                            if (d == null) return 'Enter a valid amount';
                            if (d <
                                Decimal.fromInt(
                                  DecimalUtils.minWithdrawal.toInt(),
                                )) {
                              return 'Minimum withdrawal is \$10';
                            }
                            if (d > balance)
                              return 'Insufficient wallet balance';
                            return null;
                          },
                        ),
                        if (parsedAmt > Decimal.zero) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Platform Charge (${DecimalUtils.withdrawalFeePct}%)',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    AmountText(
                                      DecimalUtils.formatUsd(preview.fee),
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Estimated Receipt',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    AmountText(
                                      DecimalUtils.formatUsd(preview.receive),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: (!_busy && allPrerequisitesMet)
                              ? _submit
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
                              : const Text('Review & Submit Withdrawal'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text('Withdrawal History', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              listAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No withdrawals yet',
                          message: 'Submitted withdrawal requests appear here.',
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
                        final w = items[i];
                        final p = DecimalUtils.withdrawalPreview(w.amount);
                        final scanUri = Web3Constants.bscScanTxUri(w.txHash);
                        return ListTile(
                          title: Row(
                            children: [
                              AmountText(
                                DecimalUtils.formatUsd(w.amount),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge.fromStatus(w.status),
                            ],
                          ),
                          subtitle: Text(
                            'Est. net ${DecimalUtils.formatUsd(p.receive)} · ${Web3Constants.shortAddress(w.address)}\n${AppDateUtils.formatLocalDateTime(w.createdAt)}',
                          ),
                          isThreeLine: true,
                          trailing: scanUri != null
                              ? IconButton(
                                  tooltip: 'View payout tx on BscScan',
                                  onPressed: () => launchUrl(
                                    scanUri,
                                    mode: LaunchMode.externalApplication,
                                  ),
                                  icon: const Icon(
                                    Icons.open_in_new_outlined,
                                    size: 18,
                                  ),
                                )
                              : null,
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
                      title: 'Loading withdrawals…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Withdrawals unavailable',
                      onRetry: () => ref.invalidate(withdrawalsProvider),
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

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.ok,
    required this.label,
    this.actionLabel,
    this.onAction,
  });

  final bool ok;
  final String label;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle_outline : Icons.radio_button_unchecked,
          size: 18,
          color: ok
              ? AppColors.successLight
              : theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}
