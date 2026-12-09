# Security Review — campus_notify (Week 15)

- **Aplikasi**: `campus_notify` versi `1.4.0+14`
- **Baseline yang ditinjau**: commit `38cac12` (`week 15: Menyiapkan baseline aplikasi campus_notify`)
- **Tanggal review**: 9 Desember 2026
- **Metode**: review statis kode/konfigurasi, pencarian pola sensitif, uji unit/widget
  negatif, dan pemeriksaan artefak build. Pengujian dinamis perangkat dijelaskan
  terpisah pada [`../screenshots/README.md`](../screenshots/README.md).
- **Batas etika**: hanya aplikasi sendiri, data uji, tanpa kredensial produksi.

## 1. Ringkasan eksekutif

Review menemukan **15 temuan** pada kategori OWASP Mobile Top 10 (2024). Sebanyak
**13 temuan telah diperbaiki di kode/konfigurasi dan diverifikasi otomatis**, **1 temuan
diperbaiki sebagian** karena keystore produksi tidak tersedia, dan **1 temuan diterima
sebagai risiko residual** karena perbaikan dependensi memerlukan migrasi terpisah.

| Status | Jumlah | ID |
|---|---|---|
| Diperbaiki + terverifikasi | 13 | SEC-001, 002, 003, 004, 005, 006, 007, 009, 010, 011, 012, 013, 014 |
| Mitigasi siap, menunggu material produksi | 1 | SEC-008 |
| Diterima (accepted risk) | 1 | SEC-015 |

Perbaikan berprioritas tinggi: API key AI tidak lagi berada di URL (SEC-003), token
memakai secure storage dengan opsi platform eksplisit (SEC-001), autentikasi/logout
disatukan sehingga router benar-benar kembali ke login (SEC-002), dan konfigurasi
Android menolak backup serta cleartext (SEC-006, SEC-007).

## 2. Lingkup dan metode

### 2.1 Inventaris yang diperiksa

| Area | Berkas/konfigurasi |
|---|---|
| Penyimpanan | `lib/core/security/secure_storage.dart`, `lib/features/auth/data/datasources/token_store.dart`, `lib/ai/ai_service.dart`, `lib/features/chat/` |
| Autentikasi | `lib/features/auth/`, `lib/core/network/api_client.dart`, `lib/main.dart`, `lib/pages/home_page.dart` |
| Logging | `lib/core/monitoring/telemetry_service.dart`, `lib/core/monitoring/safe_log.dart`, `lib/messaging/push_service.dart` |
| Android | `android/app/src/main/AndroidManifest.xml`, `android/app/build.gradle.kts`, `MainActivity.kt`, `res/xml/` |
| iOS | `ios/Runner/Info.plist` |
| Supply chain | `pubspec.yaml`, `pubspec.lock`, `flutter pub outdated`, `flutter pub deps` |
| Pengujian | `test/`, `tool/secret_scan.dart` |

### 2.2 Endpoint dan data yang dikirim

| Tujuan | Data | Protokol |
|---|---|---|
| Backend kampus (mock) | Token akses, token FCM | HTTPS (`https://example-campus-api.test`) |
| Gemini API | Prompt, gambar/audio (opsional), API key di header | HTTPS |
| Firebase Messaging | Token perangkat | SDK Firebase |
| Crashlytics/Analytics | Pesan error tersanitasi, event non-sensitif | SDK Firebase |

### 2.3 Permission Android

`INTERNET` dan `POST_NOTIFICATIONS` sesuai kebutuhan fitur; tidak ada permission
berlebihan yang ditambahkan pada review ini.

### 2.4 Perintah yang dijalankan

