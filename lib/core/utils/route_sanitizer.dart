/// Sanitizes internal routes from notifications, offers, and deep links.
/// Rejects admin routes, public website-only routes, and arbitrary external links.
class RouteSanitizer {
  const RouteSanitizer._();

  static const Set<String> allowedMemberRoutes = {
    '/dashboard',
    '/wallet',
    '/deposit',
    '/withdrawal',
    '/fund-transfer',
    '/investment',
    '/buy-token',
    '/transactions',
    '/trading-bot',
    '/profile',
    '/change-password',
    '/kyc',
    '/refer',
    '/teams',
    '/check-in',
    '/notifications',
    '/support',
    '/white-paper',
  };

  /// Maps web member links to mobile app routes; returns `null` if disallowed (e.g. `/admin`).
  static String? sanitizeMemberRoute(String? rawLink) {
    if (rawLink == null) return null;
    final trimmed = rawLink.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.hasScheme) return null; // Reject external http/https/javascript links inside internal navigation.

    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    if (path.isEmpty) return null;

    // Never allow admin routes under any circumstance.
    if (path == '/admin' || path.startsWith('/admin/')) {
      return null;
    }

    if (allowedMemberRoutes.contains(path)) {
      return path;
    }

    return null;
  }

  /// Extracts a referral code from an incoming deep link (`/register?ref=ABC`).
  static String? extractReferralCode(Uri uri) {
    final ref = uri.queryParameters['ref']?.trim();
    if (ref == null || ref.isEmpty) return null;
    final cleaned = ref.toUpperCase();
    if (!RegExp(r'^[A-Z0-9_-]{2,24}$').hasMatch(cleaned)) return null;
    return cleaned;
  }

  /// Checks whether an incoming URI represents a password recovery link.
  static bool isRecoveryUri(Uri uri) {
    final type = uri.queryParameters['type']?.toLowerCase();
    if (type == 'recovery') return true;
    final fragment = uri.fragment.toLowerCase();
    if (fragment.contains('type=recovery')) return true;
    if (uri.path.contains('reset-password')) return true;
    return false;
  }
}
