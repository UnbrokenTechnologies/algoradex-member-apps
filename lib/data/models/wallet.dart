import 'package:decimal/decimal.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';

class MemberWallet {
  const MemberWallet({
    required this.userId,
    required this.balance,
    required this.totalDeposit,
    required this.totalWithdraw,
    required this.totalInvest,
    required this.totalProfit,
    required this.totalReferral,
    required this.totalLevel,
    required this.checkinStreak,
    required this.totalCheckin,
    required this.checkinPoints,
    required this.tokenBalance,
    required this.updatedAt,
    this.lastCheckinDate,
  });

  final String userId;
  final Decimal balance;
  final Decimal totalDeposit;
  final Decimal totalWithdraw;
  final Decimal totalInvest;
  final Decimal totalProfit;
  final Decimal totalReferral;
  final Decimal totalLevel;
  final int checkinStreak;
  final String? lastCheckinDate;
  final Decimal totalCheckin;
  final Decimal checkinPoints;
  final Decimal tokenBalance;
  final DateTime updatedAt;

  factory MemberWallet.fromJson(Map<String, dynamic> json) {
    return MemberWallet(
      userId: json['user_id'] as String,
      balance: DecimalUtils.parse(json['balance']),
      totalDeposit: DecimalUtils.parse(json['total_deposit']),
      totalWithdraw: DecimalUtils.parse(json['total_withdraw']),
      totalInvest: DecimalUtils.parse(json['total_invest']),
      totalProfit: DecimalUtils.parse(json['total_profit']),
      totalReferral: DecimalUtils.parse(json['total_referral']),
      totalLevel: DecimalUtils.parse(json['total_level']),
      checkinStreak: (json['checkin_streak'] as num?)?.toInt() ?? 0,
      lastCheckinDate: json['last_checkin_date'] as String?,
      totalCheckin: DecimalUtils.parse(json['total_checkin']),
      checkinPoints: DecimalUtils.parse(json['checkin_points']),
      tokenBalance: DecimalUtils.parse(json['token_balance']),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
