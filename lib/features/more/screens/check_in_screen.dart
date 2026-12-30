import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key});

  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  bool _claiming = false;
  String? _error;

  Future<void> _claim() async {
    if (_claiming) return;
    setState(() {
      _claiming = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();
      final res = await ref.read(memberRepositoryProvider).claimDailyCheckin();
      invalidateFinancialProviders(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Day ${res.day} claimed! +${DecimalUtils.formatPlain(res.reward, decimals: 0)} points',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final walletAsync = ref.watch(walletProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final historyAsync = ref.watch(dailyCheckinsProvider);

    final wallet = walletAsync.valueOrNull;
    final settings = settingsAsync.valueOrNull ?? const {};
    final rewards = List<Decimal>.generate(
      7,
      (i) => settings['checkin_day${i + 1}'] ?? Decimal.zero,
    );

    final streak = wallet?.checkinStreak ?? 0;
    final cycle = AppDateUtils.checkinCycleState(
      streak: streak,
      lastCheckinDate: wallet?.lastCheckinDate,
    );
    final todayReward = rewards[(cycle.nextDay - 1).clamp(0, 6)];

    return Scaffold(
      appBar: AppBar(title: const Text('Daily Check-In')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(walletProvider);
            ref.invalidate(settingsProvider);
            ref.invalidate(dailyCheckinsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _CheckinStat(label: 'Streak', value: '$streak days'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CheckinStat(
                      label: 'Total Points',
                      value: wallet == null
                          ? '—'
                          : DecimalUtils.formatPoints(wallet.totalCheckin),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CheckinStat(
                      label: "Today's Reward",
                      value: DecimalUtils.formatPoints(todayReward),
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
                      Text(
                        '7-Day UTC Reward Cycle',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Points are tracked separately from wallet USDT. Missing a UTC day resets the streak to Day 1.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.92,
                            ),
                        itemCount: 7,
                        itemBuilder: (ctx, i) {
                          final day = i + 1;
                          final claimedInCycle = day <= cycle.completedInCycle;
                          final isTodayTarget =
                              !cycle.claimedToday && day == cycle.nextDay;
                          return Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isTodayTarget
                                  ? AppColors.deepNavy
                                  : claimedInCycle
                                  ? theme.colorScheme.primary.withValues(
                                      alpha: 0.12,
                                    )
                                  : theme.colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isTodayTarget
                                    ? AppColors.mintOnDark
                                    : claimedInCycle
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outline,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Day $day',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: isTodayTarget
                                        ? Colors.white70
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                AmountText(
                                  '+${DecimalUtils.formatPlain(rewards[i], decimals: 0)}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: isTodayTarget
                                        ? AppColors.mintOnDark
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                                Text(
                                  claimedInCycle ? 'Claimed' : 'PTS',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isTodayTarget
                                        ? Colors.white70
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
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
                      FilledButton.icon(
                        onPressed:
                            (cycle.claimedToday ||
                                _claiming ||
                                walletAsync.hasError)
                            ? null
                            : _claim,
                        icon: Icon(
                          cycle.claimedToday
                              ? Icons.check_circle_outline
                              : Icons.card_giftcard_outlined,
                        ),
                        label: Text(
                          cycle.claimedToday
                              ? 'Already Claimed Today (UTC)'
                              : _claiming
                              ? 'Claiming…'
                              : 'Claim Day ${cycle.nextDay} Reward',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text('Recent Check-Ins', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              historyAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No check-ins yet',
                          message:
                              'Claim your first daily check-in reward above.',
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
                        final c = items[i];
                        return ListTile(
                          title: Text(AppDateUtils.formatDmy(c.checkinDate)),
                          subtitle: Text('Day ${c.dayIndex}'),
                          trailing: AmountText(
                            '+${DecimalUtils.formatPoints(c.reward)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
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
                      title: 'Loading check-in history…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Check-in history unavailable',
                      onRetry: () => ref.invalidate(dailyCheckinsProvider),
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

class _CheckinStat extends StatelessWidget {
  const _CheckinStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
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
