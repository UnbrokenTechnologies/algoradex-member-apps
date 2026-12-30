import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:algoradex_member_mobile/core/constants/countries.dart';
import 'package:algoradex_member_mobile/core/constants/web3_constants.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/utils/decimal_utils.dart';
import 'package:algoradex_member_mobile/core/utils/image_compressor.dart';
import 'package:algoradex_member_mobile/core/utils/route_sanitizer.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';
import 'package:algoradex_member_mobile/features/dashboard/widgets/earnings_chart.dart';
import 'package:algoradex_member_mobile/features/wallet/providers/wallet_connection_provider.dart';

import '../fixtures/fakes.dart';

void main() {
  group('Decimal & Fee Rounding Contracts', () {
    test('withdrawalPreview mirrors 10% fee rounded to 2 decimals', () {
      final p1 = DecimalUtils.withdrawalPreview(Decimal.parse('10'));
      expect(p1.fee, Decimal.parse('1.00'));
      expect(p1.receive, Decimal.parse('9.00'));

      final p2 = DecimalUtils.withdrawalPreview(Decimal.parse('10.05'));
      expect(p2.fee, Decimal.parse('1.01'));
      expect(p2.receive, Decimal.parse('9.04'));

      final p3 = DecimalUtils.withdrawalPreview(Decimal.parse('123.45'));
      expect(p3.fee, Decimal.parse('12.35'));
      expect(p3.receive, Decimal.parse('111.10'));
    });

    test('token increments enforce positive 0.0001 precision', () {
      expect(
        DecimalUtils.isValidTokenIncrement(Decimal.parse('0.0001')),
        isTrue,
      );
      expect(
        DecimalUtils.isValidTokenIncrement(Decimal.parse('12.5000')),
        isTrue,
      );
      expect(
        DecimalUtils.isValidTokenIncrement(Decimal.parse('0.00005')),
        isFalse,
      );
      expect(DecimalUtils.isValidTokenIncrement(Decimal.zero), isFalse);
      expect(DecimalUtils.isValidTokenIncrement(Decimal.parse('-1')), isFalse);
    });
  });

  group('Country Phone Validation', () {
    test('validates India (+91) 10 digits starting with 6-9', () {
      expect(validateMobileForCountry('IN', '9876543210'), isNull);
      expect(validateMobileForCountry('IN', '5876543210'), isNotNull);
      expect(validateMobileForCountry('IN', '98765'), isNotNull);
    });

    test('validates US (+1) and UAE (+971) rules', () {
      expect(validateMobileForCountry('US', '4155550199'), isNull);
      expect(validateMobileForCountry('US', '1155550199'), isNotNull);
      expect(validateMobileForCountry('AE', '501234567'), isNull);
    });
  });

  group('Daily Check-In UTC Boundaries', () {
    final now = DateTime.utc(2026, 5, 10, 23, 55);

    test('already claimed today in UTC locks claim', () {
      final res = AppDateUtils.checkinCycleState(
        streak: 3,
        lastCheckinDate: '2026-05-10',
        now: now,
      );
      expect(res.claimedToday, isTrue);
      expect(res.nextDay, 3);
      expect(res.completedInCycle, 3);
    });

    test(
      'claimed yesterday in UTC advances to next day and wraps after day 7',
      () {
        final day4 = AppDateUtils.checkinCycleState(
          streak: 3,
          lastCheckinDate: '2026-05-09',
          now: now,
        );
        expect(day4.claimedToday, isFalse);
        expect(day4.nextDay, 4);

        final wrap = AppDateUtils.checkinCycleState(
          streak: 7,
          lastCheckinDate: '2026-05-09',
          now: now,
        );
        expect(wrap.claimedToday, isFalse);
        expect(wrap.nextDay, 1);
      },
    );

    test('missed a UTC day resets streak cycle to Day 1', () {
      final reset = AppDateUtils.checkinCycleState(
        streak: 5,
        lastCheckinDate: '2026-05-08',
        now: now,
      );
      expect(reset.claimedToday, isFalse);
      expect(reset.nextDay, 1);
      expect(reset.completedInCycle, 0);
    });
  });

  group('KYC Image Compression & Limits', () {
    test('rejects images larger than 5 MiB', () {
      final tooLarge = Uint8List(KycImageCompressor.maxUploadBytes + 1);
      expect(
        () => KycImageCompressor.compressToJpeg(tooLarge),
        throwsArgumentError,
      );
    });

    test('compresses large bitmap to JPEG under 300 KiB', () {
      final image = img.Image(width: 2000, height: 1400);
      for (var y = 0; y < image.height; y += 4) {
        for (var x = 0; x < image.width; x += 4) {
          image.setPixelRgb(x, y, (x * 3) % 255, (y * 5) % 255, (x + y) % 255);
        }
      }
      final pngBytes = Uint8List.fromList(img.encodePng(image));
      final compressed = KycImageCompressor.compressToJpeg(pngBytes);
      expect(compressed.isNotEmpty, isTrue);
      expect(
        compressed.lengthInBytes,
        lessThanOrEqualTo(KycImageCompressor.targetBytes),
      );
    });
  });

  group('Route Sanitizer & Admin Exclusion', () {
    test('allows known member routes and blocks admin or external links', () {
      expect(RouteSanitizer.sanitizeMemberRoute('/deposit'), '/deposit');
      expect(RouteSanitizer.sanitizeMemberRoute('/withdrawal'), '/withdrawal');
      expect(RouteSanitizer.sanitizeMemberRoute('/admin'), isNull);
      expect(RouteSanitizer.sanitizeMemberRoute('/admin/users'), isNull);
      expect(
        RouteSanitizer.sanitizeMemberRoute('https://evil.example'),
        isNull,
      );
      expect(RouteSanitizer.sanitizeMemberRoute('/unknown-page'), isNull);
    });

    test('extracts referral codes and identifies recovery links', () {
      expect(
        RouteSanitizer.extractReferralCode(
          Uri.parse('algoradex://register?ref=mid123'),
        ),
        'MID123',
      );
      expect(
        RouteSanitizer.isRecoveryUri(
          Uri.parse('algoradex://auth-callback?type=recovery'),
        ),
        isTrue,
      );
    });
  });

  group('Web3 Contract & Pending Deposit Store', () {
    test('verified payment constants and ERC-20 calldata encoding', () {
      expect(Web3Constants.isContractVerified, isTrue);
      expect(
        Web3Constants.addressesEqual(
          '0xFE83A217566513A8E09DF1D221AC9F85A6D95331',
          Web3Constants.depositPaymentAddress,
        ),
        isTrue,
      );
      final units = Web3Constants.parseUsdtToBaseUnits('12.5');
      expect(units, BigInt.parse('12500000000000000000'));
      final calldata = Web3Constants.encodeErc20TransferCalldata(
        toAddress: Web3Constants.depositPaymentAddress,
        amountUnits: units,
      );
      expect(calldata.startsWith('0xa9059cbb'), isTrue);
      expect(calldata.length, 138);
      expect(Web3Constants.bscScanTxUri('invalid'), isNull);
      expect(
        Web3Constants.bscScanTxUri(
          '0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef',
        )?.host,
        'bscscan.com',
      );
    });

    test(
      'pending deposit hash persists per user and rejects corrupt hash',
      () async {
        final storage = InMemorySecureKvStorage();
        final store = PendingDepositStore(storage);
        await store.save(
          'user-a',
          const PendingDepositRecord(
            txHash: '0xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
            amountUsdt: '25',
            senderAddress: '0x1111111111111111111111111111111111111111',
            createdAtIso: '2026-05-10T00:00:00Z',
          ),
        );
        expect((await store.load('user-a'))?.amountUsdt, '25');
        expect(await store.load('user-b'), isNull);
        await storage.write('pending_deposit_tx_user-b', '{"tx_hash":"bad"}');
        expect(await store.load('user-b'), isNull);
      },
    );
  });

  group('14-Day UTC Dashboard Chart Aggregation', () {
    test('buckets profit vs deposit categories accurately in UTC', () {
      final now = DateTime.utc(2026, 5, 14, 10);
      final txs = [
        MemberTransaction(
          id: '1',
          userId: 'u',
          type: 'daily_roi',
          amount: Decimal.parse('12.50'),
          meta: const {},
          createdAt: DateTime.utc(2026, 5, 14, 1),
        ),
        MemberTransaction(
          id: '2',
          userId: 'u',
          type: 'level_income',
          amount: Decimal.parse('1.50000'),
          meta: const {},
          createdAt: DateTime.utc(2026, 5, 14, 2),
        ),
        MemberTransaction(
          id: '3',
          userId: 'u',
          type: 'deposit',
          amount: Decimal.parse('100.00'),
          meta: const {},
          createdAt: DateTime.utc(2026, 5, 13, 23),
        ),
      ];
      final series = build14DayUtcSeries(txs, now: now);
      expect(series.length, 14);
      expect(series.last.utcDate, '2026-05-14');
      expect(series.last.profit, closeTo(14.0, 0.0001));
      expect(series[12].utcDate, '2026-05-13');
      expect(series[12].deposit, closeTo(100.0, 0.0001));
    });
  });
}
