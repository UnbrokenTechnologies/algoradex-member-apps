import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class TeamsScreen extends ConsumerStatefulWidget {
  const TeamsScreen({super.key});

  @override
  ConsumerState<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends ConsumerState<TeamsScreen> {
  int _selectedLevel = 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downlineAsync = ref.watch(downlineProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Team')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(downlineProvider),
          child: downlineAsync.when(
            loading: () => const AsyncStateView(
              kind: ViewStateKind.loading,
              title: 'Loading team downline…',
            ),
            error: (_, _) => AsyncStateView(
              kind: ViewStateKind.error,
              title: 'Team unavailable',
              onRetry: () => ref.invalidate(downlineProvider),
            ),
            data: (members) {
              List<DownlineMember> byLevel(int lvl) =>
                  members.where((m) => m.level == lvl).toList();
              final activeList = byLevel(_selectedLevel);

              return ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(
                        value: 1,
                        label: Text('Level 1 (${byLevel(1).length})'),
                      ),
                      ButtonSegment(
                        value: 2,
                        label: Text('Level 2 (${byLevel(2).length})'),
                      ),
                      ButtonSegment(
                        value: 3,
                        label: Text('Level 3 (${byLevel(3).length})'),
                      ),
                    ],
                    selected: {_selectedLevel},
                    onSelectionChanged: (s) =>
                        setState(() => _selectedLevel = s.first),
                  ),
                  const SizedBox(height: 16),
                  if (activeList.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No Level $_selectedLevel members yet',
                          message:
                              'Members referred at level $_selectedLevel appear here.',
                        ),
                      ),
                    )
                  else
                    Card(
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: activeList.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final m = activeList[i];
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
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
