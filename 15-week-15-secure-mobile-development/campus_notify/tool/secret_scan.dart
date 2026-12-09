import 'dart:io';

/// Pemindai secret sederhana untuk CI dan verifikasi lokal.
///
/// Fokus pada file yang dikirim ke aplikasi: kode Dart, konfigurasi Android,
/// dan iOS. `google-services.json` dikecualikan karena berisi konfigurasi
/// klien Firebase, bukan secret server.
void main() {
  final findings = <String>[];
  final files = <File>[];

  for (final dir in ['lib', 'android/app/src', 'android/app', 'ios/Runner']) {
    final directory = Directory(dir);
    if (!directory.existsSync()) continue;
    files.addAll(directory.listSync(recursive: true).whereType<File>());
  }

  final allowlist = <String>{
    'lib/core/monitoring/telemetry_service.dart',
    'tool/secret_scan.dart',
    'android/app/google-services.json',
    'android/key.properties.example',
  };

  final patterns = <String, RegExp>{
    'Google API key': RegExp(r'AIza[0-9A-Za-z\-_]{20,}'),
    'OpenAI-style key': RegExp(r'sk-[0-9A-Za-z]{16,}'),
    'Private key': RegExp(r'BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY'),
    'Hardcoded password': RegExp(
      r'''password\s*[:=]\s*['"][^'"]{4,}['"]''',
      caseSensitive: false,
    ),
    'Hardcoded API key': RegExp(
      r'''api[_-]?key\s*[:=]\s*['"][^'"]{8,}['"]''',
      caseSensitive: false,
    ),
  };

  for (final file in files) {
    final normalized = file.path.replaceAll('\\', '/');
    if (allowlist.contains(normalized)) continue;
    if (!_isText(normalized)) continue;

    final content = file.readAsStringSync();
    for (final entry in patterns.entries) {
      final match = entry.value.firstMatch(content);
      if (match != null) {
        findings.add(
          '$normalized: ${entry.key} -> ${_redact(match.group(0)!)}',
        );
      }
    }
  }

  if (findings.isEmpty) {
    stdout.writeln('Secret scan: OK (tidak ada indikasi secret hardcoded).');
    exitCode = 0;
    return;
  }

  stderr.writeln('Secret scan: DITEMUKAN ${findings.length} indikasi.');
  for (final finding in findings) {
    stderr.writeln(' - $finding');
  }
  exitCode = 1;
}

bool _isText(String path) {
  const extensions = [
    '.dart',
    '.kt',
    '.kts',
    '.xml',
    '.plist',
    '.yaml',
    '.yml',
    '.json',
    '.gradle',
    '.properties',
  ];
  return extensions.any(path.endsWith);
}

String _redact(String value) {
  if (value.length <= 8) return '***';
  return '${value.substring(0, 4)}***${value.substring(value.length - 2)}';
}
