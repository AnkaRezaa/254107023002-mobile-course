# Verification Report — Week 15

Dokumen ini mencatat perintah verifikasi yang benar-benar dijalankan, hasilnya, dan
keterbatasan lingkungan. Log mentah tersimpan di [`evidence/`](evidence/).

## 1. Lingkungan

| Komponen | Nilai |
|---|---|
| OS | Windows 10.0.26100.9457 |
| Flutter | 3.47.5 (stable, revision `6a19cca564`) |
| Dart | 3.13.4 |
| Android SDK | `C:\Android\sdk` (API 36, build-tools 36.0.0) |
| Perangkat Android terdeteksi | **Ya** — Redmi 2201117TY, Android 11 (API 30), serial `bafef203` |
| `adb` di PATH | Tidak; binary berada di `C:\Android\sdk\platform-tools\adb.exe` |
| Keystore produksi | **Tidak ditemukan**; hanya `C:\Users\Pongo\.android\debug.keystore` |

Log lingkungan: [`evidence/environment.txt`](evidence/environment.txt) (log awal sebelum
perangkat terhubung; informasi perangkat terbaru ada di `evidence/device-info.txt`).

## 2. Hasil pemeriksaan otomatis

### 2.1 Format

```powershell
dart format --output=none --set-exit-if-changed lib test tool
```

```text
Formatted 57 files (0 changed) in 0.26 seconds.
```

**Hasil**: lulus. Log: [`evidence/dart-format.txt`](evidence/dart-format.txt).

### 2.2 Analisis statis

```powershell
dart analyze
```

```text
Analyzing campus_notify...
No issues found!
```

**Hasil**: lulus. Log: [`evidence/dart-analyze.txt`](evidence/dart-analyze.txt).

> Catatan: `flutter analyze --fatal-infos` pernah menggantung pada mesin Windows ini
> (masalah yang sama tercatat pada Week 14). Verifikasi statis dilakukan dengan
> `dart analyze`; CI tetap dapat menjalankan `flutter analyze` di runner Linux.

### 2.3 Unit dan widget test

```powershell
flutter test --no-pub
```

```text
00:06 +66: All tests passed!
```

**Hasil**: **66 test lulus** — 45 test baseline + 21 test keamanan baru. Log:
[`evidence/flutter-test.txt`](evidence/flutter-test.txt).

Rincian test keamanan:

| Berkas | Jumlah test | Fokus |
|---|---|---|
| `test/security/token_store_test.dart` | 2 | simpan/baca/hapus token, logout |
| `test/security/logout_redirect_test.dart` | 1 | logout → redirect ke login |
| `test/security/auth_interceptor_test.dart` | 4 | 401 + refresh, gagal, tanpa refresh, retry sekali |
| `test/security/log_sanitizer_test.dart` | 3 | header/query key, parameter sensitif, `safeLog` |
| `test/security/ai_service_test.dart` | 3 | header key, error tanpa key, key kosong |
| `test/security/home_token_card_test.dart` | 1 | token tersamar, tanpa tombol salin |
| `test/security/android_config_test.dart` | 4 | manifest, network config, signing/minify, `FLAG_SECURE` |
| `test/security/auth_negative_test.dart` | 2 | input invalid, token tanpa PII |
| `test/security/secret_scan_test.dart` | 1 | tidak ada secret hardcoded di `lib/` |

### 2.4 Secret scan

```powershell
dart run tool/secret_scan.dart
```

```text
Secret scan: OK (tidak ada indikasi secret hardcoded).
```

**Hasil**: lulus. Log: [`evidence/secret-scan.txt`](evidence/secret-scan.txt).
Pemindai memeriksa `lib/`, `android/app/src`, `android/app`, dan `ios/Runner` dengan
pola Google API key, OpenAI-style key, private key, password, dan API key hardcoded.
`google-services.json` dikecualikan karena berisi konfigurasi klien Firebase, bukan
service-account secret.

### 2.5 Review dependensi

