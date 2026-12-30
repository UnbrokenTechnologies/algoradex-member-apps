import 'dart:async';
import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/core/storage/secure_kv_storage.dart';
import 'package:algoradex_member_mobile/data/interfaces/auth_gateway.dart';
import 'package:algoradex_member_mobile/data/interfaces/market_gateway.dart';
import 'package:algoradex_member_mobile/data/interfaces/member_repository.dart';
import 'package:algoradex_member_mobile/data/interfaces/wallet_gateway.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/data/models/investment.dart';
import 'package:algoradex_member_mobile/data/models/market_models.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/data/models/profile.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/data/models/wallet.dart';

class InMemorySecureKvStorage implements SecureKvStorage {
  final Map<String, String> store = {};

  @override
  Future<void> delete(String key) async => store.remove(key);

  @override
  Future<void> deleteAll() async => store.clear();

  @override
  Future<String?> read(String key) async => store[key];

  @override
  Future<void> write(String key, String value) async => store[key] = value;
}

class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({AuthUserSummary? initialUser}) : _currentUser = initialUser;

  final _controller = StreamController<AuthSessionEvent>.broadcast();
  AuthUserSummary? _currentUser;
  int signOutCalls = 0;

  @override
  Stream<AuthSessionEvent> get authChanges => _controller.stream;

  @override
  AuthUserSummary? get currentUser => _currentUser;

  void emitEvent(AuthEventKind kind, [AuthUserSummary? user]) {
    _currentUser = user;
    _controller.add(AuthSessionEvent(kind: kind, user: user));
  }

  @override
  Future<AuthUserSummary?> restoreSession() async => _currentUser;

  @override
  Future<AuthUserSummary> signIn({
    required String email,
    required String password,
  }) async {
    final user = AuthUserSummary(id: 'user-${email.hashCode}', email: email);
    _currentUser = user;
    _controller.add(AuthSessionEvent(kind: AuthEventKind.signedIn, user: user));
    return user;
  }

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String fullName,
    required String countryName,
    required String phone,
    String? sponsorCode,
    String? redirectTo,
  }) async {
    return SignUpOutcome(
      hasActiveSession: false,
      requiresEmailConfirmation: true,
      user: AuthUserSummary(id: 'new-user', email: email),
    );
  }

  @override
  Future<void> resetPasswordForEmail({
    required String email,
    String? redirectTo,
  }) async {}

  @override
  Future<void> updatePassword(String newPassword) async {}

  @override
  Future<void> verifyCurrentAndChangePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<bool> handleAuthDeepLink(Uri uri) async => true;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _currentUser = null;
    _controller.add(const AuthSessionEvent(kind: AuthEventKind.signedOut));
  }

  void dispose() => _controller.close();
}

class FakeMemberRepository implements MemberRepository {
  final Map<String, MemberProfile> profiles = {};
  final Map<String, MemberWallet> wallets = {};
  Map<String, Decimal> settings = {
    'token_price_usd': Decimal.fromInt(10),
    'transfer_min_amount': Decimal.fromInt(1),
    'level1_pct': Decimal.fromInt(15),
    'level2_pct': Decimal.fromInt(10),
    'level3_pct': Decimal.fromInt(5),
    'checkin_day1': Decimal.fromInt(10),
    'checkin_day2': Decimal.fromInt(20),
    'checkin_day3': Decimal.fromInt(30),
    'checkin_day4': Decimal.fromInt(40),
    'checkin_day5': Decimal.fromInt(50),
    'checkin_day6': Decimal.fromInt(60),
    'checkin_day7': Decimal.fromInt(100),
  };
  OfferItem? activeOffer;
  List<InvestmentType> investmentTypes = [];
  List<MemberInvestment> investments = [];
  List<MemberTransaction> transactions = [];
  List<MemberDeposit> deposits = [];
  List<MemberWithdrawal> withdrawals = [];
  List<TransferRow> transfers = [];
  List<TokenPurchase> tokenPurchases = [];
  List<DailyCheckin> checkins = [];
  List<DownlineMember> downline = [];
  final Map<String, KycRecord> kycs = {};
  final Map<String, List<MemberNotification>> notificationsByUser = {};
  List<SupportTicket> tickets = [];
  final Map<String, List<SupportMessage>> messagesByTicket = {};

