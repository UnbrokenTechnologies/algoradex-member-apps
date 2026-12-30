import 'package:decimal/decimal.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';

class KycRecord {
  const KycRecord({
    required this.userId,
    required this.fullName,
    required this.docType,
    required this.docNumber,
    required this.status,
    required this.rejectCount,
    required this.submittedAt,
    this.docFrontUrl,
    this.docBackUrl,
    this.reviewedAt,
    this.approvedAt,
  });

  final String userId;
  final String fullName;
  final String docType;
  final String docNumber;
  final String? docFrontUrl;
  final String? docBackUrl;
  final String status;
  final int rejectCount;
  final DateTime submittedAt;
  final DateTime? reviewedAt;
  final DateTime? approvedAt;

  static const List<String> supportedDocTypes = [
    'Aadhaar Card',
    'Passport',
    'National ID',
    'Driving License',
  ];

  int get attemptsLeft => (3 - rejectCount).clamp(0, 3);
  bool get isLocked =>
      status == 'approved' || status == 'pending' || attemptsLeft == 0;

  factory KycRecord.fromJson(Map<String, dynamic> json) {
    return KycRecord(
      userId: json['user_id'] as String,
      fullName: (json['full_name'] as String?) ?? '',
      docType: (json['doc_type'] as String?) ?? 'Passport',
      docNumber: (json['doc_number'] as String?) ?? '',
      docFrontUrl: json['doc_front_url'] as String?,
      docBackUrl: json['doc_back_url'] as String?,
      status: (json['status'] as String?) ?? 'not_submitted',
      rejectCount: (json['reject_count'] as num?)?.toInt() ?? 0,
      submittedAt: DateTime.parse(json['submitted_at'] as String),
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
      approvedAt: json['approved_at'] != null
          ? DateTime.tryParse(json['approved_at'] as String)
          : null,
    );
  }
}

class OfferItem {
  const OfferItem({
    required this.id,
    required this.title,
    required this.targetPage,
    required this.sortOrder,
    required this.isActive,
    required this.startAt,
    this.subtitle,
    this.description,
    this.imageUrl,
    this.offerValue,
    this.offerUnit,
    this.buttonText,
    this.buttonUrl,
    this.endAt,
  });

  final String id;
  final String title;
  final String? subtitle;
  final String? description;
  final String? imageUrl;
  final Decimal? offerValue;
  final String? offerUnit;
  final String? buttonText;
  final String? buttonUrl;
  final String targetPage;
  final int sortOrder;
  final bool isActive;
  final DateTime startAt;
  final DateTime? endAt;

  factory OfferItem.fromJson(Map<String, dynamic> json) {
    return OfferItem(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      subtitle: json['subtitle'] as String?,
      description: json['description'] as String?,
      imageUrl: json['image_url'] as String?,
      offerValue: json['offer_value'] != null
          ? DecimalUtils.parse(json['offer_value'])
          : null,
      offerUnit: json['offer_unit'] as String?,
      buttonText: json['button_text'] as String?,
      buttonUrl: json['button_url'] as String?,
      targetPage: (json['target_page'] as String?) ?? 'all',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      isActive: (json['is_active'] as bool?) ?? false,
      startAt: DateTime.parse(json['start_at'] as String),
      endAt: json['end_at'] != null
          ? DateTime.tryParse(json['end_at'] as String)
          : null,
    );
  }
}

class MemberNotification {
  const MemberNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.amount,
    this.link,
  });

  final String id;
  final String category;
  final String title;
  final String message;
  final Decimal? amount;
  final String? link;
  final bool isRead;
  final DateTime createdAt;

  bool get isPoints => category == 'daily_checkin_points';

  String? get formattedAmount {
    if (amount == null) return null;
    if (isPoints) return '${DecimalUtils.formatPlain(amount, decimals: 0)} pts';
    return '${DecimalUtils.formatPlain(amount, decimals: 5)} USDT';
  }

  factory MemberNotification.fromJson(Map<String, dynamic> json) {
    return MemberNotification(
      id: json['id'] as String,
      category: (json['category'] as String?) ?? 'wallet',
      title: (json['title'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      amount: json['amount'] != null
          ? DecimalUtils.parse(json['amount'])
          : null,
      link: json['link'] as String?,
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.userId,
    required this.subject,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String subject;
  final String status;
  final DateTime createdAt;

  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    return SupportTicket(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      subject: (json['subject'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'open',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.ticketId,
    required this.userId,
    required this.body,
    required this.isAdmin,
    required this.createdAt,
  });

  final String id;
  final String ticketId;
  final String userId;
  final String body;
  final bool isAdmin;
  final DateTime createdAt;

  factory SupportMessage.fromJson(Map<String, dynamic> json) {
    return SupportMessage(
      id: json['id'] as String,
      ticketId: json['ticket_id'] as String,
      userId: json['user_id'] as String,
      body: (json['body'] as String?) ?? '',
      isAdmin: (json['is_admin'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class TokenPurchase {
  const TokenPurchase({
    required this.id,
    required this.userId,
    required this.tokens,
    required this.priceUsd,
    required this.totalUsd,
    required this.createdAt,
    this.displayId,
  });

  final String id;
  final String userId;
  final String? displayId;
  final Decimal tokens;
  final Decimal priceUsd;
  final Decimal totalUsd;
  final DateTime createdAt;

  factory TokenPurchase.fromJson(Map<String, dynamic> json) {
    return TokenPurchase(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      displayId: json['display_id'] as String?,
      tokens: DecimalUtils.parse(json['tokens']),
      priceUsd: DecimalUtils.parse(json['price_usd']),
      totalUsd: DecimalUtils.parse(json['total_usd']),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class DailyCheckin {
  const DailyCheckin({
    required this.id,
    required this.userId,
    required this.checkinDate,
    required this.dayIndex,
    required this.reward,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String checkinDate;
  final int dayIndex;
  final Decimal reward;
  final DateTime createdAt;

  factory DailyCheckin.fromJson(Map<String, dynamic> json) {
    return DailyCheckin(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      checkinDate: (json['checkin_date'] as String?) ?? '',
      dayIndex: (json['day_index'] as num).toInt(),
      reward: DecimalUtils.parse(json['reward']),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class DownlineMember {
  const DownlineMember({
    required this.level,
    required this.id,
    required this.referralCode,
    required this.createdAt,
    this.fullName,
    this.username,
    this.memberCode,
  });

  final int level;
  final String id;
  final String? fullName;
  final String? username;
  final String referralCode;
  final String? memberCode;
  final DateTime createdAt;

  String get displayName {
    final full = fullName?.trim();
    if (full != null && full.isNotEmpty) return full;
    final user = username?.trim();
    if (user != null && user.isNotEmpty) return user;
    return 'Member';
  }

  factory DownlineMember.fromJson(Map<String, dynamic> json) {
    return DownlineMember(
      level: (json['level'] as num).toInt(),
      id: json['id'] as String,
      fullName: json['full_name'] as String?,
      username: json['username'] as String?,
      referralCode: (json['referral_code'] as String?) ?? '',
      memberCode: json['member_code'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
