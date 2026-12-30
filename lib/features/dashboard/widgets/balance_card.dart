import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';

class NavyBalanceCard extends StatelessWidget {
  const NavyBalanceCard({
    super.key,
    required this.balance,
    required this.hidden,
    required this.onToggleHidden,
    required this.onDeposit,
    required this.onWithdraw,
    required this.onTransfer,
    this.memberCode,
    this.hasError = false,
    this.onRetry,
  });

  final Decimal? balance;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;
  final VoidCallback onTransfer;
  final String? memberCode;
  final bool hasError;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayBalance = hasError
        ? 'Unavailable'
        : balance == null
        ? '—'
        : hidden
        ? '••••••'
        : DecimalUtils.formatUsd(balance);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.deepNavy,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mintOnDark.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      memberCode?.isNotEmpty == true
                          ? memberCode!
                          : 'MEMBER WALLET',
                      style: const TextStyle(
                        color: AppColors.mintOnDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: hidden ? 'Show balance' : 'Hide balance',
                    onPressed: onToggleHidden,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: Colors.white70,
                    ),
                    icon: Icon(
                      hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Available Wallet Balance',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 6),
              AmountText(
                displayBalance,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: hasError ? AppColors.warningDark : Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (hasError && onRetry != null) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.mintOnDark,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.refresh_outlined, size: 18),
                  label: const Text('Failed to load balance · Tap to retry'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final compact = constraints.maxWidth < 340 || scale > 1.25;
            if (compact) {
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onDeposit,
                    icon: const Icon(Icons.arrow_downward_outlined, size: 18),
                    label: const Text('Deposit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onWithdraw,
                    icon: const Icon(Icons.arrow_upward_outlined, size: 18),
                    label: const Text('Withdraw'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onTransfer,
                    icon: const Icon(Icons.swap_horiz_outlined, size: 18),
                    label: const Text('Transfer'),
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onDeposit,
                    icon: const Icon(Icons.arrow_downward_outlined, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Deposit'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onWithdraw,
                    icon: const Icon(Icons.arrow_upward_outlined, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Withdraw'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onTransfer,
                    icon: const Icon(Icons.swap_horiz_outlined, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Transfer'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
