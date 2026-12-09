import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/security/secure_storage.dart';

/// Penyimpanan token tunggal untuk seluruh aplikasi.
///
/// Token tidak pernah disimpan di SharedPreferences biasa, file, atau cache.
/// Di Android, `encryptedSharedPreferences` memakai Keystore; di iOS,
/// akses Keychain dibatasi ke perangkat ini dan hanya setelah unlock pertama.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? secureStorage;

  final FlutterSecureStorage _storage;
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  Future<void> save({required String access, required String refresh}) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  Future<String?> readAccess() => _storage.read(key: _accessKey);
  Future<String?> readRefresh() => _storage.read(key: _refreshKey);

  Future<bool> hasSession() async {
    final access = await readAccess();
    return access != null && access.isNotEmpty;
  }

  /// Hapus hanya kunci sesi. API key AI dan data non-sesi lain tidak boleh
  /// ikut terhapus hanya karena pengguna logout.
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}
