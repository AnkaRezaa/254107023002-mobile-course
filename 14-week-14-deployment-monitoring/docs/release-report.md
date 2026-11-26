# Laporan Kandidat Rilis Beta (`Campus Notify v1.4.0+14`)

* **Versi / Build Number**: `1.4.0+14` (`versionName: 1.4.0`, `versionCode: 14`)
* **Commit Implementasi Kode & Telemetry**: `ea930b5` (`week 14: Mengumpulkan crash dan event Analytics`)
* **Target Artefak AAB**: `14-week-14-deployment-monitoring/campus_notify/build/app/outputs/bundle/release/app-release.aab`
* **Workflow CI/CD**: [`.github/workflows/week14-beta-release.yml`](../../.github/workflows/week14-beta-release.yml)

---

## 1. Status Distribusi & Keterbatasan Layanan

* **Status saat ini**: **Kandidat Siap Uji Terbatas (*Pre-Distribution / Alternative Demonstration*)**.
* **Keterbatasan Layanan**:
  1. Akun **Google Play Developer Console** dan sesi unggah interaktif ke **Firebase App Distribution** belum tersedia di lingkungan eksekusi saat ini.
  2. Kompilasi lokal `flutter build appbundle --release` pada mesin Windows runner mengalami *hang* pada Gradle (`Running Gradle task 'bundleRelease'`), dan `flutter analyze --fatal-infos` juga mengalami *hang* di runner lokal Windows, sehingga eksekusi penuh dialihkan ke workflow CI `ubuntu-latest` ([`week14-beta-release.yml`](../../.github/workflows/week14-beta-release.yml)) atau terminal lokal pengembang.
  3. Sesuai ketentuan tugas, **tidak ada bukti tangkapan layar dashboard Play Console maupun Firebase Console palsu** yang dibuat pada laporan ini.

Panduan distribusi internal dan format pencatatan bukti tester terdokumentasi di [`docs/internal-testing-guide.md`](internal-testing-guide.md).

---

## 2. Hasil Uji Terverifikasi (Lokal)

| Pemeriksaan | Perintah | Hasil Teramati |
|---|---|---|
| **Format Kode** | `dart format --output=none --set-exit-if-changed .` | **Lulus** — `Formatted 50 files (0 changed) in 0.25 seconds` |
| **Unit & Widget Tests** | `flutter test --no-pub --coverage` | **Lulus** — `00:04 +45: All tests passed!` |
| **Cakupan Kode** | `coverage/lcov.info` | `447 / 943` baris (`47.4%` keseluruhan; `60/73` pada `home_page.dart`, `25/39` pada `telemetry_service.dart`) |
| **Telemetry & Privacy** | `test/telemetry_service_test.dart` | 4/4 skenario lulus (`LogSanitizer` 100%, `beta_feedback_sent`, non-fatal `StateError`) |

---

## 3. Temuan, Dampak, dan Keputusan Rilis

* **Temuan 1 (Konfigurasi Signing)**: `android/app/build.gradle.kts` masih memakai `signingConfigs.getByName("debug")` untuk kelancaran uji lokal/CI.
  * *Dampak*: AAB ini belum dapat diunggah langsung ke Play Console produksi sebelum diganti dengan upload key resmi.
* **Temuan 2 (Keterbatasan Verifikasi SDK Native)**: Pemanggilan langsung `FirebaseAnalytics.instance` dan `FirebaseCrashlytics.instance` divalidasi melalui kontrak `TelemetryService` + `FakeTelemetryService`, sehingga verifikasi end-to-end pengiriman paket jaringan ke Firebase Console tetap wajib dijalankan pada perangkat Android fisik.
* **Keputusan Rilis**: **Tahan perluasan distribusi**. Lanjutkan distribusi internal terbatas hanya setelah:
  1. Workflow CI `week14-beta-release.yml` selesai membangun `app-release.aab` dan lulus `flutter analyze --fatal-infos`.
  2. Signing rilis menggunakan upload key privat (disimpan di GitHub Secrets, bukan repo).
  3. Pengujian fisik minimal 1 perangkat Android membuktikan event `beta_feedback_sent` dan 1 error non-fatal muncul di dashboard Firebase tanpa membawa PII.

---

## 4. Catatan Penggunaan AI & Konteks Log yang Disamarkan

Dalam penyusunan modul monitoring dan analisis log, AI digunakan sebagai alat bantu verifikasi dengan aturan ketat **sanitasi log sebelum dikirim ke AI**:

### Contoh Konteks Log Sebelum vs Sesudah Sanitasi (`LogSanitizer.sanitize`)
* **Log Mentah (Dilarang Dikirim ke AI/Monitoring)**:
  ```text
  Gagal GET https://api.kampus.id/v1/user?token=abc123 oleh user_id=254107023002 email rezawalker02@gmail.com header Authorization: Bearer rahasiaToken123
  ```
* **Log Tersamar (Aman untuk AI & Telemetry)**:
  ```text
  Gagal GET https://api.kampus.id/v1/user?[REDACTED_QUERY] oleh user_id=[REDACTED_ID] email [REDACTED_EMAIL] header Authorization: Bearer [REDACTED_TOKEN]
  ```

### Cara Memverifikasi Saran AI
1. **Inspeksi Kode Sumber**: Memastikan implementasi `FlutterError.onError` dan `PlatformDispatcher.instance.onError` pada `lib/main.dart` serta dependensi Gradle `com.google.firebase.crashlytics` (`3.0.8`) sesuai dokumentasi FlutterFire.
2. **Pengujian Otomatis Regresi**: Menulis unit test `LogSanitizer` dan widget test `BetaMonitoringCard` di `test/telemetry_service_test.dart`, lalu memastikan seluruh `45/45` test lulus.
3. **Verifikasi Perangkat (Langkah Lanjutan)**: Menjalankan build di perangkat Android uji untuk memastikan sinyal telemetry benar-benar muncul pada konsol Firebase dengan versi `1.4.0+14`.

---

## 5. Langkah Berikutnya
1. Push branch `main` ke GitHub agar `.github/workflows/week14-beta-release.yml` menjalankan `flutter analyze --fatal-infos` dan membangun artefak AAB di runner Linux.
2. Jalankan build di perangkat Android uji (`flutter run`) dan picu tombol **Kirim Beta Feedback** serta **Uji Non-Fatal Error** di `HomePage`, lalu verifikasi di dashboard Firebase Analytics & Crashlytics.
3. Setelah bukti perangkat & dashboard lengkap, perbarui tabel hasil aktual lalu mulai distribusi ke kelompok tester privat.
