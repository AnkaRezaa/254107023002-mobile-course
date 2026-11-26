import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_notify/core/monitoring/telemetry_service.dart';
import 'package:campus_notify/core/providers.dart';
import 'package:campus_notify/pages/home_page.dart';

class RecordedEvent {
  RecordedEvent(this.name, this.parameters);

  final String name;
  final Map<String, Object> parameters;
}

class RecordedNonFatal {
  RecordedNonFatal(this.error, this.reason);

  final Object error;
  final String? reason;
}

class FakeTelemetryService implements TelemetryService {
  final List<RecordedEvent> events = [];
  final List<RecordedNonFatal> nonFatalErrors = [];
  final List<Object> fatalErrors = [];
  int testCrashCount = 0;

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    events.add(
      RecordedEvent(name, LogSanitizer.sanitizeParameters(parameters)),
    );
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {
    nonFatalErrors.add(
      RecordedNonFatal(
        error,
        reason == null ? null : LogSanitizer.sanitize(reason),
      ),
    );
  }

  @override
  Future<void> recordFatalError(Object error, StackTrace stack) async {
    fatalErrors.add(error);
  }

  @override
  void triggerTestCrash() {
    testCrashCount++;
  }
}

void main() {
  group('LogSanitizer', () {
    test(
      'menyamarkan email, token Bearer, JWT, API key, query URL, dan ID',
      () {
        const rawLog =
            'Gagal GET https://api.kampus.id/v1/user?token=abc123 '
            'oleh user_id=254107023002 email rezawalker02@gmail.com '
            'header Authorization: Bearer rahasiaToken123 '
            'jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.signaturePart '
            'key AIzaSyAvzHfwO4KyBoqWNbg6ki12345';

        final sanitized = LogSanitizer.sanitize(rawLog);

        expect(
          sanitized,
          contains('https://api.kampus.id/v1/user?[REDACTED_QUERY]'),
        );
        expect(sanitized, contains('user_id=[REDACTED_ID]'));
        expect(sanitized, contains('[REDACTED_EMAIL]'));
        expect(sanitized, contains('Bearer [REDACTED_TOKEN]'));
        expect(sanitized, contains('[REDACTED_JWT]'));
        expect(sanitized, contains('[REDACTED_API_KEY]'));
        expect(sanitized, isNot(contains('rezawalker02@gmail.com')));
        expect(sanitized, isNot(contains('rahasiaToken123')));
        expect(sanitized, isNot(contains('254107023002')));
      },
    );

    test('menyaring key sensitif pada parameter Analytics', () {
      final safe = LogSanitizer.sanitizeParameters({
        'screen_name': 'home',
        'email': 'mahasiswa@polinema.ac.id',
        'fcm_token': 'fcm-secret-999',
        'note': 'dikirim dari rezawalker02@gmail.com',
      });

      expect(safe['screen_name'], 'home');
      expect(safe['email'], '[REDACTED]');
      expect(safe['fcm_token'], '[REDACTED]');
      expect(safe['note'], 'dikirim dari [REDACTED_EMAIL]');
    });
  });

  group('BetaMonitoringCard Widget & Telemetry Tests', () {
    testWidgets(
      'mengirim event beta_feedback_sent tanpa PII saat tombol ditekan',
      (tester) async {
        final fakeTelemetry = FakeTelemetryService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              telemetryServiceProvider.overrideWithValue(fakeTelemetry),
            ],
            child: const MaterialApp(home: HomePage()),
          ),
        );

        final button = find.byKey(const Key('beta-feedback-button'));
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(fakeTelemetry.events, hasLength(1));
        expect(fakeTelemetry.events.first.name, 'beta_feedback_sent');
        expect(fakeTelemetry.events.first.parameters, {'screen_name': 'home'});
        expect(
          find.text('Event beta_feedback_sent tercatat di Analytics.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('merekam error non-fatal sintetis ke Crashlytics', (
      tester,
    ) async {
      final fakeTelemetry = FakeTelemetryService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            telemetryServiceProvider.overrideWithValue(fakeTelemetry),
          ],
          child: const MaterialApp(home: HomePage()),
        ),
      );

      final button = find.byKey(const Key('non-fatal-error-button'));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(fakeTelemetry.nonFatalErrors, hasLength(1));
      expect(fakeTelemetry.nonFatalErrors.first.error, isA<StateError>());
      expect(
        fakeTelemetry.nonFatalErrors.first.reason,
        'Verifikasi Crashlytics non-fatal dari layar home',
      );
      expect(
        find.text('Error non-fatal uji dikirim ke Crashlytics.'),
        findsOneWidget,
      );
    });
  });
}
