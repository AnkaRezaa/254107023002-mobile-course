import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tidak ada API key/password hardcoded di lib', () {
    final patterns = <RegExp>[
      RegExp(r'AIza[0-9A-Za-z\-_]{20,}'),
      RegExp(r'sk-[0-9A-Za-z]{16,}'),
      RegExp(r'BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY'),
      RegExp(r'''password\s*[:=]\s*['"][^'"]{4,}['"]''', caseSensitive: false),
    ];

    // File ini memang mendefinisikan regex untuk mendeteksi API key.
    final allowlist = {'lib/core/monitoring/telemetry_service.dart'};
    final violations = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;

      final path = entity.path.replaceAll('\\', '/');
      if (allowlist.contains(path)) continue;

      final content = entity.readAsStringSync();
      for (final pattern in patterns) {
        final match = pattern.firstMatch(content);
        if (match != null) {
          violations.add('$path: ${match.group(0)}');
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
