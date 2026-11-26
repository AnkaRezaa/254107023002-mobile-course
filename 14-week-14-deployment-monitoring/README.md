# 14-week-14-deployment-monitoring

Modul pembelajaran Minggu ke-14 ini berfokus pada **Deployment dan Monitoring** aplikasi mobile Flutter. Setelah pipeline CI/CD otomatis dibangun pada Minggu ke-13, fokus bergeser ke pengelolaan kandidat rilis (*release candidate*), penyiapan **Android App Bundle (AAB)** untuk distribusi pengujian beta terbatas (*Internal Testing* / *Firebase App Distribution*), konfigurasi **Firebase Crashlytics** dan **Firebase Analytics**, serta evaluasi sinyal pasca-rilis (*telemetry triage*) dan penggunaan AI secara bertanggung jawab dalam menganalisis log error.

* **Nama Mahasiswa**: Muhammad Anka Reza
* **NIM**: 254107023002
* **Program Studi**: D-IV Teknik Informatika
* **Jurusan**: Teknologi Informasi — Politeknik Negeri Malang
* **Mata Kuliah**: Pemrograman Mobile

---

## 1. Selamat Datang & Tujuan Pembelajaran

Rilis pertama kepada pengguna terbatas menandai transisi dari tahap pengembangan ke fase observabilitas nyata. Tanpa mekanisme pemantauan crash dan analitik penggunaan, tim pengembang tidak memiliki visibilitas terhadap masalah di perangkat nyata.

### Tujuan Pembelajaran:
1. **Alur Kandidat Rilis hingga Beta**: Menjelaskan alur lengkap dari commit lolos CI hingga distribusi pengujian beta terbatas.
2. **Penyiapan Versi & AAB**: Mengonfigurasi penomoran versi (`versionName` & `versionCode`) dan membangun **Android App Bundle (AAB)** untuk track pengujian internal.
3. **Integrasi Crashlytics & Analytics**: Mengonfigurasi Firebase Crashlytics untuk menangkap error sinkron/asinkron serta mencatat event Analytics non-sensitif.
4. **Evaluasi Sinyal Rilis (*Triage*)**: Meninjau data *crash-free users*, stack trace, serta laporan tester untuk memutuskan apakah rilis dilanjutkan, ditahan, atau di-*rollback*.
5. **Penggunaan AI yang Bertanggung Jawab**: Menyaring data pribadi/sensitif sebelum menganalisis log dengan AI dan memverifikasi setiap hipotesis terhadap kode serta perangkat uji.

---

## 2. Memahami Alur Rilis dan Monitoring

### A. Dari CI ke Rilis Beta

Pipeline CI dari Minggu ke-13 menghasilkan artefak yang lolos verifikasi statis dan pengujian otomatis. Untuk mengujinya pada kelompok pengguna terbatas, kandidat rilis harus dapat ditelusuri (*traceable*) ke commit Git tertentu:

```mermaid
flowchart LR
    A["Commit Lolos CI (Format, Analyze, Test)"] --> B["Naikkan Build Number & Tag Kandidat"]
    B --> C["Build Release AAB (flutter build appbundle)"]
    C --> D["Distribusi Internal Track / App Distribution"]
    D --> E["Tester Instal & Uji Alur Utama"]
    E --> F["Telemetry: Crashlytics & Analytics"]
    F --> G{"Triage & Keputusan Rilis"}
    G -- "Stabil & Terverifikasi" --> H["Lanjutkan / Perluas Distribusi"]
    G -- "Ada Crash / Blocker" --> I["Tahan / Rollback, Reproduksi & Perbaiki"]
```

### B. Perbandingan Track Pengujian & Jalur Alternatif

| Aspek | Google Play Internal Testing | Firebase App Distribution |
|---|---|---|
| **Audiens & Akses** | Hingga 100 tester terundang via daftar email atau grup Google | Tester privat terundang via email dengan integrasi konsol Firebase |
| **Format Artefak** | **AAB** (*Android App Bundle*) — format wajib Google Play | **APK** atau **AAB** (terintegrasi dengan Play internal app sharing) |
| **Kecepatan Distribusi** | Sangat cepat (umumnya tersedia beberapa menit tanpa review penuh publik) | Langsung dikirim ke email tester setelah unggah selesai |
| **Kapan Digunakan** | Jika akun Google Play Developer Console aktif dan siap untuk alur Play Store | Alternatif privat yang sah apabila akun Play Console belum tersedia |
| **Catatan Keamanan** | Tetap berstatus rilis aplikasi; lindungi *signing key*, gunakan tester terbatas, dan jangan memakai data produksi | Tetap wajib mencatat versi/build, daftar tester, serta bukti uji dengan data yang disamarkan |

---

## 3. Menyiapkan Kandidat Rilis