  bool throwOnProfileFetch = false;
  bool failNextSupportMessage = false;
  bool failNextTransfer = false;
  int createTicketCalls = 0;
  int withdrawalSubmitCalls = 0;
  int transferCalls = 0;
  int buyTokenCalls = 0;
  int clearNotificationsCalls = 0;

  Future<VerifyDepositResult> Function(String txHash, String? screenshotUrl)?
  onVerifyDeposit;
  Future<MemberLookupResult?> Function(String recipient)? onLookupMember;
  Future<Map<String, Decimal>> Function()? onFetchSettings;

  @override
  Future<MemberProfile?> fetchProfile(String userId) async {
    if (throwOnProfileFetch) throw Exception('Network error');
    return profiles[userId];
  }

  @override
  Future<void> updateUsername({
    required String userId,
    required String username,
  }) async {}

  @override
  Future<MemberProfile> bindWalletAddress({
    required String userId,
    required String address,
  }) async {
    final p = profiles[userId]!;
    final updated = MemberProfile(
      id: p.id,
      fullName: p.fullName,
      username: p.username,
      email: p.email,
      phone: p.phone,
      country: p.country,
      referralCode: p.referralCode,
      memberCode: p.memberCode,
      sponsorId: p.sponsorId,
      kycStatus: p.kycStatus,
      walletAddress: address,
      isBlocked: p.isBlocked,
      blockedReason: p.blockedReason,
      createdAt: p.createdAt,
      updatedAt: DateTime.now(),
    );
    profiles[userId] = updated;
    return updated;
  }

  @override
  Future<MemberWallet?> fetchWallet(String userId) async => wallets[userId];

  @override
  Future<Map<String, Decimal>> fetchSettings() async {
    if (onFetchSettings != null) return onFetchSettings!();
    return settings;
  }

  @override
  Future<OfferItem?> fetchActiveDashboardOffer() async => activeOffer;

  @override
  Future<List<InvestmentType>> fetchInvestmentTypes() async => investmentTypes;

  @override
  Future<List<MemberInvestment>> fetchInvestments(String userId) async =>
      investments.where((e) => e.userId == userId).toList();

  @override
  Future<void> createInvestment({
    required String userId,
    required String typeId,
    required Decimal amount,
  }) async {}

  @override
  Future<List<MemberTransaction>> fetchTransactions(
    String userId, {
    int offset = 0,
    int limit = 50,
  }) async {
    final owned = transactions.where((t) => t.userId == userId).toList();
    if (offset >= owned.length) return const [];
    final end = (offset + limit).clamp(0, owned.length);
    return owned.sublist(offset, end);
  }

  @override
  Future<List<MemberTransaction>> fetchRecent14DayTransactions(
    String userId,
  ) async => transactions.where((t) => t.userId == userId).toList();

  @override
  Future<bool> hasPositiveDeposit(String userId) async => transactions.any(
    (t) => t.userId == userId && t.type == 'deposit' && t.amount > Decimal.zero,
  );

  @override
  Future<List<MemberTransaction>> fetchReferralIncomeHistory(
    String userId,
  ) async => transactions
      .where((t) => t.userId == userId && t.type == 'referral_income')
      .toList();

  @override
  Future<List<MemberDeposit>> fetchDeposits(String userId) async =>
      deposits.where((d) => d.userId == userId).toList();

  @override
  Future<VerifyDepositResult> verifyDeposit({
    required String txHash,
    String? screenshotUrl,
  }) async {
    if (onVerifyDeposit != null) {
      return onVerifyDeposit!(txHash, screenshotUrl);
    }
    return VerifyDepositResult(ok: true, amount: Decimal.fromInt(50));
  }

  @override
  Future<List<MemberWithdrawal>> fetchWithdrawals(String userId) async =>
      withdrawals.where((w) => w.userId == userId).toList();

