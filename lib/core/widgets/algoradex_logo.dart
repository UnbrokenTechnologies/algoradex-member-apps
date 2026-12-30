import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';

/// Complete Algoradex logo on a quiet light surface, preserving original proportions,
/// lettering, and colors (for Splash and Auth screens).
class AlgoradexFullLogo extends StatelessWidget {
  const AlgoradexFullLogo({super.key, this.width = 160});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Image.asset(
        'assets/images/logo.jpg',
        width: width,
        fit: BoxFit.contain,
        semanticLabel: 'Algoradex logo',
      ),
    );
  }
}

/// Compact wordmark for top app bars (never squeezes the full logo into a tiny avatar).
class AlgoradexWordmark extends StatelessWidget {
  const AlgoradexWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 24,
          decoration: BoxDecoration(
            color: isDark ? AppColors.mintOnDark : AppColors.teal,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'ALGORADEX',
              maxLines: 1,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}
