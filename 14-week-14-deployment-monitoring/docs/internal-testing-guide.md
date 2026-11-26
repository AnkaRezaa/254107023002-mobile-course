# Panduan Distribusi Pengujian Internal (`Campus Notify v1.4.0+14`)

Dokumen ini menjadi acuan operasional distribusi kandidat beta **Campus Notify** kepada kelompok penguji terbatas (*internal testers*).

## 1. Jalur Utama: Google Play Console (Internal Testing Track)

1. Buka [Google Play Console](https://play.google.com/console) lalu pilih aplikasi **Campus Notify** (`com.example.campus_notify` — ganti `applicationId` ke domain unik sebelum rilis publik).
2. Masuk ke menu **Testing → Internal testing**.
3. Pada tab **Testers**, buat atau pilih daftar email tester terbatas (maksimal 100 penguji internal / tim pengembang).
4. Klik **Create new release**:
   * Unggah file **AAB** (`build/app/outputs/bundle/release/app-release.aab`) yang telah ditandatangani dengan upload key resmi (Play App Signing).
   * Isi **Release name**: `1.4.0 (14)`.
   * Isi **Release notes** (ubah/batasi cakupan fitur uji beta).
5. Tinjau seluruh peringatan (*warnings*) atau error dari Pre-launch/Bundle checks Play Console.
6. Klik **Save** lalu **Rollout to Internal testing**, dan bagikan **Opt-in URL** **hanya** kepada email tester yang terdaftar.

## 2. Jalur Alternatif Privat: Firebase App Distribution

Apabila akun Google Play Developer Console tidak tersedia:
1. Pastikan **Firebase App Distribution** diaktifkan pada project Firebase `mobile-apps-43c15`.
2. Siapkan grup tester privat (misal `polinema-internal-qa`) yang berisi email pengajar dan tim penguji.
3. Unggah paket build rilis (`app-release.apk` atau `app-release.aab` via Play linking) melalui Firebase Console atau CLI:
   ```bash
   firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
     --app 1:102070734021:android:9b8d87b231a8a24c8a74ac \
     --groups "polinema-internal-qa" \
     --release-notes "Kandidat Beta 1.4.0+14: Crashlytics & Analytics non-sensitif"
   ```
4. Catat tanggal unggah, daftar email tester (disamarkan di laporan publik), serta bukti instalasi dari perangkat tester.

## 3. Protokol Pelaporan & Penyamaran Bukti Tester

Setiap laporan uji yang dikumpulkan dari tester **wajib** memuat poin berikut dan bebas dari data pribadi/produksi:

| Field Laporan | Aturan Pengisian | Contoh Aman |
|---|---|---|
| **Versi / Build** | Cantumkan `versionName+versionCode` | `1.4.0+14` |
| **Perangkat & OS** | Model perangkat dan versi Android | `Xiaomi Redmi Note 11 / Android 13` |
| **Alur yang Diuji** | Nama layar & aksi spesifik | `HomePage -> Kirim Beta Feedback` |
| **Langkah Reproduksi** | Urutan langkah bernomor | `1. Buka Home, 2. Tap tombol Kirim Sinyal Beta` |
| **Hasil Diharapkan** | Perilaku sesuai spesifikasi | `Muncul konfirmasi event terkirim tanpa error` |
| **Hasil Aktual** | Perilaku yang benar-benar terjadi | `Event tercatat / error tertangkap Crashlytics` |
| **Sanitasi Bukti** | Sensor email, NIM lengkap, token FCM, API key | `user***@polinema.ac.id`, `fcm_token: [REDACTED]` |
