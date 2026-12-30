import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  static const int _pageSize = 50;

  final List<MemberTransaction> _loaded = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  String _typeFilter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitial());
  }

  Future<void> _loadInitial() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref
          .read(memberRepositoryProvider)
          .fetchTransactions(uid, offset: 0, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _loaded
          ..clear()
          ..addAll(items);
        _hasMore = items.length == _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load transactions.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    setState(() => _loadingMore = true);
    try {
      final next = await ref
          .read(memberRepositoryProvider)
          .fetchTransactions(uid, offset: _loaded.length, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _loaded.addAll(next);
        _hasMore = next.length == _pageSize;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _showDetails(MemberTransaction tx) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tx.displayLabel, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 6),
              AmountText(
                tx.formatSignedAmount(),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: tx.isPoints
                      ? theme.colorScheme.primary
                      : tx.amount >= Decimal.zero
                      ? AppColors.successLight
                      : theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 16),
              _DetailItem(
                label: 'Date & Time',
                value: AppDateUtils.formatLocalDateTime(tx.createdAt),
              ),
              _DetailItem(label: 'Type Code', value: tx.type),
              if (tx.displayId != null)
                _DetailItem(label: 'Display ID', value: tx.displayId!),
              if (tx.meta.isNotEmpty) ...[
                const Divider(height: 20),
                Text('Metadata', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final entry in tx.meta.entries)
                  _DetailItem(
                    label: entry.key,
                    value: entry.value?.toString() ?? '—',
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final availableTypes = <String>{
      'all',
      ..._loaded.map((t) => t.type),
    }.toList();

    final filtered = _loaded.where((t) {
      if (_typeFilter != 'all' && t.type != _typeFilter) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final hay =
            '${t.type} ${t.displayLabel} ${t.amount} ${jsonEncode(t.meta)}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    final usdtNet = filtered
        .where((t) => !t.isPoints)
        .fold<Decimal>(Decimal.zero, (s, t) => s + t.amount);
    final ptsNet = filtered
        .where((t) => t.isPoints)
        .fold<Decimal>(Decimal.zero, (s, t) => s + t.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadInitial,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              // Filter & Search Bar
              TextField(
                onChanged: (v) => setState(() => _search = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Search by type, display ID, reference…',
                  prefixIcon: Icon(Icons.search_outlined),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: availableTypes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, i) {
                    final t = availableTypes[i];
                    final label = t == 'all'
                        ? 'All'
                        : MemberTransaction.typeLabels[t] ??
                              t.replaceAll('_', ' ');
                    return ChoiceChip(
                      label: Text(label),
                      selected: _typeFilter == t,
                      onSelected: (_) => setState(() => _typeFilter = t),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Loaded/Filtered Totals (explicitly scoped, never misrepresented as lifetime totals)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filtered Summary (${filtered.length} of ${_loaded.length} loaded${_hasMore ? '+' : ''})',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: AmountText(
                              'USDT Net: ${DecimalUtils.formatUsd(usdtNet, signed: true)}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (ptsNet != Decimal.zero)
                            AmountText(
                              'Points: ${DecimalUtils.formatPlain(ptsNet, decimals: 0, signed: true)} PTS',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: AsyncStateView(
                    kind: ViewStateKind.loading,
                    title: 'Loading transactions…',
                  ),
                )
              else if (_error != null)
                AsyncStateView(
                  kind: ViewStateKind.error,
                  title: 'Unable to load activity',
                  message: _error,
                  onRetry: _loadInitial,
                )
              else if (filtered.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: AsyncStateView(
                      kind: ViewStateKind.empty,
                      title: 'No matching transactions',
                      message: 'Try clearing your search or filter.',
                    ),
                  ),
                )
              else ...[
                Card(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final tx = filtered[i];
                      final pos = tx.amount >= Decimal.zero;
                      final refs = tx.referenceBits;
                      return ListTile(
                        onTap: () => _showDetails(tx),
                        title: Text(tx.displayLabel),
                        subtitle: Text(
                          '${AppDateUtils.formatLocalDateTime(tx.createdAt)}${refs.isNotEmpty ? '\n${refs.join(' · ')}' : ''}',
                        ),
                        isThreeLine: refs.isNotEmpty,
                        trailing: AmountText(
                          tx.formatSignedAmount(),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: tx.isPoints
                                ? theme.colorScheme.primary
                                : pos
                                ? AppColors.successLight
                                : theme.colorScheme.error,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_hasMore) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _loadingMore ? null : _loadMore,
                    child: _loadingMore
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Load Older Transactions'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
