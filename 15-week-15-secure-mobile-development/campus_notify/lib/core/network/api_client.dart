import 'package:dio/dio.dart';

import '../../features/auth/data/datasources/token_store.dart';
import '../config/app_config.dart';

typedef TokenRefresher = Future<String?> Function(String refreshToken);

/// Interceptor autentikasi yang menangani refresh token sekali saja.
///
/// Alur:
/// 1. Setiap request membaca access token dari secure storage.
/// 2. Jika response 401, coba refresh token.
/// 3. Jika refresh berhasil, simpan access baru dan ulangi request sekali.
/// 4. Jika refresh gagal/kosong, hapus sesi dan beri tahu lapisan auth
///    agar router redirect ke halaman login.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.store,
    required this.refresh,
    this.onSessionExpired,
  });

  final TokenStore store;
  final TokenRefresher refresh;
  final void Function()? onSessionExpired;

  Dio? _dio;

  /// Dipasang oleh [buildApiClient] agar retry memakai adapter yang sama
  /// (termasuk fake adapter pada unit test).
  void attach(Dio dio) => _dio = dio;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final access = await store.readAccess();
    if (access != null && access.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $access';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    if (status != 401) {
      return handler.next(err);
    }

    final request = err.requestOptions;
    final alreadyRetried = request.extra['__auth_retried'] == true;

    if (alreadyRetried) {
      await _expireSession();
      return handler.next(err);
    }

    final refreshToken = await store.readRefresh();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireSession();
      return handler.next(err);
    }

    try {
      final renewed = await refresh(refreshToken);
      if (renewed == null || renewed.isEmpty) {
        await _expireSession();
        return handler.next(err);
      }

      await store.save(access: renewed, refresh: refreshToken);
      request.extra['__auth_retried'] = true;
      request.headers['Authorization'] = 'Bearer $renewed';

      final dio = _dio;
      if (dio == null) {
        await _expireSession();
        return handler.next(err);
      }

      final retried = await dio.fetch<dynamic>(request);
      return handler.resolve(retried);
    } catch (_) {
      // Jika retry sendiri mengembalikan 401, interceptor sudah menghapus sesi.
      if (request.extra['__auth_retried'] != true) {
        await _expireSession();
      }
      return handler.next(err);
    }
  }

  Future<void> _expireSession() async {
    await store.clear();
    onSessionExpired?.call();
  }
}

Dio buildApiClient(
  TokenStore store, {
  required TokenRefresher refresh,
  void Function()? onSessionExpired,
  String? baseUrl,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl ?? AppConfig.campusApiBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.receiveTimeout,
      headers: const {'Accept': 'application/json'},
    ),
  );

  final interceptor = AuthInterceptor(
    store: store,
    refresh: refresh,
    onSessionExpired: onSessionExpired,
  )..attach(dio);

  dio.interceptors.add(interceptor);
  return dio;
}
