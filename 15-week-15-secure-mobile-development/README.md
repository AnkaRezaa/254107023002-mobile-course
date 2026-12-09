# 15-week-15-secure-mobile-development

Modul Minggu ke-15 ini berfokus pada **Secure Mobile Development** pada aplikasi
`campus_notify`. Setelah rilis beta dan pemantauan pada Minggu ke-14, aplikasi ditinjau
secara sistematis terhadap **OWASP Mobile Top 10 (2024)**, diperbaiki pada kode dan
konfigurasi, diuji dengan skenario negatif, lalu risiko yang tersisa didokumentasikan
secara eksplisit.

Penekanan minggu ini bukan menambah fitur, melainkan memastikan bahwa token, API key,
log, jaringan, dan artefak rilis tidak menjadi jalan masuk yang mudah bagi penyerang.
Keamanan diperlakukan sebagai properti sistem: keputusan desain, kode, konfigurasi,
pengujian, dan dokumentasi harus saling mendukung.

- **Nama Mahasiswa**: Muhammad Anka Reza
- **NIM**: 254107023002
- **Program Studi**: D-IV Teknik Informatika
- **Jurusan**: Teknologi Informasi — Politeknik Negeri Malang
- **Mata Kuliah**: Pemrograman Mobile

---

## 1. Tujuan Pembelajaran

1. **Memetakan risiko OWASP Mobile Top 10 (2024)** ke aset dan alur data nyata pada
   aplikasi Flutter, bukan sekadar menyalin daftar kategori.
2. **Menyimpan token dan data sensitif** menggunakan secure storage yang dikelola OS
   dengan opsi platform yang eksplisit.
3. **Mengelola secret dan konfigurasi** tanpa menanamkannya di kode sumber, URL, atau
   riwayat Git.
4. **Mengeraskan komunikasi dan build release**: menolak cleartext, membatasi backup,
   menyiapkan signing release, R8/minify, dan `FLAG_SECURE`.
5. **Melakukan privacy review dan data minimization**: tidak mencetak payload pribadi,
   tidak menyalin token ke clipboard, dan menyamarkan data pada UI debug.
6. **Menguji dan memverifikasi perbaikan** dengan unit/widget test, uji negatif, secret
   scanning, dan pemeriksaan konfigurasi.
7. **Menggunakan AI secara bertanggung jawab** sebagai asisten review, lalu memverifikasi
   setiap temuan secara manual dan mendokumentasikan koreksinya.

---

## 2. Ruang Lingkup dan Metodologi

- **Aplikasi**: `campus_notify` `1.4.0+14` (Flutter, Android/iOS).
- **Baseline review**: commit `38cac12` - `week 15: Menyiapkan baseline aplikasi campus_notify`.
- **Backend**: mock `https://example-campus-api.test`; tidak ada endpoint produksi.
- **Layanan**: Firebase Cloud Messaging, Crashlytics, Analytics, dan Gemini API.
- **Metode**:
  1. Inventaris aset, endpoint, permission, dan data yang disimpan.
  2. Review statis kode serta konfigurasi Android/iOS.
  3. Pencarian pola sensitif dan review dependensi.
  4. Hardening dengan perubahan kecil yang dapat diuji.
  5. Uji unit/widget, uji negatif, dan secret scan.
  6. Dokumentasi temuan, bukti sebelum/sesudah, dan risiko residual.
- **Etika**: hanya aplikasi sendiri, data uji, tanpa kredensial produksi. Tidak ada
  pemindaian layanan pihak lain.

```mermaid
flowchart LR
    A["Inventaris aset & alur data"] --> B["Review statis kode/config"]
    B --> C["Temuan SEC-001..SEC-015"]
    C --> D["Hardening prioritas tinggi"]
    D --> E["Uji negatif + regresi"]
    E --> F{"Lulus?"}
    F -- "Ya" --> G["Dokumentasi + risk register"]
    F -- "Tidak" --> D
    G --> H["Risiko residual & bukti manual"]
```

---

## 3. Ringkasan Hasil Hardening

