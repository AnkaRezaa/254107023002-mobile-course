import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// Utilitas untuk menyamarkan data sensitif dari log dan parameter telemetry
/// sebelum dikirim ke layanan monitoring atau dianalisis oleh AI.
class LogSanitizer {
  static final RegExp _emailRegex = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwtRegex = RegExp(
    r'eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
  );
  static final RegExp _apiKeyRegex = RegExp(
    r'\b(AIza[0-9A-Za-z\-_]{20,}|sk-[0-9A-Za-z]{16,})\b',
  );
  static final RegExp _apiKeyHeaderRegex = RegExp(
    r'(x-goog-api-key\s*[:=]\s*)[^\s,;]+',
    caseSensitive: false,
  );
  static final RegExp _privateUrlQueryRegex = RegExp(
    r'(https?://[^\s?]+)\?[^\s]+',
  );
  static final RegExp _userIdRegex = RegExp(
    r'\b(user_id|uid|nim|nik)\s*[:=]\s*[^\s,;]+',
    caseSensitive: false,
  );

  static const Set<String> _sensitiveKeys = {
    'email',
    'token',
    'access_token',
    'refresh_token',
    'id_token',
    'fcm_token',
    'password',
    'secret',
    'api_key',
    'key',
    'authorization',
    'cookie',
    'session',
    'x-goog-api-key',
    'user_id',
    'uid',
    'nim',
    'nik',
  };

  /// Menyamarkan kredensial, email, token, query URL, dan ID pengguna dari teks log.
  static String sanitize(String input) {
    var result = input;
    result = result.replaceAll(_bearerRegex, 'Bearer [REDACTED_TOKEN]');
    result = result.replaceAll(_jwtRegex, '[REDACTED_JWT]');
    result = result.replaceAll(_apiKeyRegex, '[REDACTED_API_KEY]');
    result = result.replaceAllMapped(
      _apiKeyHeaderRegex,
      (match) => '${match.group(1)}[REDACTED_API_KEY]',
    );
    result = result.replaceAll(_emailRegex, '[REDACTED_EMAIL]');
    result = result.replaceAllMapped(
      _privateUrlQueryRegex,
      (match) => '${match.group(1)}?[REDACTED_QUERY]',
    );
    result = result.replaceAllMapped(
      _userIdRegex,
      (match) => '${match.group(1)}=[REDACTED_ID]',
    );
    return result;
  }

  /// Menyaring parameter Analytics agar tidak memuat nilai sensitif/PII.
  static Map<String, Object> sanitizeParameters(
    Map<String, Object> parameters,
  ) {
    final sanitized = <String, Object>{};
    for (final entry in parameters.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (_sensitiveKeys.contains(lowerKey)) {
        sanitized[entry.key] = '[REDACTED]';
      } else if (entry.value is String) {
        sanitized[entry.key] = sanitize(entry.value as String);
      } else {
        sanitized[entry.key] = entry.value;
      }
    }
    return sanitized;
  }
}

/// Kontrak layanan telemetry agar modul UI mudah diuji dengan fake implementation.
abstract interface class TelemetryService {
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  });

  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  });

  Future<void> recordFatalError(Object error, StackTrace stack);

  void triggerTestCrash();
}

/// Implementasi produksi menggunakan Firebase Analytics dan Firebase Crashlytics.
class FirebaseTelemetryService implements TelemetryService {
  FirebaseTelemetryService({
    FirebaseAnalytics? analytics,
    FirebaseCrashlytics? crashlytics,
  }) : _analytics = analytics ?? FirebaseAnalytics.instance,
       _crashlytics = crashlytics ?? FirebaseCrashlytics.instance;

  final FirebaseAnalytics _analytics;
  final FirebaseCrashlytics _crashlytics;

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) {
    final safeParameters = LogSanitizer.sanitizeParameters(parameters);
    return _analytics.logEvent(name: name, parameters: safeParameters);
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) {
    final safeReason = reason == null ? null : LogSanitizer.sanitize(reason);
    return _crashlytics.recordError(
      error,
      stack,
      reason: safeReason,
      fatal: false,
    );
  }

  @override
  Future<void> recordFatalError(Object error, StackTrace stack) {
    return _crashlytics.recordError(error, stack, fatal: true);
  }

  @override
  void triggerTestCrash() {
    _crashlytics.crash();
  }
}
