/// Compile-time application configuration injected via `--dart-define-from-file`.
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const reownProjectId = String.fromEnvironment('REOWN_PROJECT_ID');
  static const memberPortalOrigin = String.fromEnvironment(
    'MEMBER_PORTAL_ORIGIN',
    defaultValue: 'https://www.algoradex.com',
  );
  static const appDeepLinkScheme = String.fromEnvironment(
    'APP_DEEP_LINK_SCHEME',
    defaultValue: 'algoradex',
  );
  static const appDeepLinkHost = String.fromEnvironment(
    'APP_DEEP_LINK_HOST',
    defaultValue: 'app.algoradex.com',
  );

  static bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty && supabasePublishableKey.trim().isNotEmpty;

  static bool get hasReownConfig => reownProjectId.trim().isNotEmpty;

  static String get mobileRedirectUri => '$appDeepLinkScheme://auth-callback';

  static String get webResetPasswordUrl =>
      '${memberPortalOrigin.replaceAll(RegExp(r'/+$'), '')}/reset-password';

  static String referralUrl(String code) {
    final base = memberPortalOrigin.replaceAll(RegExp(r'/+$'), '');
    return '$base/register?ref=${Uri.encodeQueryComponent(code)}';
  }
}
