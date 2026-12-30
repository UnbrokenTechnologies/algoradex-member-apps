import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final themeMode = ref.watch(themeModeProvider);

    Future<void> confirmSignOut() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sign Out'),
          content: const Text(
            'Sign out of your Algoradex account on this device?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Sign Out'),
            ),
          ],
        ),
      );
      if (ok == true) {
        await ref.read(authControllerProvider.notifier).signOut();
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            if (profile != null) ...[
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.deepNavy,
                    foregroundColor: AppColors.mintOnDark,
                    child: Text(
                      profile.displayName.substring(0, 1).toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  title: Text(
                    profile.displayName,
                    style: theme.textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    '${profile.memberCode ?? 'Member'} · ${profile.email ?? ''}',
                  ),
                  trailing: StatusBadge.fromStatus(profile.kycStatus),
                  onTap: () => context.push('/profile'),
                ),
              ),
              const SizedBox(height: 16),
            ],

            Text('Account & Verification', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _MoreTile(
                    icon: Icons.person_outline,
                    title: 'Profile',
                    subtitle: 'Member code, username & linked wallet',
                    onTap: () => context.push('/profile'),
                  ),
                  const Divider(height: 1),
                  _MoreTile(
                    icon: Icons.verified_user_outlined,
                    title: 'KYC Verification',
                    subtitle: 'Identity documents & status',
                    onTap: () => context.push('/kyc'),
                  ),
                  const Divider(height: 1),
                  _MoreTile(
                    icon: Icons.key_outlined,
                    title: 'Change Password',
                    onTap: () => context.push('/change-password'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Text('Network & Rewards', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _MoreTile(
                    icon: Icons.share_outlined,
                    title: 'Refer & Earn',
                    subtitle: 'Referral link, direct referrals & rewards',
                    onTap: () => context.push('/refer'),
                  ),
                  const Divider(height: 1),
                  _MoreTile(
                    icon: Icons.account_tree_outlined,
                    title: 'Teams',
                    subtitle: '3-level downline overview',
                    onTap: () => context.push('/teams'),
                  ),
                  const Divider(height: 1),
                  _MoreTile(
                    icon: Icons.card_giftcard_outlined,
                    title: 'Daily Check-In',
                    subtitle: '7-day UTC reward points cycle',
                    onTap: () => context.push('/check-in'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Text('Resources & Alerts', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _MoreTile(
                    icon: Icons.notifications_outlined,
                    title: 'Notifications',
                    trailing: unreadCount > 0
                        ? StatusBadge(
                            label: '$unreadCount unread',
                            tone: BadgeTone.info,
                          )
                        : null,
                    onTap: () => context.push('/notifications'),
                  ),
                  const Divider(height: 1),
                  _MoreTile(
                    icon: Icons.support_agent_outlined,
                    title: 'Support',
                    subtitle: 'Tickets & messages',
                    onTap: () => context.push('/support'),
                  ),
                  const Divider(height: 1),
                  _MoreTile(
                    icon: Icons.description_outlined,
                    title: 'White Paper',
                    subtitle: 'Member plan & reading guide (PDF)',
                    onTap: () => context.push('/white-paper'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Text('Appearance', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Theme', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (sel) => ref
                            .read(themeModeProvider.notifier)
                            .setThemeMode(sel.first),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                side: BorderSide(
                  color: theme.colorScheme.error.withValues(alpha: 0.4),
                ),
              ),
              onPressed: confirmSignOut,
              icon: const Icon(Icons.logout_outlined),
              label: const Text('Sign Out'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: trailing ?? const Icon(Icons.chevron_right_outlined),
      onTap: onTap,
    );
  }
}
