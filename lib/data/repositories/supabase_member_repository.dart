import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/data/interfaces/member_repository.dart';
import 'package:algoradex_member_mobile/data/models/deposit_withdrawal_transfer.dart';
import 'package:algoradex_member_mobile/data/models/investment.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/data/models/profile.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/data/models/wallet.dart';

class SupabaseMemberRepository implements MemberRepository {
  SupabaseMemberRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<MemberProfile?> fetchProfile(String userId) async {
    final data = await _client
        .from('profiles')
        .select(
          'id,full_name,username,email,phone,country,referral_code,member_code,sponsor_id,kyc_status,wallet_address,is_blocked,blocked_reason,blocked_at,created_at,updated_at',
        )
        .eq('id', userId)
        .maybeSingle();
    if (data == null) return null;
    return MemberProfile.fromJson(data);
  }

  @override
  Future<void> updateUsername({
    required String userId,
    required String username,
  }) async {
    await _client
        .from('profiles')
        .update({
          'username': username.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', userId);
  }

  @override
  Future<MemberProfile> bindWalletAddress({
    required String userId,
    required String address,
  }) async {
    final current = await fetchProfile(userId);
    if (current == null) {
      throw Exception('Unable to verify member profile.');
    }
    if (current.walletAddress != null && current.walletAddress!.isNotEmpty) {
      if (current.walletAddress!.toLowerCase() == address.toLowerCase()) {
        return current;
      }
      throw Exception(
        'Your account is already bound to ${current.walletAddress}.',
      );
    }

    try {
      await _client
          .from('profiles')
          .update({
            'wallet_address': address.trim(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', userId);
    } on PostgrestException catch (e) {
      final isDup =
          e.code == '23505' || e.message.toLowerCase().contains('unique');
      if (isDup) {
        throw Exception('This wallet is already linked to another account.');
      }
      rethrow;
    }

    final refreshed = await fetchProfile(userId);
    if (refreshed == null) {
      throw Exception('Unable to reload profile after binding wallet.');
    }
    return refreshed;
  }

  @override
  Future<MemberWallet?> fetchWallet(String userId) async {
    final data = await _client
        .from('wallets')
        .select(
          'user_id,balance,total_deposit,total_withdraw,total_invest,total_profit,total_referral,total_level,checkin_streak,last_checkin_date,total_checkin,checkin_points,token_balance,updated_at',
        )
        .eq('user_id', userId)
        .maybeSingle();
    if (data == null) return null;
    return MemberWallet.fromJson(data);
  }

  @override
  Future<Map<String, Decimal>> fetchSettings() async {
    final rows = await _client.from('settings').select('key,value');
    final map = <String, Decimal>{};
    for (final row in rows) {
      final key = row['key'] as String?;
      if (key != null) {
        map[key] = DecimalUtils.parse(row['value']);
      }
    }
    return map;
  }

  @override
  Future<OfferItem?> fetchActiveDashboardOffer() async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final data = await _client
        .from('offers')
        .select(
          'id,title,subtitle,description,image_url,offer_value,offer_unit,button_text,button_url,target_page,sort_order,is_active,start_at,end_at',
        )
        .eq('is_active', true)
        .lte('start_at', nowIso)
        .or('end_at.is.null,end_at.gte.$nowIso')
        .inFilter('target_page', ['all', 'dashboard'])
        .order('sort_order', ascending: true)
        .limit(1)
        .maybeSingle();
    if (data == null) return null;
    return OfferItem.fromJson(data);
  }

  @override
  Future<List<InvestmentType>> fetchInvestmentTypes() async {
    final rows = await _client
        .from('investment_types')
        .select(
          'id,name,description,daily_roi_pct,duration_days,min_amount,max_amount,payout_interval_days,principal_locked,active,level1_pct,level2_pct,level3_pct',
        )
        .eq('active', true)
        .order('min_amount', ascending: true);
    return rows.map((e) => InvestmentType.fromJson(e)).toList();
  }

  @override
  Future<List<MemberInvestment>> fetchInvestments(String userId) async {
    final rows = await _client
        .from('investments')
        .select(
          'id,user_id,type_id,amount,daily_roi_pct,duration_days,days_credited,total_profit,payout_interval_days,principal_locked,status,started_at,display_id,last_credited_at,is_bonus,investment_types(name)',
        )
        .eq('user_id', userId)
        .order('started_at', ascending: false);
    return rows.map((e) => MemberInvestment.fromJson(e)).toList();
  }

  @override
  Future<void> createInvestment({
    required String userId,
    required String typeId,
    required Decimal amount,
  }) async {
    await _client.from('investments').insert({
      'user_id': userId,
      'type_id': typeId,
      'amount': double.parse(amount.toString()),
      'daily_roi_pct': 0,
      'duration_days': 0,
    });
  }

  @override
  Future<List<MemberTransaction>> fetchTransactions(
    String userId, {
    int offset = 0,
    int limit = 50,
  }) async {
    final rows = await _client
        .from('transactions')
        .select('id,user_id,type,amount,meta,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    return rows.map((e) => MemberTransaction.fromJson(e)).toList();
  }

  @override
  Future<List<MemberTransaction>> fetchRecent14DayTransactions(
    String userId,
  ) async {
    final since = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 14))
        .toIso8601String();
    final rows = await _client
        .from('transactions')
        .select('id,user_id,type,amount,meta,created_at')
        .eq('user_id', userId)
        .gte('created_at', since)
        .order('created_at', ascending: true);
    return rows.map((e) => MemberTransaction.fromJson(e)).toList();
  }

  @override
  Future<bool> hasPositiveDeposit(String userId) async {
    final row = await _client
        .from('transactions')
        .select('id')
        .eq('user_id', userId)
        .eq('type', 'deposit')
        .gt('amount', 0)
        .order('created_at', ascending: true)
        .limit(1)
        .maybeSingle();
    return row != null;
  }

  @override
  Future<List<MemberTransaction>> fetchReferralIncomeHistory(
    String userId,
  ) async {
    final rows = await _client
        .from('transactions')
        .select('id,user_id,type,amount,meta,created_at')
        .eq('user_id', userId)
        .eq('type', 'referral_income')
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map((e) => MemberTransaction.fromJson(e)).toList();
  }

  @override
  Future<List<MemberDeposit>> fetchDeposits(String userId) async {
    final rows = await _client
        .from('deposits')
        .select(
          'id,user_id,amount,tx_id,screenshot_url,status,display_id,created_at,reviewed_at,approved_at',
        )
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(30);
    return rows.map((e) => MemberDeposit.fromJson(e)).toList();
  }

  @override
  Future<VerifyDepositResult> verifyDeposit({
    required String txHash,
    String? screenshotUrl,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'verify-deposit',
        body: <String, dynamic>{
          'tx_hash': txHash,
          'screenshot_url':
              (screenshotUrl == null || screenshotUrl.trim().isEmpty)
              ? null
              : screenshotUrl.trim(),
        },
      );
      final data = res.data;
      if (data is Map<String, dynamic>) {
        if (data['error'] != null) {
          return VerifyDepositResult(
            ok: false,
            errorMessage: data['error'].toString(),
            statusCode: res.status,
          );
        }
        if (data['ok'] == true) {
          return VerifyDepositResult(
            ok: true,
            amount: data['amount'] != null
                ? DecimalUtils.parse(data['amount'])
                : null,
            fromAddress: data['from']?.toString(),
            statusCode: res.status,
          );
        }
      }
      return VerifyDepositResult(
        ok: res.status >= 200 && res.status < 300,
        statusCode: res.status,
        errorMessage: res.status >= 400
            ? 'Verification failed (${res.status})'
            : null,
      );
    } on FunctionException catch (e) {
      String msg = e.reasonPhrase ?? 'Verification request failed.';
      final details = e.details;
      if (details is Map && details['error'] != null) {
        msg = details['error'].toString();
      }
      return VerifyDepositResult(
        ok: false,
        errorMessage: msg,
        statusCode: e.status,
      );
    }
  }

  @override
  Future<List<MemberWithdrawal>> fetchWithdrawals(String userId) async {
    final rows = await _client
        .from('withdrawals')
        .select(
          'id,user_id,amount,address,status,tx_hash,created_at,reviewed_at,approved_at',
        )
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(30);
    return rows.map((e) => MemberWithdrawal.fromJson(e)).toList();
  }

  @override
  Future<void> submitWithdrawal({
    required String userId,
    required Decimal amount,
    required String address,
  }) async {
    await _client.from('withdrawals').insert({
      'user_id': userId,
      'amount': double.parse(amount.toString()),
      'address': address.trim(),
    });
  }

  @override
  Future<MemberLookupResult?> lookupMember(String recipient) async {
    final res = await _client.rpc(
      'lookup_member',
      params: {'_recipient': recipient.trim()},
    );
    if (res is List && res.isNotEmpty) {
      final first = res.first;
      if (first is Map<String, dynamic>) {
        return MemberLookupResult.fromJson(first);
      }
      if (first is Map) {
        return MemberLookupResult.fromJson(Map<String, dynamic>.from(first));
      }
    }
    return null;
  }

  @override
  Future<List<TransferRow>> listMyTransfers() async {
    final res = await _client.rpc('list_my_transfers');
    if (res is List) {
      return res
          .map((e) => TransferRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  @override
  Future<Map<String, dynamic>> transferFunds({
    required String recipient,
    required Decimal amount,
    String? note,
  }) async {
    final trimmedNote = note?.trim();
    final res = await _client.rpc(
      'transfer_funds',
      params: {
        '_recipient': recipient.trim(),
        '_amount': double.parse(amount.toString()),
        if (trimmedNote != null && trimmedNote.isNotEmpty) '_note': trimmedNote,
      },
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return <String, dynamic>{};
  }

  @override
  Future<List<TokenPurchase>> fetchTokenPurchases(String userId) async {
    final rows = await _client
        .from('token_purchases')
        .select('id,user_id,display_id,tokens,price_usd,total_usd,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((e) => TokenPurchase.fromJson(e)).toList();
  }

  @override
  Future<Map<String, dynamic>> buyTokens(Decimal tokens) async {
    final res = await _client.rpc(
      'buy_tokens',
      params: {'_tokens': double.parse(tokens.toString())},
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return <String, dynamic>{};
  }

  @override
  Future<List<DailyCheckin>> fetchDailyCheckins(String userId) async {
    final rows = await _client
        .from('daily_checkins')
        .select('id,user_id,checkin_date,day_index,reward,created_at')
        .eq('user_id', userId)
        .order('checkin_date', ascending: false)
        .limit(30);
    return rows.map((e) => DailyCheckin.fromJson(e)).toList();
  }

  @override
  Future<({int day, Decimal reward})> claimDailyCheckin() async {
    final res = await _client.rpc('claim_daily_checkin');
    final map = res is Map<String, dynamic>
        ? res
        : Map<String, dynamic>.from(res as Map);
    return (
      day: (map['day'] as num).toInt(),
      reward: DecimalUtils.parse(map['reward']),
    );
  }

  @override
  Future<List<DownlineMember>> fetchDownline(String userId) async {
    final res = await _client.rpc('get_downline', params: {'_user_id': userId});
    if (res is List) {
      return res
          .map(
            (e) => DownlineMember.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    }
    return const [];
  }

  @override
  Future<KycRecord?> fetchKyc(String userId) async {
    final data = await _client
        .from('kyc')
        .select(
          'user_id,full_name,doc_type,doc_number,doc_front_url,doc_back_url,status,reject_count,submitted_at,reviewed_at,approved_at',
        )
        .eq('user_id', userId)
        .maybeSingle();
    if (data == null) return null;
    return KycRecord.fromJson(data);
  }

  @override
  Future<String?> createKycSignedUrl(String path) async {
    try {
      return await _client.storage.from('kyc-docs').createSignedUrl(path, 3600);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String> uploadKycImage({
    required String userId,
    required String side,
    required Uint8List bytes,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = '$userId/$side-$ts.jpg';
    await _client.storage
        .from('kyc-docs')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
    return path;
  }

  @override
  Future<void> submitKyc({
    required String userId,
    required String fullName,
    required String docType,
    required String docNumber,
    required String frontPath,
    required String backPath,
  }) async {
    await _client.from('kyc').upsert({
      'user_id': userId,
      'full_name': fullName.trim(),
      'doc_type': docType,
      'doc_number': docNumber.trim(),
      'doc_front_url': frontPath,
      'doc_back_url': backPath,
      'status': 'pending',
    });
  }

  @override
  Future<List<MemberNotification>> fetchNotifications(
    String userId, {
    int limit = 200,
  }) async {
    final rows = await _client
        .from('notifications')
        .select('id,category,title,message,amount,link,is_read,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map((e) => MemberNotification.fromJson(e)).toList();
  }

  @override
  VoidCallback subscribeNotifications(String userId, VoidCallback onChanged) {
    final channel = _client.channel(
      'notifications-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => onChanged(),
        )
        .subscribe();
    return () {
      _client.removeChannel(channel);
    };
  }

  @override
  Future<void> markNotificationRead(String id) async {
    await _client.from('notifications').update({'is_read': true}).eq('id', id);
  }

  @override
  Future<void> markAllNotificationsRead(String userId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  @override
  Future<void> clearNotifications(String userId) async {
    await _client.from('notifications').delete().eq('user_id', userId);
  }

  @override
  Future<List<SupportTicket>> fetchSupportTickets(String userId) async {
    final rows = await _client
        .from('support_tickets')
        .select('id,user_id,subject,status,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return rows.map((e) => SupportTicket.fromJson(e)).toList();
  }

  @override
  Future<List<SupportMessage>> fetchTicketMessages(String ticketId) async {
    final rows = await _client
        .from('support_messages')
        .select('id,ticket_id,user_id,body,is_admin,created_at')
        .eq('ticket_id', ticketId)
        .order('created_at', ascending: true);
    return rows.map((e) => SupportMessage.fromJson(e)).toList();
  }

  @override
  Future<SupportTicket> createSupportTicket({
    required String userId,
    required String subject,
  }) async {
    final data = await _client
        .from('support_tickets')
        .insert({'user_id': userId, 'subject': subject.trim()})
        .select('id,user_id,subject,status,created_at')
        .single();
    return SupportTicket.fromJson(data);
  }

  @override
  Future<void> sendSupportMessage({
    required String ticketId,
    required String userId,
    required String body,
  }) async {
    await _client.from('support_messages').insert({
      'ticket_id': ticketId,
      'user_id': userId,
      'body': body.trim(),
    });
  }
}
