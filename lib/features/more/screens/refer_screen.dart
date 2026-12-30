import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/config/app_config.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class ReferScreen extends ConsumerWidget {
  const ReferScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profileAsync = ref.watch(profileProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final downlineAsync = ref.watch(downlineProvider);
    final historyAsync = ref.watch(referralIncomeHistoryProvider);

    final profile = profileAsync.valueOrNull;
    final refCode = profile?.referralCode ?? '';
    final link = refCode.isNotEmpty ? AppConfig.referralUrl(refCode) : '';
    final settings = settingsAsync.valueOrNull ?? const {};

    final affiliateLevels = [1, 2, 3]
        .map(
          (lvl) =>
              (level: lvl, pct: settings['level${lvl}_pct'] ?? Decimal.zero),
        )
        .where((e) => e.pct > Decimal.zero)
        .toList();

    final directs = (downlineAsync.valueOrNull ?? const [])
        .where((m) => m.level == 1)
        .toList();

    final refHistory = historyAsync.valueOrNull ?? const [];
    final totalRefIncome = refHistory.fold<Decimal>(
      Decimal.zero,
      (s, t) => s + t.amount,
    );

    void copyText(String text, String label) {
      if (text.isEmpty) return;
      Clipboard.setData(ClipboardData(text: text));
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$label copied')));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Refer & Earn')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(profileProvider);
            ref.invalidate(settingsProvider);
            ref.invalidate(downlineProvider);
            ref.invalidate(referralIncomeHistoryProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Your Referral Code',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                              child: SelectableText(
                                refCode.isNotEmpty ? refCode : '—',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontFamily: 'monospace',
                                  letterSpacing: 1.4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'Copy referral code',
                            onPressed: refCode.isEmpty
                                ? null
                                : () => copyText(refCode, 'Referral code'),
                            icon: const Icon(Icons.copy_outlined),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('Referral Link', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 6),
                      SelectableText(
                        link.isNotEmpty ? link : '—',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: link.isEmpty
                                  ? null
                                  : () => copyText(link, 'Referral link'),
                              icon: const Icon(Icons.copy_outlined, size: 18),
                              label: const Text('Copy Link'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: link.isEmpty
                                  ? null
                                  : () => Share.share(
                                      'Join Algoradex with my referral link: $link',
                                    ),
                              icon: const Icon(Icons.share_outlined, size: 18),
                              label: const Text('Share'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Affiliate Level Percentages
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Affiliate Income Levels',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '5% direct referral bonus + configured multi-level affiliate percentages.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      if (affiliateLevels.isEmpty)
                        Text(
                          'No affiliate level percentages configured.',
                          style: theme.textTheme.bodySmall,
                        )
                      else
                        for (final item in affiliateLevels) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Level ${item.level}',
                                style: theme.textTheme.bodyMedium,
                              ),
                              AmountText(
                                '${DecimalUtils.formatPlain(item.pct)}%',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          if (item != affiliateLevels.last)
                            const Divider(height: 16),
                        ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Direct Referrals
              Text(
                'Direct Referrals (${directs.length})',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              downlineAsync.when(
                data: (_) {
                  if (directs.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No direct referrals yet',
                          message:
                              'Share your referral link above to get started.',
                        ),
                      ),
                    );
                  }
                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: directs.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final m = directs[i];
                        return ListTile(
                          title: Text(m.displayName),
                          subtitle: Text(m.memberCode ?? '—'),
                          trailing: Text(
                            AppDateUtils.formatLocalDate(m.createdAt),
                            style: theme.textTheme.bodySmall,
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
                      title: 'Loading direct referrals…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Referrals unavailable',
                      onRetry: () => ref.invalidate(downlineProvider),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Referral Income History
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Referral Income History',
                    style: theme.textTheme.titleLarge,
                  ),
                  AmountText(
                    '+${DecimalUtils.formatUsd(totalRefIncome)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.successLight,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              historyAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No referral income yet',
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
                        final tx = items[i];
                        return ListTile(
                          title: Text(
                            AppDateUtils.formatLocalDateTime(tx.createdAt),
                          ),
                          subtitle: Text(tx.referenceBits.join(' · ')),
                          trailing: AmountText(
                            tx.formatSignedAmount(),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.successLight,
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
                      title: 'Loading referral payouts…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'History unavailable',
                      onRetry: () =>
                          ref.invalidate(referralIncomeHistoryProvider),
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
