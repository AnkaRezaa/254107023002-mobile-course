import 'package:flutter/foundation.dart';

import 'telemetry_service.dart';

/// Logger aman untuk data sensitif.
///
/// - Hanya aktif pada build debug.
/// - Semua pesan dilewatkan ke [LogSanitizer] sebelum dicetak.
/// - Jangan pernah mengirim token, API key, payload notifikasi, atau PII
///   langsung ke fungsi ini tanpa sanitasi.
void safeLog(String tag, Object? message) {
  if (!kDebugMode) return;
  final text = message == null ? 'null' : message.toString();
  debugPrint('$tag ${LogSanitizer.sanitize(text)}');
}
