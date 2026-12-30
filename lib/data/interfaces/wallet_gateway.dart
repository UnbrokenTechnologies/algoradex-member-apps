import 'package:flutter/material.dart';

class WalletConnectionState {
  const WalletConnectionState({
    this.isInitialized = false,
    this.isConnected = false,
    this.address,
    this.chainId,
    this.walletName,
    this.errorMessage,
  });

  final bool isInitialized;
  final bool isConnected;
  final String? address;
  final int? chainId;
  final String? walletName;
  final String? errorMessage;

  WalletConnectionState copyWith({
    bool? isInitialized,
    bool? isConnected,
    String? address,
    int? chainId,
    String? walletName,
    String? errorMessage,
    bool clearAddress = false,
    bool clearError = false,
  }) {
    return WalletConnectionState(
      isInitialized: isInitialized ?? this.isInitialized,
      isConnected: isConnected ?? this.isConnected,
      address: clearAddress ? null : (address ?? this.address),
      chainId: clearAddress ? null : (chainId ?? this.chainId),
      walletName: clearAddress ? null : (walletName ?? this.walletName),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

enum OnChainTxStatus { pending, confirmedSuccess, confirmedFailed }

class WalletActionCancelledException implements Exception {
  const WalletActionCancelledException([
    this.message = 'Request cancelled in wallet.',
  ]);
  final String message;
  @override
  String toString() => message;
}

abstract class WalletGateway {
  Stream<WalletConnectionState> get connectionStream;
  WalletConnectionState get currentState;
  bool get isConfigured;

  Future<void> initialize(BuildContext context);
  Future<WalletConnectionState> connect(BuildContext context);
  Future<void> disconnect();

  Future<String> sendBep20UsdtTransfer({
    required String fromAddress,
    required BigInt amountBaseUnits,
  });

  Future<OnChainTxStatus> checkTransactionReceipt(String txHash);
}
