import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/data/models/investment.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/data/models/profile.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/data/models/wallet.dart';

class VerifyDepositResult {
  const VerifyDepositResult({
    required this.ok,
    this.amount,
    this.fromAddress,
    this.errorMessage,
    this.statusCode,
  });

  final bool ok;
  final Decimal? amount;
  final String? fromAddress;
  final String? errorMessage;
  final int? statusCode;

  bool get isDuplicate => statusCode == 409;
  bool get isWaitingConfirmation => statusCode == 404;
}

abstract class MemberRepository {
  Future<MemberProfile?> fetchProfile(String userId);
  Future<void> updateUsername({
    required String userId,
    required String username,
  });
  Future<MemberProfile> bindWalletAddress({
    required String userId,
    required String address,
  });

  Future<MemberWallet?> fetchWallet(String userId);
  Future<Map<String, Decimal>> fetchSettings();
  Future<OfferItem?> fetchActiveDashboardOffer();

  Future<List<InvestmentType>> fetchInvestmentTypes();
  Future<List<MemberInvestment>> fetchInvestments(String userId);
  Future<void> createInvestment({
    required String userId,
    required String typeId,
    required Decimal amount,
  });

  Future<List<MemberTransaction>> fetchTransactions(
    String userId, {
    int offset = 0,
    int limit = 50,
  });
  Future<List<MemberTransaction>> fetchRecent14DayTransactions(String userId);
  Future<bool> hasPositiveDeposit(String userId);
  Future<List<MemberTransaction>> fetchReferralIncomeHistory(String userId);

  Future<List<MemberDeposit>> fetchDeposits(String userId);
  Future<VerifyDepositResult> verifyDeposit({
    required String txHash,
    String? screenshotUrl,
  });

  Future<List<MemberWithdrawal>> fetchWithdrawals(String userId);
  Future<void> submitWithdrawal({
    required String userId,
    required Decimal amount,
    required String address,
  });

  Future<MemberLookupResult?> lookupMember(String recipient);
  Future<List<TransferRow>> listMyTransfers();
  Future<Map<String, dynamic>> transferFunds({
    required String recipient,
    required Decimal amount,
    String? note,
  });

  Future<List<TokenPurchase>> fetchTokenPurchases(String userId);
  Future<Map<String, dynamic>> buyTokens(Decimal tokens);

  Future<List<DailyCheckin>> fetchDailyCheckins(String userId);
  Future<({int day, Decimal reward})> claimDailyCheckin();

  Future<List<DownlineMember>> fetchDownline(String userId);

  Future<KycRecord?> fetchKyc(String userId);
  Future<String?> createKycSignedUrl(String path);
  Future<String> uploadKycImage({
    required String userId,
    required String side,
    required Uint8List bytes,
  });
  Future<void> submitKyc({
    required String userId,
    required String fullName,
    required String docType,
    required String docNumber,
    required String frontPath,
    required String backPath,
  });

  Future<List<MemberNotification>> fetchNotifications(
    String userId, {
    int limit = 200,
  });
  VoidCallback subscribeNotifications(String userId, VoidCallback onChanged);
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead(String userId);
  Future<void> clearNotifications(String userId);

  Future<List<SupportTicket>> fetchSupportTickets(String userId);
  Future<List<SupportMessage>> fetchTicketMessages(String ticketId);
  Future<SupportTicket> createSupportTicket({
    required String userId,
    required String subject,
  });
  Future<void> sendSupportMessage({
    required String ticketId,
    required String userId,
    required String body,
  });
}
