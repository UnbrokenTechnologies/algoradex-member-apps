import 'package:decimal/decimal.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';

class MemberDeposit {
  const MemberDeposit({
    required this.id,
    required this.userId,
    required this.amount,
    required this.txId,
    required this.status,
    required this.createdAt,
    this.displayId,
    this.screenshotUrl,
    this.approvedAt,
    this.reviewedAt,
  });

  final String id;
  final String userId;
  final Decimal amount;
  final String txId;
  final String status;
  final DateTime createdAt;
  final String? displayId;
  final String? screenshotUrl;
  final DateTime? approvedAt;
  final DateTime? reviewedAt;

  factory MemberDeposit.fromJson(Map<String, dynamic> json) {
    return MemberDeposit(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      amount: DecimalUtils.parse(json['amount']),
      txId: json['tx_id'] as String,
      status: (json['status'] as String?) ?? 'pending',
      createdAt: DateTime.parse(json['created_at'] as String),
      displayId: json['display_id'] as String?,
      screenshotUrl: json['screenshot_url'] as String?,
      approvedAt: json['approved_at'] != null
          ? DateTime.tryParse(json['approved_at'] as String)
          : null,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
    );
  }
}

class MemberWithdrawal {
  const MemberWithdrawal({
    required this.id,
    required this.userId,
    required this.amount,
    required this.address,
    required this.status,
    required this.createdAt,
    this.txHash,
    this.approvedAt,
    this.reviewedAt,
  });

  final String id;
  final String userId;
  final Decimal amount;
  final String address;
  final String status;
  final DateTime createdAt;
  final String? txHash;
  final DateTime? approvedAt;
  final DateTime? reviewedAt;

  factory MemberWithdrawal.fromJson(Map<String, dynamic> json) {
    return MemberWithdrawal(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      amount: DecimalUtils.parse(json['amount']),
      address: json['address'] as String,
      status: (json['status'] as String?) ?? 'pending',
      createdAt: DateTime.parse(json['created_at'] as String),
      txHash: json['tx_hash'] as String?,
      approvedAt: json['approved_at'] != null
          ? DateTime.tryParse(json['approved_at'] as String)
          : null,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
    );
  }
}

class TransferRow {
  const TransferRow({
    required this.id,
    required this.direction,
    required this.amount,
    required this.createdAt,
    this.displayId,
    this.note,
    this.counterpartyCode,
    this.counterpartyName,
  });

  final String id;
  final String? displayId;
  final String direction; // 'in' | 'out'
  final Decimal amount;
  final String? note;
  final String? counterpartyCode;
  final String? counterpartyName;
  final DateTime createdAt;

  bool get isIncoming => direction == 'in';

  factory TransferRow.fromJson(Map<String, dynamic> json) {
    return TransferRow(
      id: json['id'] as String,
      displayId: json['display_id'] as String?,
      direction: (json['direction'] as String?) ?? 'out',
      amount: DecimalUtils.parse(json['amount']),
      note: json['note'] as String?,
      counterpartyCode: json['counterparty_code'] as String?,
      counterpartyName: json['counterparty_name'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class MemberLookupResult {
  const MemberLookupResult({this.memberCode, this.fullName});

  final String? memberCode;
  final String? fullName;

  factory MemberLookupResult.fromJson(Map<String, dynamic> json) {
    return MemberLookupResult(
      memberCode: json['member_code'] as String?,
      fullName: json['full_name'] as String?,
    );
  }
}
