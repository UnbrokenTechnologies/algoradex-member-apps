import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/confirm_sheet.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/data/interfaces/wallet_gateway.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';
import 'package:algoradex_member_mobile/features/wallet/providers/wallet_connection_provider.dart';

enum DepositFlowPhase {
  idle,
  cancelled,
  broadcast,
  awaitingConfirmation,
  verificationPending,
  verified,
  failed,
}

class DepositScreen extends ConsumerStatefulWidget {
  const DepositScreen({super.key});

  @override
  ConsumerState<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends ConsumerState<DepositScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _screenshotCtrl = TextEditingController();

  DepositFlowPhase _phase = DepositFlowPhase.idle;
  PendingDepositRecord? _pendingTx;
  String? _statusMessage;
  bool _busy = false;

  ProviderSubscription<String?>? _uidSub;

  @override
  void initState() {
    super.initState();
    _uidSub = ref.listenManual(currentUserIdProvider, (_, next) {
      if (next != null && _pendingTx == null) {
        _restorePendingHash();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _restorePendingHash());
  }

  @override
  void dispose() {
    _uidSub?.close();
    _amountCtrl.dispose();
    _screenshotCtrl.dispose();
    super.dispose();
  }

  Future<void> _restorePendingHash() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    final saved = await ref.read(pendingDepositStoreProvider).load(uid);
    if (!mounted || saved == null) return;

    // Check if the saved transaction was already recorded in deposit history.
    final deposits = await ref
        .read(memberRepositoryProvider)
        .fetchDeposits(uid)
        .catchError((_) => <MemberDeposit>[]);
    final alreadyRecorded = deposits.any(
      (d) => d.txId.toLowerCase() == saved.txHash.toLowerCase(),
    );
    if (alreadyRecorded) {
      await ref.read(pendingDepositStoreProvider).clear(uid);
      return;
    }

    if (!mounted) return;
    setState(() {
      _pendingTx = saved;
      _phase = DepositFlowPhase.awaitingConfirmation;
      _statusMessage =
          'Found an unverified broadcast (${Web3Constants.shortAddress(saved.txHash)}). Tap Retry Verification without sending a new payment.';
    });
  }

  Future<void> _startDeposit() async {
    if (_busy) return;
    if (!Web3Constants.isContractVerified) {
      setState(() {
        _phase = DepositFlowPhase.failed;
        _statusMessage = 'Deposit contract addresses could not be verified.';
      });
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    final amountDec = DecimalUtils.tryParsePositive(_amountCtrl.text);
    if (amountDec == null ||
        amountDec < Decimal.fromInt(Web3Constants.minDepositUsdt.toInt())) {
      setState(() {
        _statusMessage =
            'Minimum deposit is ${Web3Constants.minDepositUsdt.toStringAsFixed(0)} USDT.';
      });
      return;
    }

    final walletState = ref.read(walletBindingProvider).connection;
    if (!walletState.isConnected || walletState.address == null) {
      await ref
          .read(walletBindingProvider.notifier)
          .connectAndMaybeBind(context);
      return;
    }

    final senderAddress = walletState.address!;
    final profile = ref.read(profileProvider).valueOrNull;
    if (profile?.walletAddress != null &&
        profile!.walletAddress!.isNotEmpty &&
        !Web3Constants.addressesEqual(profile.walletAddress, senderAddress)) {
      await ref.read(walletBindingProvider.notifier).disconnectSessionOnly();
      setState(() {
        _phase = DepositFlowPhase.failed;
        _statusMessage = 'Connected wallet does not match your bound account wallet. Reconnect your bound wallet.';
      });
      return;
    }

    // Freeze reviewed values before requesting external wallet approval.
    final frozenAmountText = amountDec.toString();
    final frozenScreenshot = _screenshotCtrl.text.trim();
    final baseUnits = Web3Constants.parseUsdtToBaseUnits(frozenAmountText);

    final confirmed = await showActionReviewSheet(
      context: context,
      title: 'Review BEP20 USDT Deposit',
      subtitle: 'Verify all details before approving in your crypto wallet.',
      confirmLabel: 'Approve in Wallet',
      rows: [
        ReviewRow(
          label: 'Amount',
          value: '$frozenAmountText USDT',
          highlight: true,
        ),
        const ReviewRow(label: 'Network', value: Web3Constants.bscNetworkName),
        const ReviewRow(
          label: 'Token Contract',
          value: Web3Constants.usdtBscContract,
        ),
        const ReviewRow(
          label: 'Destination',
          value: Web3Constants.depositPaymentAddress,
        ),
        ReviewRow(label: 'Sender Wallet', value: senderAddress),
      ],
    );
    if (!confirmed) return;

    setState(() {
      _busy = true;
      _phase = DepositFlowPhase.idle;
      _statusMessage = 'Waiting for approval in your connected wallet…';
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();

      final txHash = await ref
          .read(walletGatewayProvider)
          .sendBep20UsdtTransfer(
            fromAddress: senderAddress,
            amountBaseUnits: baseUnits,
          );

      final pending = PendingDepositRecord(
        txHash: txHash,
        amountUsdt: frozenAmountText,
        senderAddress: senderAddress,
        createdAtIso: DateTime.now().toUtc().toIso8601String(),
        screenshotUrl: frozenScreenshot.isEmpty ? null : frozenScreenshot,
      );
      await ref.read(pendingDepositStoreProvider).save(uid, pending);

      if (!mounted) return;
      setState(() {
        _pendingTx = pending;
        _phase = DepositFlowPhase.broadcast;
        _statusMessage =
            'Transaction broadcast (${Web3Constants.shortAddress(txHash)}). Waiting for BNB Smart Chain confirmation…';
      });

      await _confirmAndVerify(pending);
    } on WalletActionCancelledException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = DepositFlowPhase.cancelled;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = DepositFlowPhase.failed;
        _statusMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  /// Polls on-chain receipt and invokes `verify-deposit`. Never broadcasts another payment.
  Future<void> _confirmAndVerify(PendingDepositRecord record) async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    setState(() {
      _busy = true;
      _phase = DepositFlowPhase.awaitingConfirmation;
      _statusMessage =
          'Checking BNB Smart Chain receipt for ${Web3Constants.shortAddress(record.txHash)}…';
    });

    try {
      final gateway = ref.read(walletGatewayProvider);
      OnChainTxStatus chainStatus = OnChainTxStatus.pending;
      for (var attempt = 0; attempt < 15; attempt++) {
        chainStatus = await gateway.checkTransactionReceipt(record.txHash);
        if (chainStatus != OnChainTxStatus.pending) break;
        await Future<void>.delayed(const Duration(seconds: 3));
      }

      if (chainStatus == OnChainTxStatus.confirmedFailed) {
        await ref.read(pendingDepositStoreProvider).clear(uid);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _pendingTx = null;
          _phase = DepositFlowPhase.failed;
          _statusMessage = 'The transaction failed on BNB Smart Chain.';
        });
        return;
      }

      if (chainStatus == OnChainTxStatus.pending) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _phase = DepositFlowPhase.awaitingConfirmation;
          _statusMessage = 'Still waiting for on-chain confirmation. Tap "Retry Verification" shortly — do not send another payment.';
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _phase = DepositFlowPhase.verificationPending;
        _statusMessage =
            'Confirmed on-chain. Verifying deposit with Algoradex…';
      });

      final repo = ref.read(memberRepositoryProvider);
      final result = await repo.verifyDeposit(
        txHash: record.txHash,
        screenshotUrl: record.screenshotUrl,
      );

      if (result.ok) {
        await ref.read(pendingDepositStoreProvider).clear(uid);
        invalidateFinancialProviders(ref);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _pendingTx = null;
          _phase = DepositFlowPhase.verified;
          _amountCtrl.clear();
          _screenshotCtrl.clear();
          _statusMessage =
              'Deposit verified and credited (${result.amount != null ? DecimalUtils.formatUsd(result.amount) : record.amountUsdt}).';
        });
        return;
      }

      // Reconcile duplicate (409) or uncertain responses against deposit history & wallet.
      final deposits = await repo
          .fetchDeposits(uid)
          .catchError((_) => <MemberDeposit>[]);
      final matched = deposits.any(
        (d) => d.txId.toLowerCase() == record.txHash.toLowerCase(),
      );
      if (result.isDuplicate || matched) {
        await ref.read(pendingDepositStoreProvider).clear(uid);
        invalidateFinancialProviders(ref);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _pendingTx = null;
          _phase = DepositFlowPhase.verified;
          _statusMessage =
              'This transaction is already recorded in your deposit history.';
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = DepositFlowPhase.failed;
        _statusMessage = result.errorMessage ?? 'Deposit verification failed. You can retry verification without resending funds.';
      });
    } catch (e) {
      // Reconcile uncertain response against member history before showing failure.
      try {
        final deposits = await ref
            .read(memberRepositoryProvider)
            .fetchDeposits(uid);
        if (deposits.any(
          (d) => d.txId.toLowerCase() == record.txHash.toLowerCase(),
        )) {
          await ref.read(pendingDepositStoreProvider).clear(uid);
          invalidateFinancialProviders(ref);
          if (!mounted) return;
          setState(() {
            _busy = false;
            _pendingTx = null;
            _phase = DepositFlowPhase.verified;
            _statusMessage = 'Deposit reconciled in your deposit history.';
          });
          return;
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = DepositFlowPhase.failed;
        _statusMessage =
            'Verification could not be confirmed (${e.toString().replaceFirst('Exception: ', '')}). Tap Retry Verification — never resend payment.';
      });
    }
  }

  Future<void> _openBscScan(String txHash) async {
    final uri = Web3Constants.bscScanTxUri(txHash);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final depositsAsync = ref.watch(depositsProvider);
    final walletConn = ref.watch(walletBindingProvider);
    final contractOk = Web3Constants.isContractVerified;

    final connected = walletConn.connection.isConnected;
    final connectedAddr = walletConn.connection.address;
    final boundAddr = profile?.walletAddress;

    return Scaffold(
      appBar: AppBar(title: const Text('Deposit USDT')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(depositsProvider);
            ref.invalidate(walletProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              // Wallet & Contract Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BEP20 USDT (BNB Smart Chain)',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Chain ID ${Web3Constants.bscChainId} · ${Web3Constants.usdtDecimals} decimals · Minimum ${Web3Constants.minDepositUsdt.toStringAsFixed(0)} USDT',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Payment Destination',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              Web3Constants.depositPaymentAddress,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFamily: 'monospace',
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy payment address',
                            onPressed: () {
                              Clipboard.setData(
                                const ClipboardData(
                                  text: Web3Constants.depositPaymentAddress,
                                ),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Address copied')),
                              );
                            },
                            icon: const Icon(Icons.copy_outlined, size: 18),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  connected && connectedAddr != null
                                      ? 'Connected: ${Web3Constants.shortAddress(connectedAddr)}'
                                      : (boundAddr != null &&
                                            boundAddr.isNotEmpty)
                                      ? 'Linked: ${Web3Constants.shortAddress(boundAddr)} (Disconnected)'
                                      : 'Wallet Not Connected',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (walletConn.connection.chainId != null)
                                  Text(
                                    'Chain ID: ${walletConn.connection.chainId}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: walletConn.busy || _busy
                                ? null
                                : () => ref
                                      .read(walletBindingProvider.notifier)
                                      .connectAndMaybeBind(context),
                            child: Text(connected ? 'Reconnect' : 'Connect'),
                          ),
                          if (connected) ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Disconnect wallet',
                              onPressed: walletConn.busy || _busy
                                  ? null
                                  : () => ref
                                        .read(walletBindingProvider.notifier)
                                        .disconnectSessionOnly(),
                              icon: const Icon(Icons.link_off_outlined),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Status / Pending Verification Recovery Card
              if (_statusMessage != null || _pendingTx != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            StatusBadge.fromStatus(_phase.name),
                            const Spacer(),
                            if (_pendingTx != null)
                              TextButton(
                                onPressed: () =>
                                    _openBscScan(_pendingTx!.txHash),
                                child: const Text('BscScan'),
                              ),
                          ],
                        ),
                        if (_statusMessage != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _statusMessage!,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                        if (_pendingTx != null) ...[
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _confirmAndVerify(_pendingTx!),
                            icon: const Icon(Icons.verified_outlined),
                            label: const Text('Retry Verification Only'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Deposit Form
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Send BEP20 USDT',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _amountCtrl,
                          enabled: !_busy && contractOk,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Deposit Amount (USDT)',
                            hintText: 'Minimum 10.00',
                            suffixText: 'USDT',
                          ),
                          validator: (v) {
                            final d = DecimalUtils.tryParsePositive(v ?? '');
                            if (d == null) return 'Enter a valid USDT amount';
                            if (d <
                                Decimal.fromInt(
                                  Web3Constants.minDepositUsdt.toInt(),
                                )) {
                              return 'Minimum deposit is 10 USDT';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _screenshotCtrl,
                          enabled: !_busy && contractOk,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'Screenshot URL (Optional)',
                            hintText: 'https://...',
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed:
                              (_busy || !contractOk || _pendingTx != null)
                              ? null
                              : _startDeposit,
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  !contractOk
                                      ? 'Deposit Temporarily Disabled'
                                      : connected
                                      ? 'Review & Send from Wallet'
                                      : 'Connect Wallet to Deposit',
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Deposit History
              Text('Deposit History', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              depositsAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No deposits yet',
                          message: 'Verified deposits will appear here.',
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
                        final d = items[i];
                        final validScan =
                            Web3Constants.bscScanTxUri(d.txId) != null;
                        return ListTile(
                          title: Row(
                            children: [
                              AmountText(
                                DecimalUtils.formatUsd(d.amount),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge.fromStatus(d.status),
                            ],
                          ),
                          subtitle: Text(
                            '${d.displayId ?? Web3Constants.shortAddress(d.txId)} · ${AppDateUtils.formatLocalDateTime(d.createdAt)}',
                          ),
                          trailing: validScan
                              ? IconButton(
                                  tooltip: 'View on BscScan',
                                  onPressed: () => _openBscScan(d.txId),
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
                      title: 'Loading deposits…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Deposit history unavailable',
                      onRetry: () => ref.invalidate(depositsProvider),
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
