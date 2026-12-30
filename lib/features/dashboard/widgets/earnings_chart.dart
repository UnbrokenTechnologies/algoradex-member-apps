import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/data/models/transaction_item.dart';

class DailyChartPoint {
  const DailyChartPoint({
    required this.utcDate,
    required this.profit,
    required this.deposit,
  });

  final String utcDate; // YYYY-MM-DD
  final double profit;
  final double deposit;

  String get shortLabel =>
      utcDate.length >= 10 ? utcDate.substring(5) : utcDate;
}

/// Reproduces the 14-day UTC buckets and transaction categories from `dashboard.tsx`.
List<DailyChartPoint> build14DayUtcSeries(
  List<MemberTransaction> txs, {
  DateTime? now,
}) {
  final endUtc = (now ?? DateTime.now()).toUtc();
  final buckets = <String, ({Decimal profit, Decimal deposit})>{};
  for (var i = 13; i >= 0; i--) {
    final day = endUtc.subtract(Duration(days: i));
    final key =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    buckets[key] = (profit: Decimal.zero, deposit: Decimal.zero);
  }

  for (final tx in txs) {
    final utc = tx.createdAt.toUtc();
    final key =
        '${utc.year.toString().padLeft(4, '0')}-${utc.month.toString().padLeft(2, '0')}-${utc.day.toString().padLeft(2, '0')}';
    final current = buckets[key];
    if (current == null) continue;
    if (tx.type == 'daily_roi' ||
        tx.type == 'level_income' ||
        tx.type == 'referral_income' ||
        tx.type == 'daily_checkin') {
      buckets[key] = (
        profit: current.profit + tx.amount,
        deposit: current.deposit,
      );
    } else if (tx.type == 'deposit') {
      buckets[key] = (
        profit: current.profit,
        deposit: current.deposit + tx.amount,
      );
    }
  }

  return buckets.entries
      .map(
        (e) => DailyChartPoint(
          utcDate: e.key,
          profit: e.value.profit.toDouble(),
          deposit: e.value.deposit.toDouble(),
        ),
      )
      .toList();
}

class EarningsOverviewChart extends StatelessWidget {
  const EarningsOverviewChart({super.key, required this.points});

  final List<DailyChartPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final profitColor = isDark ? AppColors.mintOnDark : AppColors.successLight;
    final depositColor = isDark ? const Color(0xFF60A5FA) : AppColors.teal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Earnings Overview',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Last 14 days (UTC) · Profit & Deposits',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _LegendDot(color: profitColor, label: 'Profit'),
                const SizedBox(width: 12),
                _LegendDot(color: depositColor, label: 'Deposit'),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: points.isEmpty
                  ? Center(
                      child: Text(
                        'No chart activity in the last 14 days',
                        style: theme.textTheme.bodySmall,
                      ),
                    )
                  : CustomPaint(
                      painter: _DualAreaChartPainter(
                        points: points,
                        profitColor: profitColor,
                        depositColor: depositColor,
                        gridColor: theme.colorScheme.outlineVariant,
                        labelColor: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _DualAreaChartPainter extends CustomPainter {
  _DualAreaChartPainter({
    required this.points,
    required this.profitColor,
    required this.depositColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<DailyChartPoint> points;
  final Color profitColor;
  final Color depositColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const leftPad = 40.0;
    const bottomPad = 22.0;
    const topPad = 8.0;
    final chartW = math.max(10.0, size.width - leftPad - 8);
    final chartH = math.max(10.0, size.height - bottomPad - topPad);

    var maxVal = 0.0;
    for (final p in points) {
      maxVal = math.max(maxVal, math.max(p.profit, p.deposit));
    }
    if (maxVal <= 0) maxVal = 10.0;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    final textStyle = TextStyle(color: labelColor, fontSize: 10);
    for (var i = 0; i <= 3; i++) {
      final frac = i / 3;
      final y = topPad + chartH * (1 - frac);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );
      final labelVal = (maxVal * frac).toStringAsFixed(0);
      final tp = TextPainter(
        text: TextSpan(text: '\$$labelVal', style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // X-axis date ticks (start, mid, end)
    final tickIndices = {0, points.length ~/ 2, points.length - 1};
    for (final idx in tickIndices) {
      if (idx < 0 || idx >= points.length) continue;
      final x =
          leftPad +
          (points.length == 1
              ? chartW / 2
              : (idx / (points.length - 1)) * chartW);
      final tp = TextPainter(
        text: TextSpan(text: points[idx].shortLabel, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (x - tp.width / 2).clamp(leftPad, size.width - tp.width);
      tp.paint(canvas, Offset(dx, topPad + chartH + 5));
    }

    void drawSeries(List<double> values, Color color) {
      final path = Path();
      final fillPath = Path();
      for (var i = 0; i < values.length; i++) {
        final x =
            leftPad +
            (values.length == 1
                ? chartW / 2
                : (i / (values.length - 1)) * chartW);
        final y = topPad + chartH * (1 - (values[i] / maxVal).clamp(0.0, 1.0));
        if (i == 0) {
          path.moveTo(x, y);
          fillPath.moveTo(x, topPad + chartH);
          fillPath.lineTo(x, y);
        } else {
          path.lineTo(x, y);
          fillPath.lineTo(x, y);
        }
        if (i == values.length - 1) {
          fillPath.lineTo(x, topPad + chartH);
          fillPath.close();
        }
      }
      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.14)
        ..style = PaintingStyle.fill;
      canvas.drawPath(fillPath, fillPaint);

      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, linePaint);
    }

    drawSeries(points.map((e) => e.deposit).toList(), depositColor);
    drawSeries(points.map((e) => e.profit).toList(), profitColor);
  }

  @override
  bool shouldRepaint(covariant _DualAreaChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.profitColor != profitColor ||
      oldDelegate.depositColor != depositColor;
}
