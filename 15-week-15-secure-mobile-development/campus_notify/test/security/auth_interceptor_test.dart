import 'dart:typed_data';

import 'package:campus_notify/core/network/api_client.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);

  final Future<ResponseBody> Function(RequestOptions options) onFetch;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls++;
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, String body) {
  return ResponseBody.fromString(
    body,
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    '401 dengan refresh sukses mengulang request dengan token baru',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'access_token': 'old-access',
        'refresh_token': 'refresh-1',
      });
      final store = TokenStore();
      final seenAuthorization = <String?>[];
      final adapter = _FakeAdapter((options) async {
        seenAuthorization.add(options.headers['Authorization'] as String?);
        if (seenAuthorization.length == 1) {
          return _json(401, '{"error":"expired"}');
        }
        return _json(200, '{"ok":true}');
      });

      final dio = buildApiClient(
        store,
        baseUrl: 'https://example.test',
        refresh: (refreshToken) async {
          expect(refreshToken, 'refresh-1');
          return 'new-access';
        },
      );
      dio.httpClientAdapter = adapter;

      final response = await dio.get<dynamic>('/protected');

      expect(response.statusCode, 200);
      expect(adapter.calls, 2);
      expect(seenAuthorization.first, 'Bearer old-access');
      expect(seenAuthorization.last, 'Bearer new-access');
      expect(await store.readAccess(), 'new-access');
    },
  );

  test(
    '401 dengan refresh gagal menghapus sesi dan memanggil callback',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'access_token': 'old-access',
        'refresh_token': 'refresh-1',
      });
      final store = TokenStore();
      var expiredCount = 0;
      final adapter = _FakeAdapter(
        (options) async => _json(401, '{"error":"expired"}'),
      );

      final dio = buildApiClient(
        store,
        baseUrl: 'https://example.test',
        refresh: (refreshToken) async => null,
        onSessionExpired: () => expiredCount++,
      );
      dio.httpClientAdapter = adapter;

      await expectLater(
        dio.get<dynamic>('/protected'),
        throwsA(isA<DioException>()),
      );

      expect(expiredCount, 1);
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
    },
  );

  test('401 tanpa refresh token langsung mengakhiri sesi', () async {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'old-access'});
    final store = TokenStore();
    var expiredCount = 0;
    final adapter = _FakeAdapter(
      (options) async => _json(401, '{"error":"expired"}'),
    );

    final dio = buildApiClient(
      store,
      baseUrl: 'https://example.test',
      refresh: (refreshToken) async => 'new-access',
      onSessionExpired: () => expiredCount++,
    );
    dio.httpClientAdapter = adapter;

    await expectLater(
      dio.get<dynamic>('/protected'),
      throwsA(isA<DioException>()),
    );

    expect(expiredCount, 1);
    expect(adapter.calls, 1);
    expect(await store.readAccess(), isNull);
  });

  test('retry hanya sekali meski response tetap 401', () async {
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'old-access',
      'refresh_token': 'refresh-1',
    });
    final store = TokenStore();
    var expiredCount = 0;
    final adapter = _FakeAdapter(
      (options) async => _json(401, '{"error":"still-expired"}'),
    );

    final dio = buildApiClient(
      store,
      baseUrl: 'https://example.test',
      refresh: (refreshToken) async => 'new-access',
      onSessionExpired: () => expiredCount++,
    );
    dio.httpClientAdapter = adapter;

    await expectLater(
      dio.get<dynamic>('/protected'),
      throwsA(isA<DioException>()),
    );

    expect(adapter.calls, 2);
    expect(expiredCount, 1);
    expect(await store.readAccess(), isNull);
  });
}
