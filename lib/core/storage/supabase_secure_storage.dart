import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Persists Supabase Auth session tokens in OS-protected storage (Android Keystore / iOS Keychain).
class SupabaseSecureLocalStorage extends LocalStorage {
  SupabaseSecureLocalStorage([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;
  static const _sessionKey = 'algoradex_supabase_session_v1';

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    final val = await _storage.read(key: _sessionKey);
    return val != null && val.isNotEmpty;
  }

  @override
  Future<String?> accessToken() => _storage.read(key: _sessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _sessionKey, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _sessionKey);
}