```powershell
flutter pub outdated --no-dev-dependencies
flutter pub deps --style=compact
```

Temuan:

- 26 dependensi terkunci pada versi lama (upgradable).
- 29 dependensi dibatasi ke versi lebih lama daripada yang tersedia.
- `flutter_secure_storage_macos` dan `js` ditandai **discontinued**.
- `jni_flutter 1.0.4` ditandai **retracted** (transitif via `path_provider_android`).
- `record` memakai `dependency_overrides: record_platform_interface 1.1.0`.

**Keputusan**: tidak di-upgrade pada minggu ini karena migrasi `flutter_secure_storage`
9 → 11 dan `record` 5 → 6 berpotensi mengubah API dan membutuhkan regresi perangkat.
Dicatat sebagai SEC-015 dan R-03.

## 3. Build release

```powershell
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

**Hasil**: **berhasil** — `√ Built build\app\outputs\flutter-apk\app-release.apk
(50.1MB)` setelah Gradle `assembleRelease` (±335 detik pada build ulang dengan cache;
build pertama ±754 detik). Build ulang dilakukan setelah perubahan terakhir pada
`TokenStore` agar artefak benar-benar mencerminkan kode final. Log:
[`evidence/build-release.txt`](evidence/build-release.txt).

Peringatan yang muncul dan penilaiannya:

| Peringatan | Penilaian |
|---|---|
| Plugin `firebase_analytics`, `firebase_core`, `firebase_crashlytics`, `record_android` masih memakai KGP | Peringatan kompatibilitas Flutter; build tetap berhasil, perlu upgrade plugin saat tersedia |
| SDK XML versi 4 lebih baru dari yang dipahami tool | Peringatan tooling; build tetap berhasil |
| ELF memuat DWARF yang tidak di-obfuscate | Gunakan `--strip` pada rilis berikutnya |
| `source/target 8` obsolete | Berasal dari dependensi; bukan kegagalan build |

Verifikasi isi APK:

```powershell
aapt2 dump xmltree --file AndroidManifest.xml build\app\outputs\flutter-apk\app-release.apk |
  Select-String "allowBackup|usesCleartextTraffic|networkSecurityConfig|dataExtractionRules"
