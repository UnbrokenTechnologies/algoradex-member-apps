import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/route_sanitizer.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const Map<String, List<String>> _groups = {
    'deposit': ['deposit', 'deposit_pending', 'deposit_rejected'],
    'investment': ['investment', 'daily_roi', 'principal_release'],
    'income': ['referral_income', 'level_income'],
    'withdrawal': ['withdraw_request', 'withdraw_approved', 'withdraw_refund'],
    'transfer': ['transfer_in', 'transfer_out'],
    'checkin': ['daily_checkin_points'],
  };

  bool _unreadOnly = false;
  String _categoryGroup = 'all';
  bool _busy = false;

  Future<void> _markRead(MemberNotification n) async {
    if (!n.isRead) {
      await ref.read(memberRepositoryProvider).markNotificationRead(n.id);
      ref.invalidate(notificationsProvider);
    }
    final safeRoute = RouteSanitizer.sanitizeMemberRoute(n.link);
    if (safeRoute != null && mounted) {
      context.push(safeRoute);
    }
  }

  Future<void> _markAllRead() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(memberRepositoryProvider).markAllNotificationsRead(uid);
      ref.invalidate(notificationsProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndClearAll() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Notifications?'),
        content: const Text(
          'This removes all notifications for your account. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(memberRepositoryProvider).clearNotifications(uid);
      ref.invalidate(notificationsProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifsAsync = ref.watch(notificationsProvider);
    final items = notifsAsync.valueOrNull ?? const <MemberNotification>[];
    final unreadCount = items.where((n) => !n.isRead).length;

    final filtered = items.where((n) {
      if (_unreadOnly && n.isRead) return false;
      if (_categoryGroup != 'all') {
        final cats = _groups[_categoryGroup];
        if (cats == null || !cats.contains(n.category)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unreadCount > 0)
            IconButton(
              tooltip: 'Mark all read',
              onPressed: _busy ? null : _markAllRead,
              icon: const Icon(Icons.done_all_outlined),
            ),
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Clear all',
              onPressed: _busy ? null : _confirmAndClearAll,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(notificationsProvider);
            await ref
                .read(notificationsProvider.future)
                .catchError((_) => <MemberNotification>[]);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('All')),
                        ButtonSegment(value: true, label: Text('Unread')),
                      ],
                      selected: {_unreadOnly},
                      onSelectionChanged: (s) =>
                          setState(() => _unreadOnly = s.first),
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: _categoryGroup,
                    onChanged: (v) {
                      if (v != null) setState(() => _categoryGroup = v);
                    },
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All types')),
                      DropdownMenuItem(
                        value: 'deposit',
                        child: Text('Deposit'),
                      ),
                      DropdownMenuItem(
                        value: 'investment',
                        child: Text('Investment'),
                      ),
                      DropdownMenuItem(
                        value: 'income',
                        child: Text('Referral / Affiliate'),
                      ),
                      DropdownMenuItem(
                        value: 'withdrawal',
                        child: Text('Withdrawal'),
                      ),
                      DropdownMenuItem(
                        value: 'transfer',
                        child: Text('Fund transfer'),
                      ),
                      DropdownMenuItem(
                        value: 'checkin',
                        child: Text('Check-in'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              notifsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: AsyncStateView(
                    kind: ViewStateKind.loading,
                    title: 'Loading notifications…',
                  ),
                ),
                error: (_, _) => AsyncStateView(
                  kind: ViewStateKind.error,
                  title: 'Notifications unavailable',
                  onRetry: () => ref.invalidate(notificationsProvider),
                ),
                data: (_) {
                  if (filtered.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No notifications',
                          message: 'New account alerts will appear here.',
                        ),
                      ),
                    );
                  }
                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final n = filtered[i];
                        final amt = n.formattedAmount;
                        return ListTile(
                          tileColor: n.isRead
                              ? null
                              : theme.colorScheme.primary.withValues(
                                  alpha: 0.05,
                                ),
                          onTap: () => _markRead(n),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  n.title,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: n.isRead
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (!n.isRead)
                                const StatusBadge(
                                  label: 'New',
                                  tone: BadgeTone.info,
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${n.message}\n${amt != null ? '$amt · ' : ''}${AppDateUtils.timeAgo(n.createdAt)}',
                          ),
                          isThreeLine: true,
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
