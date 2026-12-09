import 'package:campus_notify/core/monitoring/safe_log.dart';
import 'package:campus_notify/core/monitoring/telemetry_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LogSanitizer menyamarkan header x-goog-api-key dan query key', () {
    const input =
        'POST https://generativelanguage.googleapis.com/v1beta/models/x:generateContent?key=AIzaSECRET12345678901234567890 '
        'x-goog-api-key: AIzaSECRET12345678901234567890';

    final output = LogSanitizer.sanitize(input);

    expect(output, isNot(contains('AIzaSECRET')));
    expect(output, contains('[REDACTED'));
  });

  test('sanitizeParameters menyaring token dan key sensitif', () {
    final result = LogSanitizer.sanitizeParameters({
      'access_token': 'access-1',
      'refresh_token': 'refresh-1',
      'fcm_token': 'fcm-1',
      'x-goog-api-key': 'key-1',
      'screen_name': 'home',
    });

    expect(result['access_token'], '[REDACTED]');
    expect(result['refresh_token'], '[REDACTED]');
    expect(result['fcm_token'], '[REDACTED]');
    expect(result['x-goog-api-key'], '[REDACTED]');
    expect(result['screen_name'], 'home');
  });

  test('safeLog tidak mencetak token mentah', () {
    final logs = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) logs.add(message);
    };
    addTearDown(() => debugPrint = originalDebugPrint);

    safeLog('[test]', 'Authorization: Bearer rahasiaToken123');

    final joined = logs.join('\n');
    expect(joined, isNot(contains('rahasiaToken123')));
    expect(joined, contains('[REDACTED_TOKEN]'));
  });
}
