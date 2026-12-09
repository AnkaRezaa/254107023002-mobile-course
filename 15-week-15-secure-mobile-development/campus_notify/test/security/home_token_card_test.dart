import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeFcmTokenNotifier extends FcmTokenNotifier {
  @override
  String? build() => 'abcdefghijklmnopqrstuvwxyz';
}

void main() {
  testWidgets('kartu token menyamarkan token dan tidak punya aksi salin', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [fcmTokenProvider.overrideWith(_FakeFcmTokenNotifier.new)],
        child: const MaterialApp(home: Scaffold(body: FcmTokenCard())),
      ),
    );
    await tester.pump();

    expect(find.text('abcdefghijklmnopqrstuvwxyz'), findsNothing);
    expect(find.textContaining('abcdefghijkl'), findsOneWidget);
    expect(find.byIcon(Icons.copy), findsNothing);
  });
}