Review menemukan **15 temuan**. Sebanyak **13 diperbaiki dan diverifikasi otomatis**,
**1 diperbaiki sebagian** karena keystore produksi tidak tersedia, dan **1 diterima**
sebagai risiko residual karena memerlukan migrasi dependensi terpisah.

| No | Perbaikan | Sebelum | Sesudah | Bukti |
|---|---|---|---|---|
| 1 | Secure storage terpusat | `FlutterSecureStorage()` default di beberapa tempat; dua `TokenStore` | Satu konfigurasi Android/iOS di `core/security/secure_storage.dart` | `token_store_test` |
| 2 | Autentikasi & logout satu stack | Home memakai provider lama, router memakai provider baru | Satu `authStateProvider`; logout menghapus token dan redirect | `logout_redirect_test` |
| 3 | API key AI di header | `?key=$apiKey` pada URL | Header `x-goog-api-key` + timeout + `AppConfig` | `ai_service_test` |
| 4 | Redaksi log | `message.data` dan judul notifikasi dicetak mentah | `safeLog` + `LogSanitizer`, hanya `messageId`/panjang token | `log_sanitizer_test` |
| 5 | Clipboard token | Token FCM lengkap dapat disalin | Tombol salin dihapus; UI tersamar; hanya debug | `home_token_card_test` |
| 6 | Backup Android | `allowBackup` default | `allowBackup=false` + `dataExtractionRules` | `android_config_test` |
| 7 | Cleartext/network | Tanpa network security config | `usesCleartextTraffic=false` + config CA sistem | `android_config_test` |
| 8 | Build release | Debug signing, tanpa R8 | Signing release via `key.properties`, minify/shrink/ProGuard | `android_config_test` |
| 9 | Screenshot | Tanpa proteksi | `FLAG_SECURE` hanya build release | `android_config_test` |
| 10 | Token mock | Mengandung email, mudah ditebak | Token acak `Random.secure()` tanpa PII | `auth_negative_test` |
| 11 | Error AI | Body error mentah, tanpa timeout | Pemetaan status aman + timeout | `ai_service_test` |
| 12 | Error handler ganda | Dua registrasi Crashlytics | Satu handler global | `main.dart`, `dart analyze` |
| 13 | Uji keamanan | Tidak ada | 21 test keamanan + secret scan | `flutter test` |

### A. Secure storage terpusat

Sebelumnya ada dua kelas `TokenStore` dengan key yang sama dan opsi storage default.
Sekarang seluruh aplikasi memakai satu konfigurasi:

```dart
// lib/core/security/secure_storage.dart
const FlutterSecureStorage secureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(encryptedSharedPreferences: true),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);
```

`TokenStore`, `AiService`, dan fitur chat memakai `secureStorage` yang sama. Stack lama
(`lib/data/`, `lib/providers/auth_provider.dart`, dan `lib/pages/login_page.dart`) dihapus
agar tidak ada dua sumber kebenaran untuk sesi.

### B. API key AI tidak lagi di URL

```dart
// Sebelum: lib/ai/ai_service.dart
Uri.parse('$_apiUrl?key=$apiKey')

// Sesudah
final response = await _client
    .post(
      Uri.parse(_apiUrl),
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: jsonEncode({...}),
    )
    .timeout(AppConfig.aiRequestTimeout);
```

Pesan error tidak lagi melempar body server mentah. Status 400/403, 429, dan 5xx
dipetakan ke pesan aman, sedangkan body hanya dicatat sebagai status melalui `safeLog`.

### C. Autentikasi dan logout sinkron dengan router

Bug utama sebelumnya: tombol logout memakai `authStateProvider` dari stack lama,
sedangkan router memantau provider dari stack fitur. Token memang dihapus, tetapi router
tetap mengira pengguna login.

Perbaikan:

- Hanya ada satu `tokenStoreProvider`, `apiClientProvider`, dan `authStateProvider`
  (di `features/auth/`).
- `AuthNotifier.logout()` menghapus token, membersihkan token FCM, dan menginvalidasi
  state yang sama dengan yang dipantau router.
- `HomePage` memakai provider fitur, bukan provider lama.
- Interceptor Dio menangani 401 + refresh sekali, lalu memanggil `onSessionExpired`
  untuk mengembalikan pengguna ke login.

