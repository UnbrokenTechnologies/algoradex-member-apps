import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/core/storage/secure_kv_storage.dart';
import 'package:algoradex_member_mobile/core/widgets/confirm_sheet.dart';
import 'package:algoradex_member_mobile/data/interfaces/member_repository.dart';
import 'package:algoradex_member_mobile/data/interfaces/wallet_gateway.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class PendingDepositRecord {
  const PendingDepositRecord({
    required this.txHash,
    required this.amountUsdt,
    required this.senderAddress,
    required this.createdAtIso,
    this.screenshotUrl,
  });

  final String txHash;
  final String amountUsdt;
  final String senderAddress;
  final String createdAtIso;
  final String? screenshotUrl;

  Map<String, dynamic> toJson() => {
    'tx_hash': txHash,
    'amount_usdt': amountUsdt,
    'sender_address': senderAddress,
    'created_at': createdAtIso,
    'screenshot_url': screenshotUrl,
  };

  factory PendingDepositRecord.fromJson(Map<String, dynamic> json) {
    return PendingDepositRecord(
      txHash: json['tx_hash'] as String,
      amountUsdt: json['amount_usdt'] as String,
      senderAddress: json['sender_address'] as String,
      createdAtIso: json['created_at'] as String,
      screenshotUrl: json['screenshot_url'] as String?,
    );
  }
}

class PendingDepositStore {
  PendingDepositStore(this._storage);

  final SecureKvStorage _storage;

  String _key(String userId) => 'pending_deposit_tx_$userId';

