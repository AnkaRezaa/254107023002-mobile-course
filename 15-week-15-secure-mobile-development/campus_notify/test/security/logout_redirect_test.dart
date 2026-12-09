import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Aplikasi minimal yang hanya memakai router produksi, tanpa inisialisasi
/// Firebase/push notification yang tidak relevan untuk pengujian ini.
class _RouterApp extends ConsumerWidget {
  const _RouterApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(routerConfig: ref.watch(routerProvider));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('logout menghapus sesi dan mengarahkan kembali ke login', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'access-1',
      'refresh_token': 'refresh-1',
    });

    await tester.pumpWidget(const ProviderScope(child: _RouterApp()));
    await tester.pumpAndSettle();

    // Sesi awal valid: router menampilkan halaman home.
    expect(find.text('Campus Notify - Home'), findsOneWidget);

    await tester.tap(find.byTooltip('Logout'));
    await tester.pumpAndSettle();

    // Token dihapus dan router mengikuti perubahan state auth yang sama.
    expect(find.text('Campus Notify - Login'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    expect(await container.read(tokenStoreProvider).readAccess(), isNull);
    expect(container.read(authStateProvider).value, isFalse);
  });
}