```dart
// lib/features/auth/presentation/providers/auth_providers.dart
Future<void> logout() async {
  await ref.read(tokenStoreProvider).clear();
  ref.read(fcmTokenProvider.notifier).clear();
  state = const AsyncData(false);
  ref.invalidateSelf();
}
```

### D. Log dan clipboard

- `safeLog` hanya aktif di `kDebugMode` dan selalu melewati `LogSanitizer`.
- `LogSanitizer` menambahkan pola `x-goog-api-key`, `access_token`, `refresh_token`,
  `id_token`, `cookie`, dan `session`.
- Payload FCM tidak pernah dicetak; hanya `messageId`.
- Token FCM tidak lagi dapat disalin; kartu debug hanya menampilkan 12 karakter pertama
  dan disembunyikan pada build release.

### E. Hardening Android dan iOS

| Konfigurasi | Sebelum | Sesudah |
|---|---|---|
| `allowBackup` | default | `false` |
| Backup rules | tidak ada | `data_extraction_rules.xml` mengecualikan seluruh domain |
| Cleartext | default | `usesCleartextTraffic="false"` |
| Network config | tidak ada | `network_security_config.xml`, hanya CA sistem |
| Signing release | debug key | `key.properties` + signing release, fallback debug untuk demo |
| R8/minify | tidak ada | `isMinifyEnabled`, `isShrinkResources`, ProGuard |
| `FLAG_SECURE` | tidak ada | aktif hanya saat `!BuildConfig.DEBUG` |
| iOS ATS | default | eksplisit menolak arbitrary loads dan local networking |

`android/key.properties.example` disediakan, sedangkan `.gitignore` mengecualikan
`key.properties`, `*.jks`, `*.keystore`, dan `*.p12`. Tidak ada keystore produksi pada
mesin ini; hanya debug keystore. Karena itu signing release **belum dapat diverifikasi
dengan material produksi** dan dicatat sebagai risiko R-02.

---

## 4. Pengujian dan Verifikasi

### A. Hasil lokal

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Format | `dart format --output=none --set-exit-if-changed lib test tool` | `Formatted 57 files (0 changed)` |
| Analisis statis | `dart analyze` | `No issues found!` |
| Unit/widget test | `flutter test --no-pub` | **66 test lulus** |
| Secret scan | `dart run tool/secret_scan.dart` | `Secret scan: OK` |
| Build release | `flutter build apk --release --obfuscate --split-debug-info=build/symbols` | APK 50.1MB terbentuk; manifest release terverifikasi; **debug signing** (bukan distribusi) |

Test keamanan baru berada di `campus_notify/test/security/`:

| Berkas | Fokus |
|---|---|
| `token_store_test.dart` | Simpan/baca/hapus token dan logout |
| `logout_redirect_test.dart` | Logout benar-benar kembali ke halaman login |
| `auth_interceptor_test.dart` | 401 → refresh sekali, gagal → hapus sesi |
| `log_sanitizer_test.dart` | Redaksi header/query key dan parameter sensitif |
| `ai_service_test.dart` | API key di header, bukan URL; error tidak membocorkan key |
| `home_token_card_test.dart` | Token tersamar, tanpa aksi salin |
| `android_config_test.dart` | Manifest, network config, signing, `FLAG_SECURE` |
| `auth_negative_test.dart` | Input invalid dan token tanpa PII |
| `secret_scan_test.dart` | Tidak ada API key/password hardcoded di `lib/` |

### B. Cakupan uji negatif

- Token kedaluwarsa: 401 dengan refresh sukses, refresh gagal, dan retry berulang.
- Logout: state auth berubah dan token terhapus.
- AI: key kosong, status error, dan pesan error yang tidak memuat key.
- Android: backup, cleartext, minify, signing, dan `FLAG_SECURE`.
- Secret: pola API key, private key, dan password hardcoded.

### C. Verifikasi dinamis

