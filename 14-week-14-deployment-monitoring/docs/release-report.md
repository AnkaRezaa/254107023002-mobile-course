# Laporan Kandidat Rilis Beta (`Campus Notify v1.4.0+14`)

* **Versi / Build Number**: `1.4.0+14` (`versionName: 1.4.0`, `versionCode: 14`)
* **Commit Implementasi Kode & Telemetry**: `2a1577e` (`week 14: Mengumpulkan crash dan event Analytics`)
* **Target Artefak AAB**: `14-week-14-deployment-monitoring/campus_notify/build/app/outputs/bundle/release/app-release.aab`
* **Workflow CI/CD**: [`.github/workflows/week14-beta-release.yml`](../../.github/workflows/week14-beta-release.yml) (Run `#2` — **Success**, 6m 5s)

---

## 1. Status Distribusi & Keterbatasan Layanan

* **Status saat ini**: **AAB Kandidat Rilis Terbangun via CI (`Week 14 Beta Release Candidate #2` — Success); Menunggu Uji Perangkat & Distribusi Track**.
* **Keterbatasan Layanan**:
  1. Akun **Google Play Developer Console** berbayar dan sesi unggah interaktif ke **Firebase App Distribution** belum tersedia pada lingkungan eksekusi saat ini.
  2. Eksekusi `flutter analyze --fatal-infos` dan `flutter build appbundle --release` di mesin Windows lokal sempat mengalami *hang*, namun keduanya **telah berhasil dijalankan dan lulus 100% di runner Linux GitHub Actions (`ubuntu-latest`)** pada Run `#2` (total durasi `6m 5s`, `Build Android App Bundle` `4m 55s`, artefak `campus-notify-v1.4.0-14-aab` terunggah).
  3. Sesuai ketentuan tugas, **tidak ada bukti tangkapan layar dashboard Play Console maupun Firebase Console palsu** yang dibuat pada laporan ini.

Panduan distribusi internal dan format pencatatan bukti tester terdokumentasi di [`docs/internal-testing-guide.md`](internal-testing-guide.md).

---

## 2. Hasil Uji Terverifikasi (Lokal & GitHub Actions CI)

| Pemeriksaan | Lingkungan | Perintah / Step | Hasil Teramati |
|---|---|---|---|
| **Format Kode** | Lokal & CI | `dart format --output=none --set-exit-if-changed .` | **Lulus** — `Formatted 50 files (0 changed)` |
| **Static Analysis** | GitHub Actions (`#2`) | `flutter analyze --fatal-infos` | **Lulus (`8s`)** — 0 issues |
| **Unit & Widget Tests** | Lokal & GitHub Actions (`#2`) | `flutter test --coverage` | **Lulus (`19s` di CI; `45/45` tests passed)** |
| **Build Release AAB** | GitHub Actions (`#2`) | `flutter build appbundle --release --android-skip-build-dependency-validation` | **Lulus (`4m 55s`)** & artefak `campus-notify-v1.4.0-14-aab` terunggah |
| **Cakupan Kode** | Lokal (`lcov.info`) | `flutter test --no-pub --coverage` | `447 / 943` baris (`47.4%` keseluruhan; `60/73` pada `home_page.dart`, `25/39` pada `telemetry_service.dart`) |
| **Telemetry & Privacy** | Lokal | `test/telemetry_service_test.dart` | 4/4 skenario lulus (`LogSanitizer` 100%, `beta_feedback_sent`, non-fatal `StateError`) |

![GitHub Actions Week 14 AAB Build Success](../screenshot/github-actions-aab-success.png)

---

## 3. Temuan, Dampak, dan Keputusan Rilis

* **Temuan 1 (Konfigurasi Signing)**: `android/app/build.gradle.kts` masih memakai `signingConfigs.getByName("debug")` untuk kelancaran uji lokal/CI.
  * *Dampak*: AAB ini belum dapat diunggah langsung ke Play Console produksi sebelum diganti dengan upload key resmi.
* **Temuan 2 (Keterbatasan Verifikasi SDK Native)**: Pemanggilan langsung `FirebaseAnalytics.instance` dan `FirebaseCrashlytics.instance` divalidasi melalui kontrak `TelemetryService` + `FakeTelemetryService`, sehingga verifikasi end-to-end pengiriman paket jaringan ke Firebase Console tetap wajib dijalankan pada perangkat Android fisik.
* **Keputusan Rilis**: **Tahan perluasan distribusi publik**. Workflow CI `week14-beta-release.yml` telah lulus verifikasi statis, unit/widget test, dan build AAB. Lanjutkan distribusi internal terbatas hanya setelah:
  1. Signing rilis menggunakan upload key privat (disimpan di GitHub Secrets, bukan repo).
  2. Pengujian fisik minimal 1 perangkat Android membuktikan event `beta_feedback_sent` dan 1 error non-fatal muncul di dashboard Firebase tanpa membawa PII.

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
1. Unduh artefak `campus-notify-v1.4.0-14-aab` dari GitHub Actions Run `#2` untuk arsip rilis internal.
2. Jalankan build di perangkat Android uji (`flutter run`) dan picu tombol **Kirim Beta Feedback** serta **Uji Non-Fatal Error** di `HomePage`, lalu verifikasi di dashboard Firebase Analytics & Crashlytics.
3. Setelah bukti perangkat & dashboard lengkap, perbarui tabel hasil aktual lalu mulai distribusi ke kelompok tester privat.