  Future<PendingDepositRecord?> load(String userId) async {
    final raw = await _storage.read(_key(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final record = PendingDepositRecord.fromJson(map);
      if (!Web3Constants.isValidTxHash(record.txHash)) return null;
      return record;
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String userId, PendingDepositRecord record) async {
    await _storage.write(_key(userId), jsonEncode(record.toJson()));
  }

  Future<void> clear(String userId) async {
    await _storage.delete(_key(userId));
  }
}

final pendingDepositStoreProvider = Provider<PendingDepositStore>(
  (ref) => PendingDepositStore(ref.watch(secureKvStorageProvider)),
);

class WalletBindingState {
  const WalletBindingState({
    this.connection = const WalletConnectionState(),
    this.busy = false,
    this.notice,
    this.error,
  });

  final WalletConnectionState connection;
  final bool busy;
  final String? notice;
  final String? error;

  WalletBindingState copyWith({
    WalletConnectionState? connection,
    bool? busy,
    String? notice,
    String? error,
    bool clearNotice = false,
    bool clearError = false,
  }) {
    return WalletBindingState(
      connection: connection ?? this.connection,
      busy: busy ?? this.busy,
      notice: clearNotice ? null : (notice ?? this.notice),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class WalletBindingController extends StateNotifier<WalletBindingState> {
  WalletBindingController({
    required Ref ref,
    required WalletGateway gateway,
    required MemberRepository repo,
  }) : _ref = ref,
       _gateway = gateway,
       _repo = repo,
       super(WalletBindingState(connection: gateway.currentState)) {
    _sub = _gateway.connectionStream.listen((conn) {
      state = state.copyWith(connection: conn);
      if (conn.isConnected && conn.address != null) {
        _reconcileConnectedWallet(conn.address!);
      }
    });
  }

  final Ref _ref;
  final WalletGateway _gateway;
  final MemberRepository _repo;
  StreamSubscription<WalletConnectionState>? _sub;

  Future<void> _reconcileConnectedWallet(String connectedAddress) async {
    final uid = _ref.read(currentUserIdProvider);
    if (uid == null) return;
    final profile = await _repo.fetchProfile(uid);
    final bound = profile?.walletAddress;
    if (bound != null &&
        bound.isNotEmpty &&
        !Web3Constants.addressesEqual(bound, connectedAddress)) {
      await _gateway.disconnect();
      state = state.copyWith(
        error:
            'Connected wallet (${Web3Constants.shortAddress(connectedAddress)}) does not match your bound account wallet (${Web3Constants.shortAddress(bound)}). Reconnect the bound wallet.',
      );
    }
  }

  /// Connects external wallet via Reown/WalletConnect and enforces one-time binding rules.
  Future<void> connectAndMaybeBind(BuildContext context) async {
    if (state.busy) return;
    final uid = _ref.read(currentUserIdProvider);
    if (uid == null) return;

    state = state.copyWith(busy: true, clearError: true, clearNotice: true);
    try {
      await _ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();
      if (!context.mounted) {
        state = state.copyWith(busy: false);
        return;
      }
      final conn = await _gateway.connect(context);
      final connectedAddr = conn.address;
      if (!conn.isConnected || connectedAddr == null || connectedAddr.isEmpty) {
        state = state.copyWith(
          busy: false,
          error: 'Wallet connection did not complete.',
        );
        return;
      }

      // Always re-read profile before making any binding decision.
      final profile = await _repo.fetchProfile(uid);
      if (profile == null) {
        await _gateway.disconnect();
        state = state.copyWith(
          busy: false,
          error: 'Unable to load member profile to verify wallet binding.',
        );
        return;
      }

      final bound = profile.walletAddress;
      if (bound != null && bound.isNotEmpty) {
        if (!Web3Constants.addressesEqual(bound, connectedAddr)) {
          await _gateway.disconnect();
          state = state.copyWith(
            busy: false,
            error:
                'Wallet mismatch: this account is permanently bound to ${Web3Constants.shortAddress(bound)}. Connected wallet ${Web3Constants.shortAddress(connectedAddr)} was disconnected.',
          );
          return;
        }
        state = state.copyWith(
          busy: false,
          connection: conn,
          notice:
              'Bound wallet ${Web3Constants.shortAddress(bound)} reconnected.',
        );
        _ref.invalidate(profileProvider);
        return;
      }

      if (!context.mounted) {
        state = state.copyWith(busy: false);
        return;
      }

      // Ask explicit confirmation before first one-time binding.
      final confirmed = await showActionReviewSheet(
        context: context,
        title: 'Bind Wallet Address',
        subtitle: 'Your wallet address is bound once to your Algoradex account and cannot be overwritten later.',
        confirmLabel: 'Confirm & Bind Wallet',
        rows: [
          ReviewRow(label: 'Network', value: Web3Constants.bscNetworkName),
          ReviewRow(label: 'Address', value: connectedAddr, highlight: true),
        ],
      );

      if (!confirmed) {
        await _gateway.disconnect();
        state = state.copyWith(
          busy: false,
          notice: 'Wallet binding cancelled.',
        );
        return;
      }

      await _repo.bindWalletAddress(userId: uid, address: connectedAddr);
      _ref.invalidate(profileProvider);
      await _ref.read(authControllerProvider.notifier).refreshAccessCheck();
      state = state.copyWith(
        busy: false,
        connection: conn,
        notice:
            'Wallet ${Web3Constants.shortAddress(connectedAddr)} bound to your account.',
      );
    } on WalletActionCancelledException catch (e) {
      state = state.copyWith(busy: false, notice: e.message);
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (msg.toLowerCase().contains('another account') ||
          msg.toLowerCase().contains('already bound')) {
        await _gateway.disconnect();
      }
      state = state.copyWith(busy: false, error: msg);
    }
  }

  /// Disconnects only the live wallet session; preserves `profiles.wallet_address` binding.
  Future<void> disconnectSessionOnly() async {
    state = state.copyWith(busy: true, clearError: true, clearNotice: true);
    try {
      await _gateway.disconnect();
      state = state.copyWith(
        busy: false,
        notice: 'Wallet disconnected. Your account binding remains preserved.',
      );
    } catch (e) {
      state = state.copyWith(
        busy: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final walletBindingProvider =
    StateNotifierProvider<WalletBindingController, WalletBindingState>(
      (ref) => WalletBindingController(
        ref: ref,
        gateway: ref.watch(walletGatewayProvider),
        repo: ref.watch(memberRepositoryProvider),
      ),
    );
