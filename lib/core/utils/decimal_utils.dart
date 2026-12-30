import 'package:decimal/decimal.dart';
import 'package:rational/rational.dart';

/// Precise decimal arithmetic helpers for financial displays and calculations.
class DecimalUtils {
  const DecimalUtils._();

  static const int withdrawalFeePct = 10;
  static const double minWithdrawal = 10.0;
  static const double minTransfer = 1.0;

  static Decimal parse(Object? raw, {Decimal? fallback}) {
    if (raw == null) return fallback ?? Decimal.zero;
    if (raw is Decimal) return raw;
    if (raw is int) return Decimal.fromInt(raw);
    if (raw is num) {
      return Decimal.tryParse(raw.toString()) ?? fallback ?? Decimal.zero;
    }
    return Decimal.tryParse(raw.toString().trim()) ?? fallback ?? Decimal.zero;
  }

  static Decimal? tryParsePositive(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    final val = Decimal.tryParse(cleaned);
    if (val == null || val <= Decimal.zero) return null;
    return val;
  }

  /// Mirrors `withdrawalPreview` in `src/lib/withdrawal-preview.ts`:
  /// fee = round2(amount * 10 / 100), receive = round2(amount - fee).
  static ({Decimal fee, Decimal receive}) withdrawalPreview(Decimal amount) {
    if (amount <= Decimal.zero) {
      return (fee: Decimal.zero, receive: Decimal.zero);
    }
    final Rational ratio =
        amount.toRational() * Rational.fromInt(withdrawalFeePct, 100);
    final fee = _roundHalfUp(ratio.toDecimal(scaleOnInfinitePrecision: 12), 2);
    final receive = _roundHalfUp(amount - fee, 2);
    return (fee: fee, receive: receive);
  }

  static Decimal _roundHalfUp(Decimal value, int scale) {
    return value.round(scale: scale);
  }

  static String formatUsd(
    Object? raw, {
    int decimals = 2,
    bool signed = false,
  }) {
    final d = parse(raw);
    final rounded = d.round(scale: decimals);
    final isNeg = rounded < Decimal.zero;
    final absVal = rounded.abs().toStringAsFixed(decimals);
    if (isNeg) return '-\$$absVal';
    if (signed && rounded > Decimal.zero) return '+\$$absVal';
    return '\$$absVal';
  }

  static String formatPlain(
    Object? raw, {
    int decimals = 2,
    bool signed = false,
  }) {
    final d = parse(raw);
    final rounded = d.round(scale: decimals);
    final isNeg = rounded < Decimal.zero;
    final absVal = rounded.abs().toStringAsFixed(decimals);
    if (isNeg) return '-$absVal';
    if (signed && rounded > Decimal.zero) return '+$absVal';
    return absVal;
  }

  static String formatAdex(Object? raw) =>
      '${formatPlain(raw, decimals: 4)} ADEX';

  static String formatPoints(Object? raw, {int decimals = 2}) =>
      '${formatPlain(raw, decimals: decimals)} PTS';

  /// Validates that [qty] is > 0 and an exact 0.0001 increment (up to 4 decimal places).
  static bool isValidTokenIncrement(Decimal qty) {
    if (qty <= Decimal.zero) return false;
    final scaled = qty * Decimal.fromInt(10000);
    return scaled == scaled.truncate();
  }
}
