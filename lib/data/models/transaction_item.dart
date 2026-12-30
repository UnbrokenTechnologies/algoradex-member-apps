import 'package:decimal/decimal.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';

class MemberTransaction {
  const MemberTransaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    required this.meta,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String type;
  final Decimal amount;
  final Map<String, dynamic> meta;
  final DateTime createdAt;

  static const Map<String, String> typeLabels = {
    'deposit': 'Deposit',
    'investment': 'Investment',
    'daily_roi': 'Self Daily Income',
    'referral_income': 'Referral Income',
    'level_income': 'Affiliate Income',
    'daily_checkin': 'Daily Check-In',
    'daily_checkin_points': 'Check-In Points',
    'withdraw_request': 'Withdraw Request',
    'withdraw_approved': 'Withdraw Approved',
    'withdraw_refund': 'Withdraw Refund',
    'transfer_in': 'Fund Received',
    'transfer_out': 'Fund Transferred',
    'principal_release': 'Principal Released',
    'token_purchase': 'Token Purchase',
  };

  bool get isPoints => type == 'daily_checkin_points';
  bool get isLevelIncome => type == 'level_income';
  int get displayDecimals => isLevelIncome ? 5 : 2;
  String get unit => isPoints ? 'PTS' : 'USDT';

  String get displayLabel {
    final mapped = typeLabels[type];
    if (mapped != null) return mapped;
    return type
        .split('_')
        .where((s) => s.isNotEmpty)
        .map((s) => s[0].toUpperCase() + s.substring(1))
        .join(' ');
  }

  String? get displayId {
    final raw = meta['display_id']?.toString();
    if (raw != null && raw.isNotEmpty) return raw;
    return null;
  }

  List<String> get referenceBits {
    final bits = <String>[];
    if (displayId != null) bits.add(displayId!);
    if (meta['level'] != null) bits.add('L${meta['level']}');
    if (meta['day'] != null) bits.add('Day ${meta['day']}');
    if (meta['tokens'] != null) {
      bits.add('${DecimalUtils.formatPlain(meta['tokens'], decimals: 4)} ADEX');
    }
    if (meta['investment_id'] != null) {
      final s = meta['investment_id'].toString();
      bits.add('INV #${s.length > 6 ? s.substring(0, 6) : s}');
    }
    if (meta['deposit_id'] != null) {
      final s = meta['deposit_id'].toString();
      bits.add('DEP #${s.length > 6 ? s.substring(0, 6) : s}');
    }
    if (meta['withdraw_id'] != null) {
      final s = meta['withdraw_id'].toString();
      bits.add('WDR #${s.length > 6 ? s.substring(0, 6) : s}');
    }
    if (meta['transfer_id'] != null && displayId == null) {
      final s = meta['transfer_id'].toString();
      bits.add('TRF #${s.length > 6 ? s.substring(0, 6) : s}');
    }
    return bits;
  }

  String formatSignedAmount() {
    if (isPoints) {
      return '${DecimalUtils.formatPlain(amount, decimals: 0, signed: true)} PTS';
    }
    return DecimalUtils.formatUsd(
      amount,
      decimals: displayDecimals,
      signed: true,
    );
  }

  factory MemberTransaction.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['meta'];
    return MemberTransaction(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      type: json['type'] as String,
      amount: DecimalUtils.parse(json['amount']),
      meta: rawMeta is Map<String, dynamic>
          ? rawMeta
          : rawMeta is Map
          ? Map<String, dynamic>.from(rawMeta)
          : <String, dynamic>{},
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
