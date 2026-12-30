import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/route_sanitizer.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';

class OfferBannerCard extends StatelessWidget {
  const OfferBannerCard({
    super.key,
    required this.offer,
    required this.onDismiss,
    required this.onNavigate,
  });

  final OfferItem offer;
  final VoidCallback onDismiss;
  final void Function(String route) onNavigate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safeRoute =
        RouteSanitizer.sanitizeMemberRoute(offer.buttonUrl) ?? '/deposit';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.local_offer_outlined,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(offer.title, style: theme.textTheme.titleMedium),
                      if (offer.subtitle != null &&
                          offer.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          offer.subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss offer',
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            if (offer.description != null && offer.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                offer.description!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      onDismiss();
                      onNavigate(safeRoute);
                    },
                    child: Text(
                      offer.buttonText?.isNotEmpty == true
                          ? offer.buttonText!
                          : 'View Offer',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onDismiss,
                  child: const Text('Maybe Later'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Offer subject to applicable terms and conditions.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional modal presentation for active dashboard offer on first load.
Future<void> showOfferModalDialog({
  required BuildContext context,
  required OfferItem offer,
  required VoidCallback onDismiss,
  required void Function(String route) onNavigate,
}) {
  final safeRoute =
      RouteSanitizer.sanitizeMemberRoute(offer.buttonUrl) ?? '/deposit';
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Close promotion',
                    onPressed: () {
                      onDismiss();
                      Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (offer.imageUrl != null &&
                  offer.imageUrl!.startsWith('https://')) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    offer.imageUrl!,
                    height: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                offer.title,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              if (offer.subtitle != null && offer.subtitle!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  offer.subtitle!,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (offer.description != null &&
                  offer.description!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  offer.description!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  onDismiss();
                  Navigator.of(ctx).pop();
                  onNavigate(safeRoute);
                },
                child: Text(
                  offer.buttonText?.isNotEmpty == true
                      ? offer.buttonText!
                      : 'Claim Offer',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  onDismiss();
                  Navigator.of(ctx).pop();
                },
                child: const Text('Maybe Later'),
              ),
              const SizedBox(height: 8),
              Text(
                'Offer subject to applicable terms and conditions.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    },
  );
}
