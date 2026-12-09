import 'package:flutter/foundation.dart';

/// Konfigurasi aplikasi yang eksplisit dan dapat di-override saat build.
///
/// Nilai di sini BUKAN tempat menyimpan secret. API key AI tetap dibaca dari
/// secure storage milik OS dan tidak boleh dimasukkan ke `--dart-define`.
class AppConfig {
  const AppConfig._();

  /// Endpoint backend kampus. Wajib HTTPS di build release.
  static const String campusApiBaseUrl = String.fromEnvironment(
    'CAMPUS_API_BASE_URL',
    defaultValue: 'https://example-campus-api.test',
  );

  /// Base URL Gemini API (tanpa API key di URL).
  static const String aiApiBaseUrl = String.fromEnvironment(
    'AI_API_BASE_URL',
    defaultValue: 'https://generativelanguage.googleapis.com/v1beta',
  );

  static const String aiModel = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'models/gemini-3.8-flash',
  );

  /// Timeout jaringan agar aplikasi tidak menggantung tanpa batas.
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration aiRequestTimeout = Duration(seconds: 30);

  static bool get isRelease => kReleaseMode;
}
