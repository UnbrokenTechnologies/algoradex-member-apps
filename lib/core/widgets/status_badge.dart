import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';

enum BadgeTone { neutral, success, warning, danger, info }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
  });

  final String label;
  final BadgeTone tone;

  factory StatusBadge.fromStatus(String status) {
    final s = status.toLowerCase().trim();
    if (s == 'approved' ||
        s == 'active' ||
        s == 'completed' ||
        s == 'verified' ||
        s == 'resolved' ||
        s == 'closed') {
      return StatusBadge(label: _capitalize(s), tone: BadgeTone.success);
    }
    if (s == 'pending' ||
        s == 'open' ||
        s == 'confirming' ||
        s == 'verifying') {
      return StatusBadge(label: _capitalize(s), tone: BadgeTone.warning);
    }
    if (s == 'rejected' ||
        s == 'failed' ||
        s == 'blocked' ||
        s == 'cancelled') {
      return StatusBadge(label: _capitalize(s), tone: BadgeTone.danger);
    }
    return StatusBadge(
      label: _capitalize(s.replaceAll('_', ' ')),
      tone: BadgeTone.neutral,
    );
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color fg;
    final Color bg;
    switch (tone) {
      case BadgeTone.success:
        fg = isDark ? AppColors.successDark : AppColors.successLight;
        bg = fg.withValues(alpha: 0.14);
      case BadgeTone.warning:
        fg = isDark ? AppColors.warningDark : AppColors.warningLight;
        bg = fg.withValues(alpha: 0.14);
      case BadgeTone.danger:
        fg = isDark ? AppColors.dangerDark : AppColors.dangerLight;
        bg = fg.withValues(alpha: 0.14);
      case BadgeTone.info:
        fg = isDark ? AppColors.mintOnDark : AppColors.teal;
        bg = fg.withValues(alpha: 0.14);
      case BadgeTone.neutral:
        fg = Theme.of(context).colorScheme.onSurfaceVariant;
        bg = Theme.of(context).colorScheme.surfaceContainerHigh;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
