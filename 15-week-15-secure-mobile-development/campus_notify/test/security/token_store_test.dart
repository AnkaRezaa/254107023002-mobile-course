import 'package:campus_notify/core/security/secure_storage.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TokenStore menyimpan, membaca, dan menghapus token', () async {
    FlutterSecureStorage.setMockInitialValues({'ai_api_key': 'ai-key-1'});
    final store = TokenStore();

    await store.save(access: 'access-1', refresh: 'refresh-1');

    expect(await store.readAccess(), 'access-1');
    expect(await store.readRefresh(), 'refresh-1');
    expect(await store.hasSession(), isTrue);

    await store.clear();

    expect(await store.readAccess(), isNull);
    expect(await store.readRefresh(), isNull);
    expect(await store.hasSession(), isFalse);
    // Logout hanya menghapus sesi; API key AI bukan bagian dari sesi.
    expect(await secureStorage.read(key: 'ai_api_key'), 'ai-key-1');
  });

  test(
    'logout menghapus token dan mengubah state auth menjadi false',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final store = container.read(tokenStoreProvider);
      await store.save(access: 'access-1', refresh: 'refresh-1');
      await container.read(authStateProvider.future);

      expect(container.read(authStateProvider).value, isTrue);

      await container.read(authStateProvider.notifier).logout();

      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
      expect(container.read(authStateProvider).value, isFalse);
    },
  );
}