Verifikasi pada perangkat Android fisik (Redmi 2201117TY, Android 11/API 30) sudah
dijalankan pada 9 Desember 2026: `run-as` untuk inspeksi secure storage, `logcat`
untuk memastikan token tidak tercetak, dan uji `FLAG_SECURE` pada APK release.
Hasilnya: nilai token di `shared_prefs` hanya berupa ciphertext, tidak ada token
plaintext pada logcat saat aplikasi dibuka, dan `screencap` pada build release
menghasilkan gambar hitam penuh (flag `SECURE` aktif). Bukti tersamarkan tersedia di
[`screenshots/`](screenshots/), sedangkan perintah dan detail hasil ada di
[`docs/verification.md`](docs/verification.md). Pengiriman push FCM nyata belum diuji
karena tidak ada pengirim notifikasi pada lingkungan ini.

---

## 5. Threat Model dan Risiko Residual

Threat model lengkap: [`docs/threat-model.md`](docs/threat-model.md).

Aset paling kritis:

1. **Access/refresh token** — pencurian berarti pengambilalihan sesi.
2. **API key Gemini** — penyalahgunaan kuota dan biaya.
3. **Data pribadi/akademik** — email, NIM, isi chat/OCR/STT.

Ancaman dengan skor awal tertinggi adalah API key di query string (T-03, **Kritis**),
diikuti backup/cleartext dan token storage (T-01, T-06, T-07, **Tinggi**). Setelah
hardening, risiko tersebut turun karena key dipindah ke header, storage memakai opsi
platform, backup dimatikan, dan cleartext ditolak.

Risiko yang **diterima secara sadar** (detail: [`docs/risk-register.md`](docs/risk-register.md)):

| ID | Risiko | Alasan |
|---|---|---|
| R-01 | Certificate pinning belum aktif | Belum ada sertifikat/backup pin/rotasi; pinning tanpa prosedur berisiko lockout |
| R-02 | Keystore produksi belum tersedia | Hanya debug keystore; artefak tidak boleh didistribusikan |
| R-03 | Dependensi usang/retracted | Upgrade besar butuh regresi perangkat; dijadwalkan sprint berikutnya |
| R-04 | Backend masih mock | Otorisasi server/IDOR/rate limit tidak dapat diuji |
| R-05 | Uji dinamis perangkat belum lengkap | Perangkat belum terdeteksi; checklist manual disediakan |
| R-06 | API key AI tetap di klien | Arsitektur demo; rekomendasi backend proxy |
| R-07 | Debug mengizinkan screenshot/log | Hanya untuk pengembangan; release sudah dikeraskan |
| R-08 | `google-services.json` ada di repo | Konfigurasi klien Firebase, bukan service-account key; dibatasi API key restriction/App Check |
| R-09 | Audit kepatuhan UU PDP belum dilakukan | Pengujian memakai data contoh, bukan data pribadi nyata |

---

## 6. Tugas, Refleksi, dan Referensi

### A. Ringkasan Penyelesaian Tugas

Tugas mengikuti bagian **Tugas minggu 15** pada codelab. Status ditulis apa adanya:
pekerjaan yang belum dapat dijalankan tidak ditandai selesai.

| No | Tugas Codelab | Status | Bukti / Catatan |
|---|---|---|---|
| 1 | `README.md`: tujuan, ruang lingkup, dan ringkasan hasil | **Selesai** | Dokumen ini, bagian 1–5 |
| 2 | `docs/threat-model.md`: aset, ancaman, kontrol, dan risiko awal | **Selesai** | [`docs/threat-model.md`](docs/threat-model.md) (T-01..T-10) |
| 3 | `docs/security-review.md`: temuan, bukti, dampak, mitigasi, dan status | **Selesai** | [`docs/security-review.md`](docs/security-review.md) (SEC-001..SEC-015) |
| 4 | `docs/risk-register.md`: risiko sisa dan keputusan menerima risiko | **Selesai** | [`docs/risk-register.md`](docs/risk-register.md) (R-01..R-09) |
| 5 | Hardening nyata: secure storage, manajemen secrets, redaksi log, konfigurasi build/jaringan | **Selesai dan teruji** | Bagian 3; `test/security/`, `android/app/build.gradle.kts`, `network_security_config.xml` |
| 6 | Test atau bukti verifikasi untuk setiap perbaikan berprioritas tinggi | **Selesai** | 21 test keamanan (66 total), `dart analyze`, secret scan, inspeksi APK, serta verifikasi `run-as`, `logcat`, dan `FLAG_SECURE` pada perangkat; lihat [`docs/verification.md`](docs/verification.md) |
| 7 | `screenshots/` berisi bukti yang telah disamarkan | **Selesai** | 8 bukti tersamarkan di [`screenshots/`](screenshots/) |