### A. Catatan Versi & Traceability Kandidat
Pada [`campus_notify/pubspec.yaml`](campus_notify/pubspec.yaml#L19), versi kandidat beta dinaikkan mengikuti skema *Semantic Versioning* dari rilis Week 13 (`1.3.0+13`) menjadi:

```yaml
version: 1.4.0+14
```
* **`versionName` (`1.4.0`)**: Minor release untuk penambahan kapabilitas pemantauan pasca-rilis (Crashlytics & Analytics).
* **`versionCode` / Build Number (`14`)**: Nilai integer inkremental yang wajib naik setiap kali artefak AAB diunggah ke Google Play Console.

### B. Pemeriksaan Pra-Build & Konfigurasi Workflow AAB
Workflow CI khusus kandidat rilis Week 14 disiapkan pada [`.github/workflows/week14-beta-release.yml`](../.github/workflows/week14-beta-release.yml) dengan gerbang kualitas berurutan:
1. `flutter pub get`
2. `dart format --output=none --set-exit-if-changed .` → **Lulus lokal** (`Formatted 48 files (0 changed) in 1.11 seconds`)
3. `flutter analyze --fatal-infos` *(dijalankan penuh di runner `ubuntu-latest` CI; di mesin lokal Windows ini proses analyzer mengalami hang sehingga verifikasi statis disandarkan pada runner CI)*
4. `flutter test --no-pub` → **Lulus lokal** (`00:05 +41: All tests passed!`)
5. `flutter build appbundle --release --android-skip-build-dependency-validation` → Menghasilkan AAB pada `build/app/outputs/bundle/release/app-release.aab` dan mengunggahnya sebagai artefak privat `campus-notify-v1.4.0-14-aab`.

> **Catatan Signing & Keamanan**: `android/app/build.gradle.kts` saat ini masih menggunakan `signingConfigs.getByName("debug")` untuk demonstrasi lokal/CI. Untuk unggahan Play Console produksi nyata, konfigurasi wajib diganti ke `key.properties` + keystore rilis yang disuntikkan melalui *GitHub Actions Secrets* (tidak pernah disimpan ke repository Git).

---

## 4. Mendistribusikan Melalui Pengujian Internal

### A. Alur Distribusi (Play Console & Alternatif Firebase App Distribution)
Prosedur lengkap distribusi internal terdokumentasi pada [`docs/internal-testing-guide.md`](docs/internal-testing-guide.md), mencakup:
1. **Google Play Console (Internal Testing Track)**: Konfigurasi daftar email tester terbatas, unggah AAB `1.4.0+14`, tinjauan peringatan Play Console, dan pembagian *opt-in link* secara privat.
2. **Alternatif Distribusi Privat (Firebase App Distribution)**: Mekanisme cadangan apabila akun Google Play Developer belum aktif, menggunakan Firebase App Distribution untuk mengirimkan build uji ke grup tester privat (`polinema-internal-qa`).

### B. Standar Pencatatan Bukti & Perlindungan Data Tester
* Setiap skenario uji wajib mencatat **versi/build (`1.4.0+14`)**, **model perangkat & versi OS**, **langkah reproduksi**, **hasil yang diharapkan vs hasil aktual**, serta **bukti yang disamarkan**.
* Tester **dilarang** memakai akun/data produksi asli maupun mengirimkan kredensial, token sesi, atau identitas pribadi ke dalam laporan uji.

> **Status & Keterbatasan Akses Layanan**: Pada lingkungan pengembangan saat ini, akun Google Play Developer Console berbayar dan sesi interaktif distribusi ke perangkat tester eksternal belum tersedia untuk dijalankan langsung. Oleh karena itu, seluruh protokol distribusi dan skenario verifikasi didokumentasikan secara transparan tanpa menyertakan tangkapan layar dashboard Play Console palsu.

---

## 5. Mengumpulkan Crash dan Event Analytics

### A. Konfigurasi Firebase Crashlytics & Analytics
1. **Dependensi (`pubspec.yaml`)**: Ditambahkan `firebase_crashlytics: ^5.4.1` dan `firebase_analytics: ^12.6.1`.
2. **Konfigurasi Gradle Android**:
   * [`android/settings.gradle.kts`](campus_notify/android/settings.gradle.kts#L25): mendaftarkan `id("com.google.firebase.crashlytics") version "3.0.8" apply false`.
   * [`android/app/build.gradle.kts`](campus_notify/android/app/build.gradle.kts#L6): menerapkan `id("com.google.firebase.crashlytics")` bersama `com.google.gms.google-services`.
3. **Global Error Handler (`lib/main.dart`)**:
   Setelah `Firebase.initializeApp()` selesai pada aplikasi non-web, error Flutter framework dan error asinkron global diteruskan langsung ke Crashlytics:
   ```dart
   FlutterError.onError =
       FirebaseCrashlytics.instance.recordFlutterFatalError;
   PlatformDispatcher.instance.onError = (error, stack) {
     FirebaseCrashlytics.instance.recordError(
       error,
       stack,
       fatal: true,
     );
     return true;
   };
   ```

### B. Abstraksi Telemetry & Katalog Event Non-Sensitif
Implementasi dipisahkan melalui antarmuka `TelemetryService` pada [`lib/core/monitoring/telemetry_service.dart`](campus_notify/lib/core/monitoring/telemetry_service.dart) dan `telemetryServiceProvider` di [`lib/core/providers.dart`](campus_notify/lib/core/providers.dart) agar widget dapat diuji deterministik tanpa ketergantungan jaringan Firebase nyata.

| Nama Event / Aksi | Parameter | Arti & Tujuan Evaluasi | Aturan Privasi |
|---|---|---|---|
| `beta_feedback_sent` | `screen_name: 'home'` | Mengukur berapa kali tester memicu sinyal umpan balik beta dari beranda | Tanpa isi formulir, email, NIM, atau token |
| `recordNonFatalError` | `reason: 'Verifikasi Crashlytics non-fatal dari layar home'` | Memvalidasi pengiriman error non-fatal sintetis ke dashboard Crashlytics | Pesan disaring otomatis via `LogSanitizer` |
| `triggerTestCrash` | *(Hanya `kDebugMode`)* | Tombol khusus build debug untuk memverifikasi alur crash fatal di perangkat uji | Tersembunyi otomatis di mode release |

---

## 6. Menguji Telemetry dan Mengambil Keputusan Rilis

### A. Verifikasi Telemetry & Cakupan Kode
Pengujian otomatis lokal dijalankan melalui `flutter test --no-pub --coverage`:
* **Hasil Eksekusi**: **`00:04 +45: All tests passed!`** (seluruh 45 test case lulus, termasuk 4 test baru untuk `LogSanitizer` dan `BetaMonitoringCard` dengan `FakeTelemetryService`).
* **Cakupan Kode (`coverage/lcov.info`)**:
  * Total keseluruhan project: **`447 / 943` baris (`47.4%`)**.
  * `lib/pages/home_page.dart`: **`60 / 73` baris**.
  * `lib/core/monitoring/telemetry_service.dart`: **`25 / 39` baris** (seluruh jalur `LogSanitizer` tercakup penuh; pemanggilan SDK native `FirebaseAnalytics` & `FirebaseCrashlytics` hanya dieksekusi di perangkat nyata/emulator).
* **Status Verifikasi**:
  * **GitHub Actions CI (`Week 14 Beta Release Candidate #2`)**: **Lulus (`6m 5s`)** — mencakup `dart format` (`0s`), `flutter analyze --fatal-infos` (`8s`), `flutter test --coverage` (`19s`), `Build Android App Bundle` (`4m 55s`), dan `Upload Beta Candidate AAB` (`4s`).
  * **Kendala Mesin Lokal**: Eksekusi `flutter build appbundle --release` dan `flutter analyze` di mesin Windows lokal sempat mengalami *hang*, sehingga verifikasi penuh diselesaikan di runner Linux GitHub Actions.

### B. Pemantauan Sinyal, Triage, dan Keputusan Rilis
Data dashboard (seperti persentase *crash-free users/sessions* dan tren event) diperlakukan sebagai **sinyal awal**, bukan bukti tunggal akar masalah:

| Kondisi Sinyal Rilis | Tindakan & Keputusan | Penanggung Jawab & Tindak Lanjut |
|---|---|---|
| *Crash-free sessions* tinggi, event `beta_feedback_sent` masuk wajar, error non-fatal 0/minor tanpa gangguan alur utama | **Lanjutkan** perluasan kelompok tester beta secara bertahap | Release Coordinator mencatat metrik baseline di `docs/release-report.md` |
| Crash fatal baru pada alur utama (*Login*, *HomePage*, *Announcements*, *Tasks*) atau stack trace berulang pada banyak perangkat | **Tahan / Rollback** distribusi track internal segera | Developer mereproduksi bug, mencocokkan stack trace Crashlytics, memperbaiki kode, dan merilis `1.4.1+15` |

### C. Penggunaan AI secara Bertanggung Jawab pada Analisis Log
Sebelum log atau stack trace diberikan kepada AI untuk mencari hipotesis perbaikan:
1. Seluruh log disaring terlebih dahulu menggunakan [`LogSanitizer.sanitize()`](campus_notify/lib/core/monitoring/telemetry_service.dart) agar token `Bearer`, JWT, API key, email, parameter query URL privat, dan `user_id`/`nim`/`nik` terganti menjadi `[REDACTED_*]`.
2. Setiap hipotesis penyebab error dari AI **wajib** diverifikasi kembali terhadap baris kode aktual, ditambahkan unit/widget test regresinya, dan diuji ulang sebelum rilis berikutnya.

---

## 7. Tugas, Refleksi, dan Referensi

### A. Ringkasan Penyelesaian Tugas
| Tugas Codelab | Status | Lokasi Bukti / Catatan |
|---|---|---|
| 1. Siapkan kandidat beta (`1.4.0+14`, commit, AAB, pemeriksaan) | **Selesai & Lulus CI (`#2`, `6m 5s`)** | `pubspec.yaml` (`1.4.0+14`), commit `2a1577e`, workflow `.github/workflows/week14-beta-release.yml` |
| 2. Distribusi Internal testing / Firebase App Distribution | **Didokumentasikan (Akses Console belum tersedia)** | [`docs/internal-testing-guide.md`](docs/internal-testing-guide.md) & [`docs/release-report.md`](docs/release-report.md) |
| 3. Konfigurasi Crashlytics & Analytics non-sensitif | **Selesai & Teruji (Fake/Unit/Widget)** | [`telemetry_service.dart`](campus_notify/lib/core/monitoring/telemetry_service.dart), `lib/main.dart`, `lib/pages/home_page.dart` |
| 4. Buat `docs/release-report.md` | **Selesai** | [`docs/release-report.md`](docs/release-report.md) |
| 5. Catat penggunaan AI, log tersamar, & verifikasi saran AI | **Selesai** | [`docs/release-report.md`](docs/release-report.md) & `LogSanitizer` |

| GitHub Actions CI & AAB Build Success (`#2`) | Verifikasi Test Suite & Coverage (`1.4.0+14`) | Verifikasi `TelemetryService` & `LogSanitizer` |
|:---:|:---:|:---:|
| ![GitHub Actions AAB Build](screenshot/github-actions-aab-success.png) | ![Beta Candidate Tests](screenshot/beta-candidate-tests.png) | ![Telemetry Sanitization Checks](screenshot/telemetry-sanitization-checks.png) |

---

### B. Refleksi Akademik

#### 1. Bukti apa yang diperlukan sebelum memperluas distribusi beta?
> **Jawaban**:  
> Sebelum menambah jumlah tester atau memperluas track distribusi, tim perlu memiliki bukti objektif berupa: persentase *crash-free users/sessions* yang tinggi dan stabil pada kelompok penguji awal, zero error fatal baru pada alur inti (*login*, *home*, *announcements*, *tasks*), verifikasi bahwa event Analytics masuk dengan versi/build number (`1.4.0+14`) yang sesuai, serta laporan uji manual dari perangkat fisik yang mencakup model perangkat, versi OS, dan langkah reproduksi yang sudah lolos.

#### 2. Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?
> **Jawaban**:  
> Keputusan dibuat dengan menggabungkan sinyal kuantitatif dashboard dan reproduksi teknis. Rilis **dilanjutkan** jika metrik stabil dan tidak ada bug pemblokir (*blocker*) pada alur utama. Sebaliknya, rilis langsung **ditahan atau di-*rollback*** apabila muncul crash berulang pada alur penting, error yang berdampak ke banyak pengguna atau berisiko pada keamanan/data, serta apabila stack trace Crashlytics dan laporan tester berhasil direproduksi sebagai regresi fungsional.

#### 3. Data apa yang tidak perlu dikirim ke layanan monitoring?
> **Jawaban**:  
> Layanan monitoring (Crashlytics maupun Analytics) dan AI **tidak boleh** menerima data pribadi maupun rahasia operasional, antara lain: alamat email lengkap, NIM/NIK/ID pengguna mentah, isi teks formulir atau chat pengguna, kata sandi, token autentikasi (`Bearer`, JWT, FCM token lengkap), API key privat, serta URL backend internal yang mengandung parameter sensitif di query string. Hanya nama aksi/fitur, nama layar, jenis error, dan stack trace tersamar yang diperlukan untuk diagnosis.

---

### C. Referensi Pendukung
* [Slide Minggu 14: Deployment dan Monitoring (Indonesia)](https://jti-polinema.github.io/flutter-codelab/00-slides/Week_14_Deployment_Monitoring.html)
* [Flutter: Build and release an Android app](https://docs.flutter.dev/deployment/android)
* [Google Play: Internal testing](https://support.google.com/googleplay/android-developer/answer/9845334)
* [Firebase Crashlytics for Flutter](https://firebase.google.com/docs/crashlytics/flutter/get-started)
* [Firebase Analytics for Flutter](https://firebase.google.com/docs/analytics/get-started?platform=flutter)
* [Firebase App Distribution](https://firebase.google.com/docs/app-distribution)
