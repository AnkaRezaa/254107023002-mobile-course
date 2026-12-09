import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Satu konfigurasi secure storage untuk token dan API key.
///
/// Android: EncryptedSharedPreferences (key disimpan di Keystore).
/// iOS: Keychain, hanya dapat diakses setelah unlock pertama di perangkat ini.
const FlutterSecureStorage secureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(encryptedSharedPreferences: true),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);