### B. Deliverable

| Deliverable | Lokasi |
|---|---|
| README utama | [`README.md`](README.md) |
| Threat model | [`docs/threat-model.md`](docs/threat-model.md) |
| Security review (SEC-001..SEC-015) | [`docs/security-review.md`](docs/security-review.md) |
| Risk register | [`docs/risk-register.md`](docs/risk-register.md) |
| Verifikasi & batasan | [`docs/verification.md`](docs/verification.md) |
| Review berbantuan AI | [`docs/ai-assisted-review.md`](docs/ai-assisted-review.md) |
| Bukti perintah | [`docs/evidence/`](docs/evidence/) |
| Checklist screenshot | [`screenshots/README.md`](screenshots/README.md) |
| Kode aplikasi | [`campus_notify/`](campus_notify/) |

### C. Refleksi Akademik

#### 1. Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?

> **Jawaban**:
> Kebocoran API key Gemini dan pencurian token sesi. API key yang ditaruh di query
> string dapat tersimpan pada log server, proxy, atau riwayat URL, sedangkan token
> yang disimpan di penyimpanan biasa dapat dibaca pada perangkat yang di-*root* atau
> melalui backup. Keduanya memberi dampak langsung berupa penyalahgunaan kuota/biaya
> dan pengambilalihan akun (M1 dan M9). Penyadapan lalu lintas cleartext (M5)
> memperbesar dampak yang sama pada jaringan publik, karena klien mobile tidak dapat
> dipercaya sepenuhnya.

#### 2. Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskan perbaikannya?

> **Jawaban**:
> Kontrol yang gagal atau belum ada: dua stack autentikasi sehingga logout tidak
> sinkron dengan router, dua `TokenStore` dengan opsi default, API key di URL, payload
> FCM dan judul notifikasi tercetak mentah, tombol salin token, `allowBackup` default,
> tanpa network security config, release memakai debug signing tanpa R8, tanpa
> `FLAG_SECURE`, serta belum ada certificate pinning dan otorisasi server nyata.
> Prioritas disusun dari skor *likelihood × impact*, apakah perbaikan menyentuh akar
> masalah, dan apakah dapat diverifikasi tanpa backend produksi. Urutannya: (1) API
> key ke header, (2) secure storage + penyatuan auth/logout, (3) redaksi log dan
> clipboard, (4) manifest/network/build, lalu (5) test dan secret scan. Pinning,
> keystore produksi, dan otorisasi server ditunda karena prasyaratnya belum tersedia
> dan dicatat sebagai R-01, R-02, dan R-04.

#### 3. Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?

> **Jawaban**:
> Aktivasi certificate pinning segera ditolak karena belum ada sertifikat nyata,
> backup pin, dan prosedur rotasi; pinning tanpa itu berisiko mengunci pengguna
> (R-01). Menyimpan API key melalui `--dart-define` juga ditolak karena nilainya tetap
> terkompilasi dan dapat diekstrak dari binary; key tetap di secure storage dan
> rekomendasi jangka panjang adalah backend proxy (R-06). Saran mencatat body error
> untuk diagnosis ditolak karena body dapat memuat key/PII; yang dicatat hanya status
> HTTP. Upgrade seluruh dependensi ditunda karena membutuhkan regresi perangkat
> (R-03), dan `google-services.json` tidak dihapus karena merupakan konfigurasi klien
> Firebase, bukan service-account key. Detail keputusan ada di
> [`docs/ai-assisted-review.md`](docs/ai-assisted-review.md).

#### 4. Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?

