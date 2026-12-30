import 'package:decimal/decimal.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';

class InvestmentType {
  const InvestmentType({
    required this.id,
    required this.name,
    required this.dailyRoiPct,
    required this.durationDays,
    required this.minAmount,
    required this.maxAmount,
    required this.payoutIntervalDays,
    required this.principalLocked,
    required this.active,
    this.description,
    this.level1Pct,
    this.level2Pct,
    this.level3Pct,
  });

  final String id;
  final String name;
  final String? description;
  final Decimal dailyRoiPct;
  final int durationDays;
  final Decimal minAmount;
  final Decimal maxAmount;
  final int payoutIntervalDays;
  final bool principalLocked;
  final bool active;
  final Decimal? level1Pct;
  final Decimal? level2Pct;
  final Decimal? level3Pct;

  String get termsLabel {
    if (payoutIntervalDays > 1) {
      final cycles = durationDays ~/ payoutIntervalDays;
      if (payoutIntervalDays == 30) {
        return '${DecimalUtils.formatPlain(dailyRoiPct)}% every 30 days (1 month) for $cycles months';
      }
      return '${DecimalUtils.formatPlain(dailyRoiPct)}% every $payoutIntervalDays days ($cycles payouts)';
    }
    return '${DecimalUtils.formatPlain(dailyRoiPct)}% daily for $durationDays days';
  }

  String get shortRateLabel =>
      '${DecimalUtils.formatPlain(dailyRoiPct)}%${payoutIntervalDays > 1 ? '/${payoutIntervalDays}d' : '/day'}';

  factory InvestmentType.fromJson(Map<String, dynamic> json) {
    return InvestmentType(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      dailyRoiPct: DecimalUtils.parse(json['daily_roi_pct']),
      durationDays: (json['duration_days'] as num).toInt(),
      minAmount: DecimalUtils.parse(json['min_amount']),
      maxAmount: DecimalUtils.parse(json['max_amount']),
      payoutIntervalDays: (json['payout_interval_days'] as num?)?.toInt() ?? 1,
      principalLocked: (json['principal_locked'] as bool?) ?? false,
      active: (json['active'] as bool?) ?? true,
      level1Pct: json['level1_pct'] != null
          ? DecimalUtils.parse(json['level1_pct'])
          : null,
      level2Pct: json['level2_pct'] != null
          ? DecimalUtils.parse(json['level2_pct'])
          : null,
      level3Pct: json['level3_pct'] != null
          ? DecimalUtils.parse(json['level3_pct'])
          : null,
    );
  }
}

class MemberInvestment {
  const MemberInvestment({
    required this.id,
    required this.userId,
    required this.typeId,
    required this.planName,
    required this.amount,
    required this.dailyRoiPct,
    required this.durationDays,
    required this.daysCredited,
    required this.totalProfit,
    required this.payoutIntervalDays,
    required this.principalLocked,
    required this.status,
    required this.startedAt,
    this.displayId,
    this.lastCreditedAt,
    this.isBonus = false,
  });

  final String id;
  final String userId;
  final String typeId;
  final String planName;
  final Decimal amount;
  final Decimal dailyRoiPct;
  final int durationDays;
  final int daysCredited;
  final Decimal totalProfit;
  final int payoutIntervalDays;
  final bool principalLocked;
  final String status;
  final DateTime startedAt;
  final String? displayId;
  final DateTime? lastCreditedAt;
  final bool isBonus;

  int get totalPeriods => payoutIntervalDays <= 1
      ? durationDays
      : (durationDays ~/ payoutIntervalDays);

  String get intervalLabel =>
      payoutIntervalDays > 1 ? 'Every $payoutIntervalDays days' : 'Daily';

  factory MemberInvestment.fromJson(Map<String, dynamic> json) {
    final nested = json['investment_types'] as Map<String, dynamic>?;
    return MemberInvestment(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      typeId: json['type_id'] as String,
      planName: (nested?['name'] as String?) ?? 'Plan',
      amount: DecimalUtils.parse(json['amount']),
      dailyRoiPct: DecimalUtils.parse(json['daily_roi_pct']),
      durationDays: (json['duration_days'] as num).toInt(),
      daysCredited: (json['days_credited'] as num?)?.toInt() ?? 0,
      totalProfit: DecimalUtils.parse(json['total_profit']),
      payoutIntervalDays: (json['payout_interval_days'] as num?)?.toInt() ?? 1,
      principalLocked: (json['principal_locked'] as bool?) ?? false,
      status: (json['status'] as String?) ?? 'active',
      startedAt: DateTime.parse(json['started_at'] as String),
      displayId: json['display_id'] as String?,
      lastCreditedAt: json['last_credited_at'] != null
          ? DateTime.tryParse(json['last_credited_at'] as String)
          : null,
      isBonus: (json['is_bonus'] as bool?) ?? false,
    );
  }
}
