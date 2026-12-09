import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../features/auth/presentation/providers/auth_providers.dart';
import 'config/app_config.dart';
import 'monitoring/telemetry_service.dart';
import 'network/api_client.dart';

final apiClientProvider = Provider<Dio>((ref) {
  final store = ref.watch(tokenStoreProvider);
  final auth = ref.watch(authRepositoryProvider);

  return buildApiClient(
    store,
    baseUrl: AppConfig.campusApiBaseUrl,
    refresh: (refreshToken) async {
      final result = await auth.refresh(refreshToken);
      return result.access;
    },
    onSessionExpired: () {
      ref.invalidate(authStateProvider);
    },
  );
});

final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  return FirebaseTelemetryService();
});
