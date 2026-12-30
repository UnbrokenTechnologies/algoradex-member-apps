import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/data/models/market_models.dart';

class CandlestickChart extends StatelessWidget {
  const CandlestickChart({
    super.key,
    required this.candles,
    required this.currentPrice,
    required this.isUp,
  });

  final List<Candle> candles;
  final double currentPrice;
  final bool isUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 240,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.deepNavy,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: candles.isEmpty
          ? Center(
              child: Text(
                'Chart data unavailable',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
            )
          : CustomPaint(
              painter: _CandlestickPainter(
                candles: candles,
                currentPrice: currentPrice,
                isUp: isUp,
              ),
              child: const SizedBox.expand(),
            ),
    );
  }
}

class _CandlestickPainter extends CustomPainter {
  _CandlestickPainter({
    required this.candles,
    required this.currentPrice,
    required this.isUp,
  });

  final List<Candle> candles;
  final double currentPrice;
  final bool isUp;

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    var minVal = candles.first.low;
    var maxVal = candles.first.high;
    for (final c in candles) {
      minVal = math.min(minVal, c.low);
      maxVal = math.max(maxVal, c.high);
    }
    final range = (maxVal - minVal) <= 0 ? 1.0 : (maxVal - minVal);

    const topPad = 14.0;
    const bottomPad = 14.0;
    const rightAxisPad = 62.0;
    final plotW = math.max(20.0, size.width - rightAxisPad);
    final plotH = math.max(20.0, size.height - topPad - bottomPad);

    double yOf(double price) =>
        topPad + (1.0 - ((price - minVal) / range).clamp(0.0, 1.0)) * plotH;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final p = minVal + (range * i) / 4;
      final y = yOf(p);
      canvas.drawLine(Offset(0, y), Offset(plotW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: p < 10 ? p.toStringAsFixed(4) : p.toStringAsFixed(2),
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(plotW + 4, y - tp.height / 2));
    }

    final slotW = plotW / candles.length;
    final bodyW = math.max(2.0, slotW * 0.62);

    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final color = c.isBullish
          ? AppColors.mintOnDark
          : const Color(0xFFEF4444);
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.2;

      final cx = i * slotW + slotW / 2;
      canvas.drawLine(Offset(cx, yOf(c.high)), Offset(cx, yOf(c.low)), paint);

      final yOpen = yOf(c.open);
      final yClose = yOf(c.close);
      final top = math.min(yOpen, yClose);
      final height = math.max(1.5, (yOpen - yClose).abs());
      canvas.drawRect(
        Rect.fromLTWH(cx - bodyW / 2, top, bodyW, height),
        paint..style = PaintingStyle.fill,
      );
    }

    // Current price line
    if (currentPrice > 0) {
      final py = yOf(currentPrice);
      final priceColor = isUp ? AppColors.mintOnDark : const Color(0xFFEF4444);
      final linePaint = Paint()
        ..color = priceColor
        ..strokeWidth = 1;
      canvas.drawLine(Offset(0, py), Offset(plotW, py), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CandlestickPainter oldDelegate) =>
      oldDelegate.candles != candles ||
      oldDelegate.currentPrice != currentPrice ||
      oldDelegate.isUp != isUp;
}