  @override
  Future<void> submitWithdrawal({
    required String userId,
    required Decimal amount,
    required String address,
  }) async {
    withdrawalSubmitCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    withdrawals.insert(
      0,
      MemberWithdrawal(
        id: 'w-${withdrawals.length + 1}',
        userId: userId,
        amount: amount,
        address: address,
        status: 'pending',
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<MemberLookupResult?> lookupMember(String recipient) async {
    if (onLookupMember != null) return onLookupMember!(recipient);
    return const MemberLookupResult(
      memberCode: 'MID2069',
      fullName: 'Alice Member',
    );
  }

  @override
  Future<List<TransferRow>> listMyTransfers() async => transfers;

  @override
  Future<Map<String, dynamic>> transferFunds({
    required String recipient,
    required Decimal amount,
    String? note,
  }) async {
    transferCalls++;
    if (failNextTransfer) throw Exception('Transfer denied');
    return {'display_id': 'MID1001TRF1', 'amount': amount.toString()};
  }

  @override
  Future<List<TokenPurchase>> fetchTokenPurchases(String userId) async =>
      tokenPurchases.where((p) => p.userId == userId).toList();

  @override
  Future<Map<String, dynamic>> buyTokens(Decimal tokens) async {
    buyTokenCalls++;
    return {'display_id': 'MID1001TKN1', 'tokens': tokens.toString()};
  }

  @override
  Future<List<DailyCheckin>> fetchDailyCheckins(String userId) async =>
      checkins.where((c) => c.userId == userId).toList();

  @override
  Future<({int day, Decimal reward})> claimDailyCheckin() async =>
      (day: 1, reward: Decimal.fromInt(10));

  @override
  Future<List<DownlineMember>> fetchDownline(String userId) async => downline;

  @override
  Future<KycRecord?> fetchKyc(String userId) async => kycs[userId];

  @override
  Future<String?> createKycSignedUrl(String path) async => null;

  @override
  Future<String> uploadKycImage({
    required String userId,
    required String side,
    required Uint8List bytes,
  }) async => '$userId/$side-123.jpg';

  @override
  Future<void> submitKyc({
    required String userId,
    required String fullName,
    required String docType,
    required String docNumber,
    required String frontPath,
    required String backPath,
  }) async {
    final existing = kycs[userId];
    kycs[userId] = KycRecord(
      userId: userId,
      fullName: fullName,
      docType: docType,
      docNumber: docNumber,
      docFrontUrl: frontPath,
      docBackUrl: backPath,
      status: 'pending',
      rejectCount: existing?.rejectCount ?? 0,
      submittedAt: DateTime.now(),
    );
  }

  @override
  Future<List<MemberNotification>> fetchNotifications(
    String userId, {
    int limit = 200,
  }) async => List.unmodifiable(notificationsByUser[userId] ?? const []);

  @override
  VoidCallback subscribeNotifications(String userId, VoidCallback onChanged) =>
      () {};

  @override
  Future<void> markNotificationRead(String id) async {}

  @override
  Future<void> markAllNotificationsRead(String userId) async {}

  @override
  Future<void> clearNotifications(String userId) async {
    clearNotificationsCalls++;
    notificationsByUser[userId] = [];
  }

  @override
  Future<List<SupportTicket>> fetchSupportTickets(String userId) async =>
      tickets.where((t) => t.userId == userId).toList();

  @override
  Future<List<SupportMessage>> fetchTicketMessages(String ticketId) async =>
      messagesByTicket[ticketId] ?? const [];

  @override
  Future<SupportTicket> createSupportTicket({
    required String userId,
    required String subject,
  }) async {
    createTicketCalls++;
    final t = SupportTicket(
      id: 'ticket-$createTicketCalls',
      userId: userId,
      subject: subject,
      status: 'open',
      createdAt: DateTime.now(),
    );
    tickets.insert(0, t);
    return t;
  }

  @override
  Future<void> sendSupportMessage({
    required String ticketId,
    required String userId,
    required String body,
  }) async {
    if (failNextSupportMessage) {
      failNextSupportMessage = false;
      throw Exception('Message insert failed');
    }
    messagesByTicket
        .putIfAbsent(ticketId, () => [])
        .add(
          SupportMessage(
            id: 'msg-${DateTime.now().microsecondsSinceEpoch}',
            ticketId: ticketId,
            userId: userId,
            body: body,
            isAdmin: false,
            createdAt: DateTime.now(),
          ),
        );
  }
}

class FakeWalletGateway implements WalletGateway {
  FakeWalletGateway({WalletConnectionState? initial})
    : _state = initial ?? const WalletConnectionState(isInitialized: true);

  final _controller = StreamController<WalletConnectionState>.broadcast();
  WalletConnectionState _state;
  int sendCalls = 0;
  int disconnectCalls = 0;
  String nextTxHash =
      '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  OnChainTxStatus nextReceiptStatus = OnChainTxStatus.confirmedSuccess;

  @override
  Stream<WalletConnectionState> get connectionStream => _controller.stream;

  @override
  WalletConnectionState get currentState => _state;

  @override
  bool get isConfigured => true;

  void setConnection(WalletConnectionState next) {
    _state = next;
    _controller.add(next);
  }

  @override
  Future<void> initialize(BuildContext context) async {}

  @override
  Future<WalletConnectionState> connect(BuildContext context) async => _state;

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    _state = const WalletConnectionState(
      isInitialized: true,
      isConnected: false,
    );
    _controller.add(_state);
  }

  @override
  Future<String> sendBep20UsdtTransfer({
    required String fromAddress,
    required BigInt amountBaseUnits,
  }) async {
    sendCalls++;
    return nextTxHash;
  }

  @override
  Future<OnChainTxStatus> checkTransactionReceipt(String txHash) async =>
      nextReceiptStatus;

  void dispose() => _controller.close();
}

class FakeMarketGateway implements MarketGateway {
  bool shouldFail = false;
  int fetchCalls = 0;

  @override
  Future<LiveMarketData> fetchPair({
    required String binanceSymbol,
    required String interval,
    int limit = 70,
  }) async {
    fetchCalls++;
    if (shouldFail) throw Exception('Binance unavailable');
    return const LiveMarketData(
      candles: [
        Candle(
          openTimeMs: 1,
          open: 63000,
          high: 63100,
          low: 62950,
          close: 63050,
        ),
        Candle(
          openTimeMs: 2,
          open: 63050,
          high: 63200,
          low: 63000,
          close: 63150,
        ),
      ],
      price: 63150,
      changePct: 1.25,
      high: 63200,
      low: 62950,
      receivedAtUtc: '12:00:00',
    );
  }
}

MemberProfile sampleProfile({
  String id = 'user-1',
  String name = 'Priya Sharma',
  String code = 'MID1001',
  String referralCode = 'REF1001',
  String? walletAddress = '0x1111111111111111111111111111111111111111',
  bool isBlocked = false,
  String? blockedReason,
}) {
  return MemberProfile(
    id: id,
    fullName: name,
    username: name.toLowerCase().replaceAll(' ', '_'),
    email: '$id@example.com',
    phone: '+91 9876543210',
    country: 'India',
    referralCode: referralCode,
    memberCode: code,
    kycStatus: 'approved',
    walletAddress: walletAddress,
    isBlocked: isBlocked,
    blockedReason: blockedReason,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 2),
  );
}

MemberWallet sampleWallet({
  String userId = 'user-1',
  String balance = '500.00',
  String tokenBalance = '12.5000',
  int streak = 2,
  String? lastCheckinDate,
}) {
  return MemberWallet(
    userId: userId,
    balance: Decimal.parse(balance),
    totalDeposit: Decimal.parse('1000.00'),
    totalWithdraw: Decimal.parse('100.00'),
    totalInvest: Decimal.parse('400.00'),
    totalProfit: Decimal.parse('80.00'),
    totalReferral: Decimal.parse('25.00'),
    totalLevel: Decimal.parse('1.23456'),
    checkinStreak: streak,
    lastCheckinDate: lastCheckinDate,
    totalCheckin: Decimal.parse('30.00'),
    checkinPoints: Decimal.parse('30.00'),
    tokenBalance: Decimal.parse(tokenBalance),
    updatedAt: DateTime.utc(2026, 1, 2),
  );
}
