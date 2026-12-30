class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.referralCode,
    required this.kycStatus,
    required this.isBlocked,
    required this.createdAt,
    required this.updatedAt,
    this.fullName,
    this.username,
    this.email,
    this.phone,
    this.country,
    this.memberCode,
    this.sponsorId,
    this.walletAddress,
    this.blockedReason,
    this.blockedAt,
  });

  final String id;
  final String? fullName;
  final String? username;
  final String? email;
  final String? phone;
  final String? country;
  final String referralCode;
  final String? memberCode;
  final String? sponsorId;
  final String kycStatus;
  final String? walletAddress;
  final bool isBlocked;
  final String? blockedReason;
  final DateTime? blockedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayName {
    final full = fullName?.trim();
    if (full != null && full.isNotEmpty) return full;
    final user = username?.trim();
    if (user != null && user.isNotEmpty) return user;
    return 'Member';
  }

  String get firstName => displayName.split(RegExp(r'\s+')).first;

  factory MemberProfile.fromJson(Map<String, dynamic> json) {
    return MemberProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String?,
      username: json['username'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      country: json['country'] as String?,
      referralCode: (json['referral_code'] as String?) ?? '',
      memberCode: json['member_code'] as String?,
      sponsorId: json['sponsor_id'] as String?,
      kycStatus: (json['kyc_status'] as String?) ?? 'not_submitted',
      walletAddress: json['wallet_address'] as String?,
      isBlocked: (json['is_blocked'] as bool?) ?? false,
      blockedReason: json['blocked_reason'] as String?,
      blockedAt: json['blocked_at'] != null
          ? DateTime.tryParse(json['blocked_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
