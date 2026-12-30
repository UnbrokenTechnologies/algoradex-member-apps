import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/confirm_sheet.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class FundTransferScreen extends ConsumerStatefulWidget {
  const FundTransferScreen({super.key});

  @override
  ConsumerState<FundTransferScreen> createState() => _FundTransferScreenState();
}

class _FundTransferScreenState extends ConsumerState<FundTransferScreen> {
  final _formKey = GlobalKey<FormState>();
  final _recipientCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  Timer? _debounce;
  int _lookupRequestSeq = 0;
  bool _looking = false;
  MemberLookupResult? _lookup;
  String? _lookupError;
  bool _busy = false;
  String? _submitError;

  @override
  void dispose() {
    _debounce?.cancel();
    _recipientCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _onRecipientChanged(String raw) async {
    _debounce?.cancel();
    final q = raw.trim();
    final seq = ++_lookupRequestSeq;

    if (q.length < 3) {
      setState(() {
        _looking = false;
        _lookup = null;
        _lookupError = null;
      });
      return;
    }

    // Prevent self-transfer against known profile identifiers.
    var profile = ref.read(profileProvider).valueOrNull;
    profile ??= await ref.read(profileProvider.future).catchError((_) => null);
    if (!mounted || seq != _lookupRequestSeq) return;
    if (profile != null && _matchesOwnAccount(q, profile)) {
      setState(() {
        _looking = false;
        _lookup = null;
        _lookupError = 'You cannot transfer funds to your own account.';
      });
      return;
    }

    setState(() {
      _looking = true;
      _lookup = null;
      _lookupError = null;
    });

    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final result = await ref.read(memberRepositoryProvider).lookupMember(q);
        // Ignore stale responses if the user continued typing.
        if (!mounted || seq != _lookupRequestSeq) return;
        setState(() {
          _looking = false;
          _lookup = result;
          _lookupError = result == null
              ? 'No member found with this code.'
              : null;
        });
      } catch (_) {
        if (!mounted || seq != _lookupRequestSeq) return;
        setState(() {
          _looking = false;
          _lookup = null;
          _lookupError = 'Unable to verify recipient right now.';
        });
      }
    });
  }

  bool _matchesOwnAccount(String q, dynamic profile) {
    final lower = q.toLowerCase();
    final upper = q.toUpperCase();
    if (profile.memberCode != null &&
        profile.memberCode!.toUpperCase() == upper) {
      return true;
    }
    if (profile.referralCode.toUpperCase() == upper) return true;
    if (profile.username != null && profile.username!.toLowerCase() == lower) {
      return true;
    }
    if (profile.email != null && profile.email!.toLowerCase() == lower) {
      return true;
    }
    return false;
  }

  Future<void> _submit(Decimal minTransfer) async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_lookup == null) {
      setState(() => _submitError = 'Confirm a valid recipient member first.');
      return;
    }

    final recipient = _recipientCtrl.text.trim();
    final amt = DecimalUtils.tryParsePositive(_amountCtrl.text);
    final balance =
        ref.read(walletProvider).valueOrNull?.balance ?? Decimal.zero;
    if (amt == null || amt < minTransfer) {
      setState(
        () => _submitError =
            'Minimum transfer is ${DecimalUtils.formatUsd(minTransfer)}.',
      );
      return;
    }
    if (amt > balance) {
      setState(() => _submitError = 'Insufficient wallet balance.');
      return;
    }

    final trimmedNote = _noteCtrl.text.trim();
    final confirmed = await showActionReviewSheet(
      context: context,
      title: 'Confirm Fund Transfer',
      subtitle: 'Transfers are instant and cannot be reversed once completed.',
      confirmLabel: 'Transfer Funds',
      rows: [
        ReviewRow(
          label: 'Recipient',
          value:
              '${_lookup!.fullName ?? 'Member'} (${_lookup!.memberCode ?? recipient})',
        ),
        ReviewRow(
          label: 'Amount',
          value: DecimalUtils.formatUsd(amt),
          highlight: true,
        ),
        ReviewRow(
          label: 'Balance After',
          value: DecimalUtils.formatUsd(balance - amt),
        ),
        if (trimmedNote.isNotEmpty)
          ReviewRow(label: 'Note', value: trimmedNote),
      ],
    );
    if (!confirmed) return;

    setState(() {
      _busy = true;
      _submitError = null;
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();
      final res = await ref
          .read(memberRepositoryProvider)
          .transferFunds(
            recipient: recipient,
            amount: amt,
            note: trimmedNote.isEmpty ? null : trimmedNote,
          );
      invalidateFinancialProviders(ref);
      if (!mounted) return;
      final displayId = res['display_id']?.toString() ?? '';
      _recipientCtrl.clear();
      _amountCtrl.clear();
      _noteCtrl.clear();
      setState(() {
        _lookup = null;
        _lookupError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transferred ${DecimalUtils.formatUsd(amt)}${displayId.isNotEmpty ? ' · Ref $displayId' : ''}',
          ),
        ),
      );
    } catch (e) {
      setState(
        () => _submitError = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final walletAsync = ref.watch(walletProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final transfersAsync = ref.watch(myTransfersProvider);

    final configuredMin = settingsAsync.valueOrNull?['transfer_min_amount'];
    final floorOne = Decimal.fromInt(DecimalUtils.minTransfer.toInt());
    final minTransfer = (configuredMin != null && configuredMin > floorOne)
        ? configuredMin
        : floorOne;
    final balance = walletAsync.valueOrNull?.balance ?? Decimal.zero;

    final rows = transfersAsync.valueOrNull ?? const <TransferRow>[];
    final sentTotal = rows
        .where((r) => !r.isIncoming)
        .fold<Decimal>(Decimal.zero, (s, r) => s + r.amount);
    final receivedTotal = rows
        .where((r) => r.isIncoming)
        .fold<Decimal>(Decimal.zero, (s, r) => s + r.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Fund Transfer')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(walletProvider);
            ref.invalidate(myTransfersProvider);
            ref.invalidate(settingsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _StatMiniCard(
                      label: 'Total Sent',
                      value: DecimalUtils.formatUsd(sentTotal),
                      tone: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatMiniCard(
                      label: 'Total Received',
                      value: DecimalUtils.formatUsd(receivedTotal),
                      tone: AppColors.successLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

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
                              'Member Transfer',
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
                        TextFormField(
                          controller: _recipientCtrl,
                          enabled: !_busy,
                          onChanged: _onRecipientChanged,
                          decoration: const InputDecoration(
                            labelText:
                                'Recipient Member Code / Username / Email',
                            hintText: 'e.g. MID2069',
                            prefixIcon: Icon(Icons.person_search_outlined),
                          ),
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) {
                              return 'Enter the recipient member code';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 8),
                        if (_looking)
                          Text(
                            'Checking member…',
                            style: theme.textTheme.bodySmall,
                          )
                        else if (_lookup != null)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.successLight.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.successLight.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.verified_outlined,
                                  size: 18,
                                  color: AppColors.successLight,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${_lookup!.fullName ?? 'Member'} · ${_lookup!.memberCode ?? ''}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_lookupError != null)
                          Text(
                            _lookupError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _amountCtrl,
                          enabled: !_busy && !walletAsync.hasError,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Amount (USDT)',
                            hintText:
                                'Minimum ${DecimalUtils.formatPlain(minTransfer)}',
                            suffixText: 'USDT',
                          ),
                          validator: (v) {
                            final d = DecimalUtils.tryParsePositive(v ?? '');
                            if (d == null) return 'Enter a valid amount';
                            if (d < minTransfer) {
                              return 'Minimum transfer is ${DecimalUtils.formatUsd(minTransfer)}';
                            }
                            if (d > balance)
                              return 'Insufficient wallet balance';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _noteCtrl,
                          enabled: !_busy,
                          maxLength: 140,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(140),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Note (Optional)',
                            hintText: 'Up to 140 characters',
                          ),
                        ),
                        if (_submitError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _submitError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed:
                              (_busy || _lookup == null || walletAsync.hasError)
                              ? null
                              : () => _submit(minTransfer),
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Review & Transfer'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text('Transfer History', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              transfersAsync.when(
                data: (list) {
                  if (list.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No transfers yet',
                          message: 'Sent and received transfers appear here.',
                        ),
                      ),
                    );
                  }
                  return Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final r = list[i];
                        return ListTile(
                          leading: Icon(
                            r.isIncoming
                                ? Icons.south_west_outlined
                                : Icons.north_east_outlined,
                            color: r.isIncoming
                                ? AppColors.successLight
                                : theme.colorScheme.error,
                          ),
                          title: Text(
                            '${r.isIncoming ? 'From' : 'To'} ${r.counterpartyName ?? 'Member'} (${r.counterpartyCode ?? '—'})',
                          ),
                          subtitle: Text(
                            '${r.displayId ?? '—'} · ${AppDateUtils.formatLocalDateTime(r.createdAt)}${r.note?.isNotEmpty == true ? '\nNote: ${r.note}' : ''}',
                          ),
                          isThreeLine: r.note?.isNotEmpty == true,
                          trailing: AmountText(
                            '${r.isIncoming ? '+' : '-'}${DecimalUtils.formatUsd(r.amount)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: r.isIncoming
                                  ? AppColors.successLight
                                  : theme.colorScheme.error,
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
                      title: 'Loading transfer history…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Transfers unavailable',
                      onRetry: () => ref.invalidate(myTransfersProvider),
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

class _StatMiniCard extends StatelessWidget {
  const _StatMiniCard({
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            AmountText(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                color: tone,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