```bash
dart format --output=none --set-exit-if-changed lib test tool
dart analyze
flutter test --no-pub
dart run tool/secret_scan.dart
flutter pub outdated --no-dev-dependencies
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

Hasil lengkap tersedia di [`evidence/`](evidence/).

## 3. Ringkasan temuan

| ID | Temuan | Kategori OWASP | Severity | Status |
|---|---|---|---|---|
| SEC-001 | Opsi secure storage default dan duplikasi kelas `TokenStore` | M1, M9 | Tinggi | Diperbaiki |
| SEC-002 | Dua stack auth terpisah menyebabkan logout tidak sinkron dengan router | M3, M8 | Tinggi | Diperbaiki |
| SEC-003 | API key Gemini dikirim melalui query string `?key=` | M1, M5 | Kritis | Diperbaiki |
| SEC-004 | Payload dan judul notifikasi FCM dicetak mentah ke log | M6, M9 | Sedang | Diperbaiki |
| SEC-005 | Token FCM lengkap ditampilkan dan disalin ke clipboard | M1, M6 | Sedang | Diperbaiki |
| SEC-006 | `allowBackup` tidak dinonaktifkan dan tidak ada aturan ekstraksi data | M8, M9 | Tinggi | Diperbaiki |
| SEC-007 | Tidak ada network security config; cleartext tidak ditolak eksplisit | M5 | Tinggi | Diperbaiki |
| SEC-008 | Build release ditandatangani dengan debug key | M7, M8 | Tinggi | Sebagian |
| SEC-009 | Release tanpa minify/shrink dan aturan R8 | M7 | Sedang | Diperbaiki |
| SEC-010 | Tidak ada `FLAG_SECURE` pada layar sensitif | M6 | Sedang | Diperbaiki |
| SEC-011 | Error AI mentah dilempar tanpa timeout dan sanitasi | M4, M6 | Tinggi | Diperbaiki |
| SEC-012 | Token mock memuat email dan nilai yang mudah ditebak | M1, M3 | Tinggi | Diperbaiki |
| SEC-013 | Registrasi error handler Crashlytics ganda | M8 | Rendah | Diperbaiki |
| SEC-014 | Tidak ada uji negatif/keamanan dan secret scanning | M2, M8 | Sedang | Diperbaiki |
| SEC-015 | Dependensi usang, discontinued, dan versi retracted | M2 | Sedang | Diterima |

## 4. Temuan detail

### SEC-001 — Opsi secure storage default dan duplikasi `TokenStore`

- **Kategori**: M1 Improper Credential Usage, M9 Insecure Data Storage.
- **Bukti sebelum**:
  - `lib/data/token_store.dart:5` dan
    `lib/features/auth/data/datasources/token_store.dart:5` sama-sama memakai
    `const FlutterSecureStorage()` tanpa `AndroidOptions`/`IOSOptions`.
  - Dua kelas `TokenStore` memakai key yang sama (`access_token`, `refresh_token`),
    sehingga instance berbeda dapat saling menimpa tanpa satu sumber kebenaran.
  - `lib/ai/ai_service.dart:19`, `lib/features/chat/chat_screen.dart:50`, dan
    `lib/features/chat/providers/chat_providers.dart:77` juga membuat
    `FlutterSecureStorage()` default.
- **Dampak**: perilaku enkripsi bergantung pada default plugin; pada perangkat lama atau
  konfigurasi tertentu, proteksi Keystore/Keychain tidak optimum. Duplikasi menyulitkan
  audit dan berpotensi menimbulkan bug sesi.
- **Kemungkinan**: Sedang. **Severity**: Tinggi.
- **Mitigasi**:
  - Menambahkan satu konfigurasi terpusat `lib/core/security/secure_storage.dart`:
    `AndroidOptions(encryptedSharedPreferences: true)` dan
    `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`.
  - `TokenStore`, `AiService`, dan fitur chat memakai konfigurasi yang sama.
  - Menghapus `lib/data/token_store.dart` beserta stack `lib/data/` dan
    `lib/providers/auth_provider.dart` yang duplikat.
- **Bukti sesudah**: `lib/core/security/secure_storage.dart:5-13`,
  `lib/features/auth/data/datasources/token_store.dart:12`.
- **Verifikasi**: `test/security/token_store_test.dart` (simpan/baca/hapus),
  `dart analyze` tanpa isu.
- **Status**: **Diperbaiki**.

### SEC-002 — Dua stack auth menyebabkan logout tidak sinkron

- **Kategori**: M3 Insecure Authentication/Authorization, M8 Security Misconfiguration.
- **Bukti sebelum**:
  - `lib/pages/home_page.dart:8` mengimpor `../providers/auth_provider.dart` (stack lama).
  - Router di `lib/main.dart:9` memakai `features/auth/presentation/providers/auth_providers.dart`
    (stack baru).
  - `lib/providers/auth_provider.dart:8` dan `lib/core/providers.dart` membuat
    `tokenStoreProvider`/`apiClientProvider` sendiri, berbeda dari stack fitur.
  - Tombol logout memanggil notifier lama (`lib/pages/home_page.dart:13`), sedangkan
    router mendengarkan provider baru. Token terhapus, tetapi status router tidak berubah.
- **Dampak**: pengguna tetap berada di halaman home setelah logout; UI token FCM tidak
  konsisten; dua klien Dio dapat memakai token yang berbeda. Pada perangkat bersama,
  ini berpotensi membuat pengguna berikutnya melihat layar yang seolah masih login.
- **Kemungkinan**: Tinggi. **Severity**: Tinggi.
- **Mitigasi**:
  - Menghapus `lib/providers/auth_provider.dart`, `lib/pages/login_page.dart`,
    `lib/data/token_store.dart`, `lib/data/auth_repository.dart`,
    `lib/data/api_client.dart`, dan `lib/data/api_errors.dart`.
  - `home_page.dart` memakai `features/auth/.../auth_providers.dart`;
    `core/providers.dart` hanya merakit `apiClientProvider` dari stack fitur.
  - `AuthNotifier.logout()` menghapus token, membersihkan token FCM, dan
    menginvalidasi state yang sama dengan yang dipantau router.
- **Bukti sesudah**: `lib/features/auth/presentation/providers/auth_providers.dart:61-65`,
  `lib/main.dart:32-48`.
- **Verifikasi**: `test/security/logout_redirect_test.dart` — login → home → tap logout →
  halaman login dan token `null`; `test/security/token_store_test.dart`.
- **Status**: **Diperbaiki**.

### SEC-003 — API key Gemini pada query string

- **Kategori**: M1 Improper Credential Usage, M5 Insecure Communication.
- **Bukti sebelum**: `lib/ai/ai_service.dart:29` dan `:114` memakai
  `Uri.parse('$_apiUrl?key=$apiKey')`.
- **Dampak**: URL lengkap dapat tercatat di proxy, log jaringan, Crashlytics breadcrumb,
  histori WebView, atau screenshot debugging. Kebocoran API key dapat menyebabkan
  penyalahgunaan kuota dan biaya.
- **Kemungkinan**: Tinggi. **Severity**: Kritis.
- **Mitigasi**:
  - Key dikirim melalui header `x-goog-api-key`.
  - URL dan model dipindahkan ke `AppConfig` yang dapat di-override saat build.
  - `LogSanitizer` menambahkan pola header `x-goog-api-key` dan query `key=`.
- **Bukti sesudah**: `lib/ai/ai_service.dart:36` dan `:131`,
  `lib/core/config/app_config.dart`, `lib/core/monitoring/telemetry_service.dart:20-23`.
- **Verifikasi**: `test/security/ai_service_test.dart` memastikan URL tidak memuat
  `key=` dan header berisi key; `test/security/log_sanitizer_test.dart`.
- **Status**: **Diperbaiki**.

### SEC-004 — Payload dan judul notifikasi dicetak mentah

- **Kategori**: M6 Inadequate Privacy Controls, M9 Insecure Data Storage.
- **Bukti sebelum**:
  - `lib/messaging/push_service.dart:20` mencetak `message.data` lengkap.
  - `:183` mencetak `message.notification?.title`.
- **Dampak**: data payload dapat memuat token, NIM, judul pengumuman pribadi, atau
  tautan bertanda tangan. Log debug dapat dibaca melalui `adb logcat` atau laporan bug.
- **Kemungkinan**: Sedang. **Severity**: Sedang.
- **Mitigasi**: Semua logging FCM melalui `safeLog`, hanya `messageId` dan panjang token
  yang dicatat; payload tetap dipakai secara internal untuk navigasi tanpa dicetak.
- **Bukti sesudah**: `lib/messaging/push_service.dart:20`, `:178`;
  `lib/core/monitoring/safe_log.dart`.
- **Verifikasi**: `test/security/log_sanitizer_test.dart`; pencarian `debugPrint` pada
  `push_service.dart` tidak lagi menemukan payload.
- **Status**: **Diperbaiki**.

### SEC-005 — Token FCM ditampilkan penuh dan disalin ke clipboard

- **Kategori**: M1 Improper Credential Usage, M6 Inadequate Privacy Controls.
- **Bukti sebelum**: `lib/pages/home_page.dart:137-143` menyediakan tombol
  `Icons.copy` yang menjalankan `Clipboard.setData(ClipboardData(text: fcmToken))`
  dan menampilkan token lengkap.
- **Dampak**: aplikasi lain dapat membaca clipboard; token dapat tersimpan di riwayat
  clipboard atau keyboard pihak ketiga. Token FCM dapat dipakai untuk mengirim
  notifikasi kepada pengguna.
- **Kemungkinan**: Sedang. **Severity**: Sedang.
- **Mitigasi**: tombol salin dihapus, token hanya ditampilkan tersamar
  (`12 karakter + ...`), dan kartu debug disembunyikan pada build release.
- **Bukti sesudah**: `lib/pages/home_page.dart:87`, `:92-94`, `:125-137`.
- **Verifikasi**: `test/security/home_token_card_test.dart` memastikan token penuh tidak
  tampil dan `Icons.copy` tidak ada.
- **Status**: **Diperbaiki**.

### SEC-006 — Backup aplikasi tidak dibatasi

- **Kategori**: M8 Security Misconfiguration, M9 Insecure Data Storage.
- **Bukti sebelum**: `android/app/src/main/AndroidManifest.xml` tidak memiliki
  `android:allowBackup`, sehingga mengikuti default platform. Tidak ada aturan
  `dataExtractionRules`/`fullBackupContent`.
- **Dampak**: token dan preferensi dapat ikut cloud backup atau device transfer ke
  perangkat lain.
- **Kemungkinan**: Sedang. **Severity**: Tinggi.
- **Mitigasi**: `allowBackup="false"`, `fullBackupContent="false"`, dan
  `dataExtractionRules="@xml/data_extraction_rules"` dengan pengecualian seluruh domain
  pada `res/xml/data_extraction_rules.xml`.
- **Bukti sesudah**: `android/app/src/main/AndroidManifest.xml:9-13`.
- **Verifikasi**: `test/security/android_config_test.dart`.
- **Status**: **Diperbaiki**.

### SEC-007 — Cleartext dan kepercayaan jaringan tidak dibatasi eksplisit

- **Kategori**: M5 Insecure Communication.
- **Bukti sebelum**: Manifest tidak menetapkan `usesCleartextTraffic` maupun
  `networkSecurityConfig`; aplikasi bergantung pada default platform.
- **Dampak**: perubahan konfigurasi platform atau library pihak ketiga dapat membuka
  koneksi HTTP; penyerang jaringan dapat menyadap token.
- **Kemungkinan**: Sedang. **Severity**: Tinggi.
- **Mitigasi**: `usesCleartextTraffic="false"` dan
  `res/xml/network_security_config.xml` yang menolak cleartext serta hanya memercayai
  CA sistem. iOS `Info.plist` juga menetapkan `NSAllowsArbitraryLoads=false` dan
  `NSAllowsLocalNetworking=false`.
- **Bukti sesudah**: `android/app/src/main/AndroidManifest.xml:12-13`,
  `android/app/src/main/res/xml/network_security_config.xml:8`,
  `ios/Runner/Info.plist`.
- **Verifikasi**: `test/security/android_config_test.dart`.
- **Status**: **Diperbaiki**.

### SEC-008 — Release ditandatangani dengan debug key

- **Kategori**: M7 Insufficient Binary Protections, M8 Security Misconfiguration.
- **Bukti sebelum**: `android/app/build.gradle.kts:39`:
  `signingConfig = signingConfigs.getByName("debug")` untuk semua build release.
- **Dampak**: APK/AAB tidak dapat dipercaya untuk distribusi; penyerang dapat menandatangani
  ulang aplikasi tanpa kontrol kunci. Debug key juga tidak layak untuk Play Store.
- **Kemungkinan**: Rendah (hanya jika artefak didistribusikan). **Severity**: Tinggi.
- **Mitigasi**:
  - Gradle membaca `android/key.properties` bila tersedia dan membuat
    `signingConfigs.release`.
  - Tersedia `android/key.properties.example`; `.gitignore` mengecualikan
    `key.properties`, `*.jks`, `*.keystore`, dan `*.p12`.
  - Bila file tidak tersedia, build tetap memakai debug key hanya untuk demo lokal/CI
    dan diberi komentar eksplisit.
- **Bukti sesudah**: `android/app/build.gradle.kts:48-66`,
  `android/key.properties.example`, `campus_notify/.gitignore`.
- **Verifikasi**: `test/security/android_config_test.dart`. Pemeriksaan keystore
  menemukan hanya `C:\Users\Pongo\.android\debug.keystore`; **tidak ada keystore
  produksi** dan tidak ada `android/key.properties`. `apksigner` pada APK release
  mengonfirmasi fallback `CN=Android Debug`, sehingga artefak tidak layak
  didistribusikan.
- **Status**: **Diperbaiki sebagian** — kode siap, material produksi belum tersedia.
  Risiko diterima sementara pada [`risk-register.md`](risk-register.md) R-02.

### SEC-009 — Release tanpa minify/shrink

- **Kategori**: M7 Insufficient Binary Protections.
- **Bukti sebelum**: `android/app/build.gradle.kts` tidak menetapkan
  `isMinifyEnabled`, `isShrinkResources`, atau `proguardFiles`.
- **Dampak**: nama kelas/API mudah dibaca setelah decompile; memperbesar permukaan
  analisis dan mempermudah modifikasi.
- **Kemungkinan**: Sedang. **Severity**: Sedang.
- **Mitigasi**: `isMinifyEnabled = true`, `isShrinkResources = true`,
  `proguard-android-optimize.txt`, dan `android/app/proguard-rules.pro` dengan aturan
  keep untuk Flutter/Firebase. Build release juga dijalankan dengan `--obfuscate` dan
  `--split-debug-info=build/symbols`.
- **Bukti sesudah**: `android/app/build.gradle.kts:64-69`, `android/app/proguard-rules.pro`.
- **Verifikasi**: `test/security/android_config_test.dart`; build release berhasil
  (`app-release.apk`, 50.1MB) dan manifest APK diperiksa dengan `aapt2` (lihat
  [`verification.md`](verification.md)).
- **Status**: **Diperbaiki**.

### SEC-010 — Tidak ada `FLAG_SECURE`

- **Kategori**: M6 Inadequate Privacy Controls.
- **Bukti sebelum**: `MainActivity.kt:5` hanya `class MainActivity : FlutterActivity()`
  tanpa perlindungan screenshot.
- **Dampak**: screenshot/screen recording dapat menangkap token, isi chat, atau data
  akademik; aplikasi perekam layar dapat membaca informasi sensitif.
- **Kemungkinan**: Sedang. **Severity**: Sedang.
- **Mitigasi**: `FLAG_SECURE` dipasang hanya saat `!BuildConfig.DEBUG`, sehingga build
  debug tetap dapat mengambil screenshot untuk bukti praktikum.
- **Bukti sesudah**: `MainActivity.kt:13-18`.
- **Verifikasi**: `test/security/android_config_test.dart`.
- **Status**: **Diperbaiki**.

### SEC-011 — Error AI mentah, tanpa timeout, dan tanpa sanitasi

- **Kategori**: M4 Insufficient Input/Output Validation, M6 Inadequate Privacy Controls.
- **Bukti sebelum**: `lib/ai/ai_service.dart:143-151` mengekstrak `error.message`
  dari body server lalu melempar `Exception(msg)`; tidak ada timeout; pesan dapat
  memuat detail internal atau nilai key.
- **Dampak**: pesan error dapat membocorkan detail server/key ke UI atau log; request
  tanpa batas waktu dapat menggantung dan menghabiskan kuota.
- **Kemungkinan**: Sedang. **Severity**: Tinggi.
- **Mitigasi**:
  - `x-goog-api-key` di header, timeout `AppConfig.aiRequestTimeout`.
  - Body error tidak dilempar; pesan dipetakan berdasarkan status (400/403, 429, 5xx)
    tanpa detail sensitif.
  - `safeLog` hanya mencatat status, bukan body.
- **Bukti sesudah**: `lib/ai/ai_service.dart:28-55`, `:117-158`, `:161-186`.
- **Verifikasi**: `test/security/ai_service_test.dart` memastikan error tidak memuat key.
- **Status**: **Diperbaiki**.

### SEC-012 — Token mock memuat email dan mudah ditebak

- **Kategori**: M1 Improper Credential Usage, M3 Insecure Authentication.
- **Bukti sebelum**: `auth_repository_impl.dart:21-22` membuat
  `mock-access-for-$email` dan `mock-refresh-for-$email`; refresh memakai
  `DateTime.now().millisecondsSinceEpoch` (`:46`).
- **Dampak**: token membocorkan email/NIM dan dapat diprediksi. Walaupun hanya mock,
  pola ini berisiko ditiru ke implementasi nyata dan membuat uji keamanan memberi
  rasa aman palsu.
- **Kemungkinan**: Tinggi. **Severity**: Tinggi.
- **Mitigasi**: token mock dihasilkan dari `Random.secure()` dan di-encode base64url,
  tanpa email/PII. Dokumentasi menegaskan ini tetap bukan JWT produksi.
- **Bukti sesudah**: `lib/features/auth/data/repositories/auth_repository_impl.dart:11-22`.
- **Verifikasi**: `test/security/auth_negative_test.dart` memastikan token tidak memuat
  email dan input tidak valid ditolak.
- **Status**: **Diperbaiki** (dengan catatan: backend nyata tetap wajib menerbitkan token
  bertanda tangan dan melakukan otorisasi server).

### SEC-013 — Registrasi error handler Crashlytics ganda

- **Kategori**: M8 Security Misconfiguration.
- **Bukti sebelum**: `lib/main.dart:22-31` menetapkan `FlutterError.onError` dan
  `PlatformDispatcher.instance.onError` dua kali berturut-turut.
- **Dampak**: bukan kebocoran langsung, tetapi inisialisasi ganda menyulitkan audit,
  dapat menggandakan efek samping bila handler berubah, dan menandakan kurangnya
  disiplin inisialisasi keamanan.
- **Kemungkinan**: Rendah. **Severity**: Rendah.
- **Mitigasi**: duplikasi dihapus; hanya satu handler yang terdaftar.
- **Bukti sesudah**: `lib/main.dart:20-27`.
- **Verifikasi**: `dart analyze`; pembacaan ulang `main.dart`.
- **Status**: **Diperbaiki**.

### SEC-014 — Tidak ada uji negatif/keamanan dan secret scanning

- **Kategori**: M2 Inadequate Supply Chain Security, M8 Security Misconfiguration.
- **Bukti sebelum**: 45 test yang ada berfokus pada fitur; tidak ada test untuk
  penyimpanan token, refresh 401, redaksi log, header AI, konfigurasi Android, atau
  pencarian secret.
- **Dampak**: regresi keamanan tidak terdeteksi; secret dapat masuk tanpa sengaja.
- **Kemungkinan**: Sedang. **Severity**: Sedang.
- **Mitigasi**:
  - Menambahkan 9 berkas test keamanan (21 test) pada `test/security/`.
  - Menambahkan `tool/secret_scan.dart` dan menjalankannya pada verifikasi.
- **Verifikasi**: `flutter test --no-pub` → **66 test lulus**; secret scan → **OK**.
- **Status**: **Diperbaiki**.

### SEC-015 — Dependensi usang, discontinued, dan retracted

- **Kategori**: M2 Inadequate Supply Chain Security.
- **Bukti**: `flutter pub outdated --no-dev-dependencies` melaporkan **26 dependensi
  terkunci versi lama** dan **29 dependensi dibatasi ke versi lebih lama**. Pub juga
  menandai `flutter_secure_storage_macos` dan `js` sebagai *discontinued*, serta
  `jni_flutter 1.0.4` sebagai versi *retracted* (transitif melalui
  `path_provider_android`). `record` menggunakan `dependency_overrides` pada
  `record_platform_interface: 1.1.0`.
- **Dampak**: paket tidak terpelihara dapat berhenti menerima patch keamanan; versi
  retracted menandakan masalah pada rilis tersebut.
- **Kemungkinan**: Sedang. **Severity**: Sedang.
- **Mitigasi**: Belum dilakukan upgrade pada minggu ini karena `flutter_secure_storage`
  9 → 11 dan `record` 5 → 6 berpotensi mengubah API serta memerlukan regresi perangkat.
  Risiko dicatat dan diterima sementara dengan rencana perbaikan pada
  [`risk-register.md`](risk-register.md) R-03.
- **Verifikasi**: `flutter pub outdated`, `flutter pub deps` (lihat
  [`evidence/`](evidence/)).
- **Status**: **Diterima** (accepted risk, dengan rencana tindak lanjut).

## 5. Matriks verifikasi

| Temuan | Test/bukti | Hasil |
|---|---|---|
| SEC-001 | `test/security/token_store_test.dart` | Lulus |
| SEC-002 | `test/security/logout_redirect_test.dart` | Lulus |
| SEC-003 | `test/security/ai_service_test.dart`, `log_sanitizer_test.dart` | Lulus |
| SEC-004 | `test/security/log_sanitizer_test.dart` | Lulus |
| SEC-005 | `test/security/home_token_card_test.dart` | Lulus |
| SEC-006, 007 | `test/security/android_config_test.dart` | Lulus |
| SEC-008, 009, 010 | `test/security/android_config_test.dart` + build | Lulus (kode) |
| SEC-011 | `test/security/ai_service_test.dart` | Lulus |
| SEC-012 | `test/security/auth_negative_test.dart` | Lulus |
| SEC-013 | `dart analyze` + review kode | Lulus |
| SEC-014 | `flutter test`, `tool/secret_scan.dart` | 66 lulus, scan OK |
| SEC-015 | `flutter pub outdated`, `flutter pub deps` | Terdokumentasi |

## 6. Penggunaan AI dan koreksi manual

Review awal dibantu AI, tetapi setiap temuan diverifikasi terhadap kode aktual. Detail
prompt, hipotesis yang diterima/ditolak, dan koreksi tersedia pada
[`ai-assisted-review.md`](ai-assisted-review.md). Ringkasnya:

- **Diterima setelah verifikasi**: API key di query string, log payload FCM, clipboard
  token, backup/cleartext, debug signing, dan logout tidak sinkron.
- **Ditolak/ditunda**: aktivasi certificate pinning tanpa sertifikat nyata; penggunaan
  `--dart-define` untuk API key (nilai tetap dapat diekstrak); upgrade dependensi besar
  tanpa regresi perangkat.

## 7. Rekomendasi lanjutan

1. Terbitkan keystore produksi, isi `android/key.properties` dari secret CI, lalu build
   ulang dan verifikasi sertifikat APK/AAB.
2. Aktifkan certificate pinning setelah CA/backup pin dan prosedur rotasi tersedia.
3. Pindahkan pemanggilan Gemini ke backend perantara agar API key tidak pernah berada
   di perangkat.
4. Tambahkan otorisasi server, rate limiting, dan pencabutan refresh token.
5. Jadwalkan upgrade dependensi (terutama `flutter_secure_storage`, `record`,
   `path_provider_android`/`jni_flutter`) beserta regresi perangkat.
6. Jalankan uji dinamis pada perangkat fisik: `adb shell run-as`, `logcat`, dan
   verifikasi `FLAG_SECURE` pada build release.

## 8. Lampiran — reproduksi

```bash
cd 15-week-15-secure-mobile-development/campus_notify
dart format --output=none --set-exit-if-changed lib test tool
dart analyze
flutter test --no-pub
dart run tool/secret_scan.dart
flutter pub outdated --no-dev-dependencies

# Cari pola sensitif (hasil harus ditinjau manual)
grep -RIn --exclude-dir=build --exclude-dir=.dart_tool \
  -E "(api[_-]?key|secret|password|token)" lib

# Build rilis (memerlukan Android SDK + keystore untuk distribusi nyata)
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```