> **Jawaban**:
> Risiko yang diterima: pinning (R-01), keystore produksi (R-02), dependensi usang
> (R-03), backend mock (R-04), uji dinamis perangkat (R-05), API key AI di klien
> (R-06), debug screenshot/log (R-07), `google-services.json` di repo (R-08), dan
> audit UU PDP (R-09). Justifikasinya: lingkup demo belum memiliki material produksi;
> artefak debug signing dinyatakan tidak layak didistribusikan; setiap risiko memiliki
> mitigasi sementara (TLS wajib, cleartext ditolak, secret scan, redaksi log) dan wajib
> ditinjau ulang sebelum rilis produksi. Penerimaan ini bukan klaim aman, melainkan
> keputusan terdokumentasi dengan batas yang jelas.

### D. Referensi Pendukung

- [Slide Minggu 15: Secure Mobile Development (Indonesia)](https://jti-polinema.github.io/flutter-codelab/00-slides/Week_15_Secure_Mobile_Development.html)
- [OWASP Mobile Top 10 (2024)](https://owasp.org/www-project-mobile-top-10/)
- [OWASP MASVS](https://mas.owasp.org/MASVS/)
- [OWASP MASTG](https://mas.owasp.org/MASTG/)
- [Flutter Security](https://docs.flutter.dev/security)
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)
- [Android Network Security Configuration](https://developer.android.com/privacy-and-security/security-config)
- [UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi](https://peraturan.bpk.go.id/Details/229798/uu-no-27-tahun-2022)
- [MobSF](https://github.com/MobSF/Mobile-Security-Framework-MobSF)
- [Codelab Minggu 15](https://jti-polinema.github.io/flutter-codelab/15-minggu-15-secure-mobile-development/index.html)

---

## 7. Keterbatasan dan Bukti yang Belum Ada

- **Keystore produksi tidak ditemukan.** Pemeriksaan hanya menemukan
  `C:\Users\Pongo\.android\debug.keystore`; tidak ada `android/key.properties`.
  Build release memakai fallback debug signing dan **tidak layak didistribusikan**.
- **Backend masih mock.** Tidak ada uji otorisasi server, IDOR, rate limiting, atau
  pencabutan token nyata.
- **Certificate pinning tidak diaktifkan.** Tanpa sertifikat dan prosedur rotasi,
  pinning berisiko membuat pengguna kehilangan akses.
- **Push FCM nyata belum diuji.** Tidak ada pengirim/server notifikasi pada lingkungan
  ini. `logcat` baru diverifikasi saat aplikasi dibuka, belum saat payload FCM masuk.
  Bukti: [`docs/evidence/logcat-redaction.txt`](docs/evidence/logcat-redaction.txt).
- **Dependensi belum di-upgrade.** `flutter pub outdated` melaporkan 26 dependensi
  terkunci versi lama; `jni_flutter 1.0.4` retracted. Dicatat sebagai R-03.
- **`flutter analyze --fatal-infos`** pernah menggantung pada mesin Windows ini;
  verifikasi statis memakai `dart analyze` dan hasilnya dicatat apa adanya.

Semua keterbatasan di atas disengaja untuk tidak ditutupi dengan klaim atau bukti palsu.

---

## 8. Cara Menjalankan

```powershell
cd 15-week-15-secure-mobile-development/campus_notify

flutter pub get
dart analyze
flutter test --no-pub
dart run tool/secret_scan.dart

# Build debug untuk bukti manual
flutter run

# Build release (memerlukan Android SDK; keystore produksi untuk distribusi)
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

Untuk build release dengan keystore produksi:

```powershell
Copy-Item android/key.properties.example android/key.properties
# Isi storePassword, keyPassword, keyAlias, dan storeFile.
# Jangan commit key.properties atau file keystore.
```

---

## 9. Pernyataan Penggunaan AI

AI digunakan sebagai asisten review dan implementasi. Setiap temuan diverifikasi
terhadap kode aktual, diuji, dan dikoreksi bila konteksnya tidak sesuai. Prompt yang
digunakan, hipotesis yang ditolak, serta koreksi manual didokumentasikan pada
[`docs/ai-assisted-review.md`](docs/ai-assisted-review.md). Tidak ada token, kredensial,
atau data pribadi yang dikirim ke AI.