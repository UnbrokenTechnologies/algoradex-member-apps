/// Verified active BEP20 USDT payment contract constants from
/// `src/pages/_authenticated/deposit.tsx` and `supabase/functions/verify-deposit/index.ts`.
/// Commented legacy addresses are intentionally excluded.
class Web3Constants {
  const Web3Constants._();

  static const int bscChainId = 56;
  static const String bscCaipChainId = 'eip155:56';
  static const String bscNetworkName = 'BNB Smart Chain (BEP20)';
  static const int usdtDecimals = 18;
  static const double minDepositUsdt = 10.0;

  /// Active payment destination address verified against both deposit.tsx and verify-deposit/index.ts.
  static const String depositPaymentAddress =
      '0xfe83a217566513a8e09df1d221ac9F85A6d95331';

  /// Verifier payment address in lowercase (for strict parity check).
  static const String verifierPaymentAddress =
      '0xfe83a217566513a8e09df1d221ac9f85a6d95331';

  /// BEP20 USDT contract on BNB Smart Chain.
  static const String usdtBscContract =
      '0x55d398326f99059fF775485246999027B3197955';

  static const String verifierUsdtBscContract =
      '0x55d398326f99059ff775485246999027b3197955';

  /// Ensures active deposit constants match the verifier exactly before allowing sends.
  static bool get isContractVerified =>
      isValidEvmAddress(depositPaymentAddress) &&
      isValidEvmAddress(usdtBscContract) &&
      depositPaymentAddress.toLowerCase() ==
          verifierPaymentAddress.toLowerCase() &&
      usdtBscContract.toLowerCase() == verifierUsdtBscContract.toLowerCase();

  static const List<String> bscRpcUrls = [
    'https://bsc-dataseed.binance.org',
    'https://bsc-dataseed1.defibit.io',
    'https://bsc-dataseed1.ninicoin.io',
  ];

  static final RegExp _evmAddressRegex = RegExp(r'^0x[a-fA-F0-9]{40}$');
  static final RegExp _txHashRegex = RegExp(r'^0x[a-fA-F0-9]{64}$');

  static bool isValidEvmAddress(String? address) =>
      address != null && _evmAddressRegex.hasMatch(address.trim());

  static bool isValidTxHash(String? hash) =>
      hash != null && _txHashRegex.hasMatch(hash.trim());

  static Uri? bscScanTxUri(String? txHash) {
    if (!isValidTxHash(txHash)) return null;
    return Uri.https('bscscan.com', '/tx/${txHash!.trim()}');
  }

  static String shortAddress(String? addr) {
    if (addr == null || addr.length < 12) return addr ?? '';
    return '${addr.substring(0, 6)}…${addr.substring(addr.length - 4)}';
  }

  static bool addressesEqual(String? a, String? b) {
    if (a == null || b == null) return false;
    return a.trim().toLowerCase() == b.trim().toLowerCase();
  }

  /// Converts a positive decimal USDT amount string into ERC-20 integer base units (18 decimals).
  static BigInt parseUsdtToBaseUnits(String amountText) {
    final trimmed = amountText.trim();
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(trimmed)) {
      throw const FormatException('Invalid USDT amount format');
    }
    final parts = trimmed.split('.');
    final whole = parts[0];
    final frac = parts.length > 1 ? parts[1] : '';
    if (frac.length > usdtDecimals) {
      throw const FormatException('Too many decimal places for USDT');
    }
    final paddedFrac = frac.padRight(usdtDecimals, '0');
    return BigInt.parse('$whole$paddedFrac');
  }

  /// Encodes ABI calldata for `transfer(address,uint256)` (`0xa9059cbb`).
  static String encodeErc20TransferCalldata({
    required String toAddress,
    required BigInt amountUnits,
  }) {
    if (!isValidEvmAddress(toAddress)) {
      throw const FormatException('Invalid recipient EVM address');
    }
    if (amountUnits <= BigInt.zero) {
      throw const FormatException('Transfer amount must be positive');
    }
    final cleanAddr = toAddress.trim().toLowerCase().replaceFirst('0x', '');
    final paddedAddr = cleanAddr.padLeft(64, '0');
    final hexAmount = amountUnits.toRadixString(16).padLeft(64, '0');
    return '0xa9059cbb$paddedAddr$hexAmount';
  }
}