apksigner verify --print-certs build\app\outputs\flutter-apk\app-release.apk
```

Hasil:

```text
android:allowBackup=false
android:usesCleartextTraffic=false
android:networkSecurityConfig=@0x7f100002
android:dataExtractionRules=@0x7f100000
Signer #1 certificate DN: C=US, O=Android, CN=Android Debug
```

Log lengkap: [`evidence/apk-inspection.txt`](evidence/apk-inspection.txt).

> **Catatan signing**: karena tidak ada `android/key.properties`, Gradle memakai debug
> signing sebagai fallback — terbukti dari sertifikat `CN=Android Debug`. APK yang
> dihasilkan **bukan artefak distribusi** dan tidak boleh diunggah ke Play Store/App
> Distribution publik. Exit code PowerShell tercatat `1` karena peringatan Gradle ditulis
> ke stderr, tetapi artefak APK benar-benar terbentuk dan lolos verifikasi manifest.

## 4. Verifikasi perbaikan per temuan

| Temuan | Verifikasi otomatis | Status |
|---|---|---|
| SEC-001 secure storage | `token_store_test`, `dart analyze` | Lulus |
| SEC-002 logout/router | `logout_redirect_test` | Lulus |
| SEC-003 API key header | `ai_service_test`, `log_sanitizer_test` | Lulus |
| SEC-004 log FCM | `log_sanitizer_test`, pencarian `debugPrint` | Lulus |
| SEC-005 clipboard | `home_token_card_test` | Lulus |
| SEC-006 backup | `android_config_test` | Lulus |
| SEC-007 cleartext | `android_config_test` | Lulus |
| SEC-008 signing | `android_config_test` + pemeriksaan keystore | Kode lulus; material produksi tidak ada |
| SEC-009 R8/minify | `android_config_test` + build | Kode lulus |
| SEC-010 `FLAG_SECURE` | `android_config_test` + uji perangkat release | Lulus (kode + perangkat) |
| SEC-011 error AI | `ai_service_test` | Lulus |
| SEC-012 token mock | `auth_negative_test` | Lulus |
| SEC-013 handler ganda | `dart analyze`, review kode | Lulus |
| SEC-014 test/secret scan | `flutter test`, `secret_scan` | Lulus |
| SEC-015 dependensi | `flutter pub outdated` | Terdokumentasi, diterima |

### 4.1 Verifikasi dinamis pada perangkat

Dijalankan pada 9 Desember 2026 pada Redmi 2201117TY (Android 11/API 30). Log mentah:
[`evidence/device-info.txt`](evidence/device-info.txt),
[`evidence/flag-secure.txt`](evidence/flag-secure.txt), dan
[`evidence/logcat-redaction.txt`](evidence/logcat-redaction.txt). Screenshot tersamarkan:
[`../screenshots/`](../screenshots/).

| Verifikasi | Perintah | Hasil | Bukti |
|---|---|---|---|
| Secure storage | `adb shell run-as com.example.campus_notify cat shared_prefs/FlutterSecureStorage.xml` | Nilai hanya ciphertext `__androidx_security_crypto_encrypted_prefs_value__`; `Select-String "mock-access|mock-refresh"` tidak menemukan apa pun | `screenshots/04-secure-storage.png` |
| `logcat` saat aplikasi dibuka | `adb logcat -c`, force-stop, launch, `adb logcat -d` | 1.331 baris; 41 hanya menyebut nama paket; 0 baris memuat pola token/payload | `evidence/logcat-redaction.txt` |
| `FLAG_SECURE` build release | `adb shell dumpsys window windows`, `adb shell screencap` | `run-as: package not debuggable`; flag `SECURE` aktif; PNG hasil screencap hitam penuh 15.580 byte | `screenshots/06-flag-secure.png`, `evidence/flag-secure.txt` |
| Manifest APK release | `aapt2 dump xmltree --file AndroidManifest.xml app-release.apk` | `allowBackup=false`, `usesCleartextTraffic=false`, `networkSecurityConfig`, `dataExtractionRules` | `screenshots/05-manifest-hardening.png` |
| Logout | Tekan ikon logout pada aplikasi | Kembali ke halaman login; token dihapus | `screenshots/03-logout-redirect.png` |

Catatan: build release dipasang lewat `adb push` + `pm install` karena MIUI menolak
`adb install` biasa dengan `INSTALL_FAILED_USER_RESTRICTED`. `run-as` gagal pada build
release — itu memang hasil yang diharapkan dan menjadi bukti bahwa yang diuji bukan
build debug.

## 5. Verifikasi yang belum dilakukan

| Verifikasi | Alasan | Rencana |
|---|---|---|
| Push FCM nyata dan redaksi payload masuk | Tidak ada pengirim/server notifikasi pada lingkungan ini | Uji setelah ada pengirim FCM; periksa `logcat` saat payload diterima |
| Build release dengan keystore produksi | Tidak ada keystore/`key.properties` | Buat keystore di mesin aman, isi secret CI |
| Certificate pinning | Tidak ada CA/sertifikat backend nyata | Aktifkan setelah backend tersedia (R-01) |
| Otorisasi server/IDOR/rate limit | Backend masih mock | Uji saat integrasi backend (R-04) |

## 6. Kesimpulan

Perbaikan keamanan yang dapat diverifikasi secara lokal **lulus**: format, analisis
statis, 66 test (termasuk 21 test keamanan), dan secret scan. Verifikasi dinamis pada
perangkat fisik juga lulus untuk secure storage, `logcat` saat pembukaan aplikasi, dan
`FLAG_SECURE`. Verifikasi yang masih membutuhkan keystore produksi, pengirim FCM nyata,
backend nyata, atau sertifikat nyata dicatat sebagai risiko residual — bukan diklaim
berhasil.