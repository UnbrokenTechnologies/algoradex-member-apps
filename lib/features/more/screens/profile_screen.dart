import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _usernameCtrl = TextEditingController();
  bool _initialized = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    final nextUsername = _usernameCtrl.text.trim();
    if (nextUsername.isEmpty) {
      setState(() => _error = 'Enter a username.');
      return;
    }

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
          .updateUsername(userId: uid, username: nextUsername);
      ref.invalidate(profileProvider);
      await ref.read(authControllerProvider.notifier).refreshAccessCheck();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final authUser = ref.watch(authControllerProvider).user;

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const AsyncStateView(
            kind: ViewStateKind.loading,
            title: 'Loading profile…',
          ),
          error: (_, _) => AsyncStateView(
            kind: ViewStateKind.error,
            title: 'Profile unavailable',
            onRetry: () => ref.invalidate(profileProvider),
          ),
          data: (profile) {
            if (profile == null) {
              return AsyncStateView(
                kind: ViewStateKind.error,
                title: 'Profile not found',
                onRetry: () => ref.invalidate(profileProvider),
              );
            }
            if (!_initialized) {
              _usernameCtrl.text = profile.username ?? '';
              _initialized = true;
            }
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ReadOnlyField(
                          label: 'Member Code',
                          value: profile.memberCode ?? '—',
                        ),
                        const SizedBox(height: 12),
                        _ReadOnlyField(
                          label: 'Email',
                          value: profile.email ?? authUser?.email ?? '—',
                        ),
                        const SizedBox(height: 12),
                        _ReadOnlyField(
                          label: 'Referral Code',
                          value: profile.referralCode,
                        ),
                        const SizedBox(height: 12),
                        _ReadOnlyField(
                          label: 'Full Name',
                          value: profile.fullName ?? '—',
                        ),
                        const SizedBox(height: 12),
                        _ReadOnlyField(
                          label: 'Phone',
                          value: profile.phone ?? '—',
                        ),
                        const SizedBox(height: 12),
                        _ReadOnlyField(
                          label: 'Linked Wallet',
                          value: profile.walletAddress ?? 'Not bound',
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _usernameCtrl,
                          enabled: !_busy,
                          decoration: const InputDecoration(
                            labelText: 'Username (Editable)',
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Save Changes'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: ValueKey('$label:$value'),
      initialValue: value,
      readOnly: true,
      enabled: false,
      decoration: InputDecoration(labelText: label),
    );
  }
}
