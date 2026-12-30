import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:reown_appkit/reown_appkit.dart';
import 'package:algoradex_member_mobile/core/config/app_config.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/data/interfaces/wallet_gateway.dart';

class ReownWalletGateway implements WalletGateway {
  ReownWalletGateway({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;
  final _controller = StreamController<WalletConnectionState>.broadcast();
  WalletConnectionState _state = const WalletConnectionState();
  ReownAppKitModal? _modal;
  Completer<WalletConnectionState>? _pendingConnect;

  @override
  Stream<WalletConnectionState> get connectionStream => _controller.stream;

  @override
  WalletConnectionState get currentState => _state;

  @override
  bool get isConfigured => AppConfig.hasReownConfig;

  void _emit(WalletConnectionState next) {
    _state = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  @override
  Future<void> initialize(BuildContext context) async {
    if (!isConfigured) {
      _emit(
        const WalletConnectionState(
          isInitialized: false,
          errorMessage: 'WalletConnect project ID is not configured.',
        ),
      );
      return;
    }
    if (_modal != null && _state.isInitialized) {
      _syncFromModal();
      return;
    }

    final bscNetwork =
        ReownAppKitModalNetworks.getNetworkInfo('eip155', '56') ??
        const ReownAppKitModalNetworkInfo(
          name: 'BNB Smart Chain',
          chainId: 'eip155:56',
          currency: 'BNB',
          rpcUrl: 'https://bsc-dataseed.binance.org',
          explorerUrl: 'https://bscscan.com',
        );

    final modal = ReownAppKitModal(
      context: context,
      projectId: AppConfig.reownProjectId,
      disconnectOnDispose: false,
      metadata: PairingMetadata(
        name: 'Algoradex',
        description: 'Algoradex member mobile app',
        url: AppConfig.memberPortalOrigin,
        icons: ['${AppConfig.memberPortalOrigin}/favicon.ico'],
        redirect: Redirect(
          native: '${AppConfig.appDeepLinkScheme}://',
          universal: '${AppConfig.memberPortalOrigin}/dashboard',
        ),
      ),
      featuresConfig: FeaturesConfig(socials: const [], showMainWallets: true),
      optionalNamespaces: {
        'eip155': RequiredNamespace(
          chains: [bscNetwork.chainId],
          methods: const [
            'eth_sendTransaction',
            'personal_sign',
            'eth_signTypedData',
            'wallet_switchEthereumChain',
            'wallet_addEthereumChain',
          ],
          events: const ['chainChanged', 'accountsChanged'],
        ),
      },
    );

    modal.onModalConnect.subscribe((_) {
      _syncFromModal();
      if (_pendingConnect != null && !_pendingConnect!.isCompleted) {
        _pendingConnect!.complete(_state);
      }
    });
    modal.onModalUpdate.subscribe((_) => _syncFromModal());
    modal.onModalNetworkChange.subscribe((_) => _syncFromModal());
    modal.onModalDisconnect.subscribe((_) {
      _emit(
        const WalletConnectionState(isInitialized: true, isConnected: false),
      );
    });
    modal.onModalError.subscribe((err) {
      final msg = err.message;
      _emit(_state.copyWith(errorMessage: msg));
      if (_pendingConnect != null && !_pendingConnect!.isCompleted) {
        _pendingConnect!.completeError(Exception(msg));
      }
    });

    await modal.init();
    _modal = modal;
    _syncFromModal();
  }

  void _syncFromModal() {
    final modal = _modal;
    if (modal == null) return;
    final connected = modal.isConnected && modal.session != null;
    final address = connected ? modal.session?.getAddress('eip155') : null;
    final rawChain = modal.selectedChain?.chainId;
    int? chainId;
    if (rawChain != null) {
      final idPart = rawChain.contains(':')
          ? rawChain.split(':').last
          : rawChain;
      chainId = int.tryParse(idPart);
    }
    _emit(
      WalletConnectionState(
        isInitialized: true,
        isConnected: connected && address != null && address.isNotEmpty,
        address: address,
        chainId: chainId,
        walletName: modal.selectedWallet?.listing.name,
      ),
    );
  }

  @override
  Future<WalletConnectionState> connect(BuildContext context) async {
    if (!isConfigured) {
      throw Exception('WalletConnect project ID is not configured.');
    }
    await initialize(context);
    final modal = _modal!;
    if (modal.isConnected && _state.address != null) {
      return _state;
    }

    _pendingConnect = Completer<WalletConnectionState>();
    await modal.openModalView();
    _syncFromModal();

    if (_state.isConnected) {
      if (!_pendingConnect!.isCompleted) {
        _pendingConnect!.complete(_state);
      }
      return _state;
    }

    try {
      return await _pendingConnect!.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          _syncFromModal();
          if (!_state.isConnected) {
            throw const WalletActionCancelledException(
              'Wallet connection was not completed.',
            );
          }
          return _state;
        },
      );
    } finally {
      _pendingConnect = null;
    }
  }

  @override
  Future<void> disconnect() async {
    final modal = _modal;
    if (modal != null && modal.isConnected) {
      await modal.disconnect();
    }
    _emit(
      WalletConnectionState(
        isInitialized: _state.isInitialized,
        isConnected: false,
      ),
    );
  }

  @override
  Future<String> sendBep20UsdtTransfer({
    required String fromAddress,
    required BigInt amountBaseUnits,
  }) async {
    if (!Web3Constants.isContractVerified) {
      throw StateError('Payment contract addresses failed verification.');
    }
    final modal = _modal;
    if (modal == null || !modal.isConnected || modal.session == null) {
      throw Exception('Connect your wallet before sending.');
    }

    final bscNetwork = ReownAppKitModalNetworks.getNetworkInfo('eip155', '56');
    if (_state.chainId != Web3Constants.bscChainId && bscNetwork != null) {
      await modal.selectChain(bscNetwork, switchChain: true);
    }

    final data = Web3Constants.encodeErc20TransferCalldata(
      toAddress: Web3Constants.depositPaymentAddress,
      amountUnits: amountBaseUnits,
    );

    try {
      final result = await modal.request(
        topic: modal.session!.topic,
        chainId: Web3Constants.bscCaipChainId,
        switchToChainId: Web3Constants.bscCaipChainId,
        request: SessionRequestParams(
          method: 'eth_sendTransaction',
          params: [
            {
              'from': fromAddress,
              'to': Web3Constants.usdtBscContract,
              'value': '0x0',
              'data': data,
            },
          ],
        ),
      );
      final txHash = result?.toString().trim() ?? '';
      if (!Web3Constants.isValidTxHash(txHash)) {
        throw Exception('Wallet returned an invalid transaction hash.');
      }
      return txHash;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('reject') ||
          msg.contains('cancel') ||
          msg.contains('denied') ||
          msg.contains('4001')) {
        throw const WalletActionCancelledException(
          'Transaction cancelled in your wallet.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<OnChainTxStatus> checkTransactionReceipt(String txHash) async {
    if (!Web3Constants.isValidTxHash(txHash)) {
      throw ArgumentError('Invalid transaction hash');
    }
    Object? lastErr;
    for (final rpcUrl in Web3Constants.bscRpcUrls) {
      try {
        final response = await _httpClient
            .post(
              Uri.parse(rpcUrl),
              headers: const {'content-type': 'application/json'},
              body: jsonEncode({
                'jsonrpc': '2.0',
                'id': 1,
                'method': 'eth_getTransactionReceipt',
                'params': [txHash],
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) {
          throw Exception('RPC HTTP ${response.statusCode}');
        }
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        if (decoded['error'] != null) {
          throw Exception(decoded['error'].toString());
        }
        final receipt = decoded['result'];
        if (receipt == null) {
          return OnChainTxStatus.pending;
        }
        if (receipt is Map) {
          final status = receipt['status']?.toString().toLowerCase();
          return status == '0x1'
              ? OnChainTxStatus.confirmedSuccess
              : OnChainTxStatus.confirmedFailed;
        }
      } catch (e) {
        lastErr = e;
      }
    }
    throw Exception('Unable to reach BNB Smart Chain RPC: $lastErr');
  }

  Future<void> dispatchDeepLink(String url) async {
    final modal = _modal;
    if (modal != null) {
      try {
        await modal.dispatchEnvelope(url);
      } catch (_) {}
    }
  }
}
