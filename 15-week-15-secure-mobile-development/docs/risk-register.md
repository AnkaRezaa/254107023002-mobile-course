# Risk Register — campus_notify (Week 15)

Register ini mencatat risiko yang **tersisa setelah hardening**, keputusan penanganan,
dan alasan penerimaan risiko. Skor memakai Likelihood (L) × Impact (I) dengan skala
1–5: **Rendah** 1–4, **Sedang** 5–9, **Tinggi** 10–16, **Kritis** 17–25.

- **Pemilik risiko**: mahasiswa (Muhammad Anka Reza / 254107023002) sebagai pengembang.
- **Tanggal review**: 9 Desember 2026.
- **Rujukan temuan**: [`security-review.md`](security-review.md).
- **Prinsip**: risiko yang tidak dapat dimitigasi minggu ini dicatat jujur, bukan
  diklaim selesai. Tidak ada data atau kredensial produksi yang digunakan.

## 1. Ringkasan keputusan

| ID | Risiko residual | Skor residual | Keputusan |
|---|---|---|---|
| R-01 | Certificate pinning belum aktif | 6 (Sedang) | **Terima sementara** + mitigasi TLS |
| R-02 | Keystore produksi belum tersedia | 8 (Sedang) | **Terima untuk demo lokal**, blokir distribusi |
| R-03 | Dependensi usang/retracted | 6 (Sedang) | **Terima sementara**, jadwalkan upgrade |
| R-04 | Backend masih mock; otorisasi server belum diuji | 8 (Sedang) | **Terima sebagai batas lingkup** |
| R-05 | Uji dinamis perangkat belum lengkap | 3 (Rendah) | **Selesai** — bukti di `screenshots/` |
| R-06 | API key AI tetap berada di klien | 9 (Sedang) | **Terima**, rekomendasi backend proxy |
| R-07 | Build debug mengizinkan screenshot/log | 4 (Rendah) | **Terima** (hanya pengembangan) |
| R-08 | `google-services.json` berada di repo | 3 (Rendah) | **Terima** (konfigurasi klien) |
| R-09 | Kepatuhan UU PDP untuk data nyata belum diaudit | 6 (Sedang) | **Terima sebagai batas lingkup** |

## 2. Detail risiko

### R-01 — Certificate pinning belum aktif

- **Terkait**: T-16; SEC-007.
- **Kondisi**: Aplikasi memercayai CA sistem dan menolak cleartext, tetapi belum
  mem-pin sertifikat/CA backend. Backend nyata belum tersedia; tidak ada sertifikat,
  backup pin, atau prosedur rotasi yang dapat diuji.
- **Inherent**: L=2, I=5 → **10 (Tinggi)**. **Residual**: L=2, I=3 → **6 (Sedang)**.
- **Alasan menerima**: Pinning tanpa rencana rotasi dapat membuat seluruh pengguna
  kehilangan akses saat sertifikat berganti. Mengaktifkan pinning dengan sertifikat
  palsu/self-signed hanya memberi rasa aman dan berisiko *lockout*. Kontrol yang sudah
  aktif (HTTPS wajib, cleartext ditolak, CA sistem) menurunkan dampak MITM.
- **Rencana**: Setelah backend dan pemilik sertifikat tersedia, tambahkan minimal dua
  pin (utama + backup), uji jalur gagal, dan dokumentasikan masa berlaku/rotasi.
- **Review**: sebelum rilis produksi.

### R-02 — Keystore produksi belum tersedia

- **Terkait**: SEC-008.
- **Kondisi**: Pemeriksaan hanya menemukan `C:\Users\Pongo\.android\debug.keystore`.
  Tidak ada `android/key.properties`, `*.jks`, atau `*.keystore` produksi. Gradle
  memakai debug signing sebagai fallback agar build lokal tetap berjalan. Build release
  lokal berhasil, dan `apksigner` mengonfirmasi sertifikat `CN=Android Debug`.
- **Inherent**: L=3, I=5 → **15 (Tinggi)**. **Residual**: L=2, I=4 → **8 (Sedang)**.
- **Alasan menerima**: Kebutuhan praktikum lokal/CI dapat dipenuhi debug signing;
  keystore produksi tidak boleh dibuat asal-asalan atau dibagikan. Artefak dengan debug
  key **tidak boleh** diunggah ke Play Store/App Distribution publik.
- **Rencana**: Buat keystore produksi di mesin aman, isi `android/key.properties`
  (lihat `android/key.properties.example`), simpan password di CI secret, dan verifikasi
  fingerprint sertifikat sebelum distribusi.
- **Review**: sebelum unggah ke toko/distribusi.

### R-03 — Dependensi usang, discontinued, dan retracted

- **Terkait**: SEC-015.
- **Kondisi**: `flutter pub outdated` melaporkan 26 dependensi terkunci versi lama;
  `flutter_secure_storage_macos` dan `js` discontinued; `jni_flutter 1.0.4` retracted
  (transitif via `path_provider_android`); `record` memakai override
  `record_platform_interface 1.1.0`.
- **Inherent**: L=3, I=3 → **9 (Sedang)**. **Residual**: L=2, I=3 → **6 (Sedang)**.
- **Alasan menerima**: Upgrade besar (`flutter_secure_storage` 9 → 11, `record` 5 → 6)
  berpotensi mengubah API dan memerlukan regresi pada perangkat. Melakukan upgrade
  tanpa perangkat uji justru menambah risiko regresi fungsional.
- **Rencana**: Sprint berikutnya: upgrade bertahap, jalankan `flutter test`,
  `flutter analyze`, build release, dan uji perangkat. Prioritaskan `jni_flutter`
  retracted dan paket yang discontinued.
- **Review**: 2 minggu / sebelum rilis produksi.

### R-04 — Backend mock dan otorisasi server belum diuji

- **Terkait**: M3; SEC-012.
- **Kondisi**: Endpoint `https://example-campus-api.test` adalah mock. Tidak ada
  backend nyata untuk menguji IDOR, rate limiting, validasi input server, pencabutan
  refresh token, atau audit log.
- **Inherent**: L=4, I=5 → **20 (Kritis)**. **Residual**: L=2, I=4 → **8 (Sedang)**.
- **Alasan menerima**: Di luar kendali aplikasi klien dan di luar ruang lingkup praktikum.
  Klien tidak boleh dianggap sebagai penegak otorisasi.
- **Rencana**: Saat backend tersedia, uji akses objek milik pengguna lain, token
  kedaluwarsa/dicabut, dan rate limiting. Semua keputusan otorisasi harus di server.
- **Review**: saat integrasi backend nyata.

### R-05 — Uji dinamis perangkat belum lengkap

- **Terkait**: seluruh temuan yang membutuhkan perangkat.
- **Kondisi**: Verifikasi otomatis (66 test, analyze, secret scan) lulus. Pemeriksaan
  `run-as`, `logcat`, dan `FLAG_SECURE` sudah dijalankan pada perangkat Android fisik
  Redmi 2201117TY (Android 11/API 30) pada 9 Desember 2026. Nilai token di `shared_prefs`
  hanya berupa ciphertext, tidak ada token plaintext pada logcat saat aplikasi dibuka,
  dan `screencap` build release menghasilkan gambar hitam penuh dengan flag `SECURE`
  aktif. Bukti tersamarkan ada di [`../screenshots/`](../screenshots/), log di
  [`evidence/`](evidence/).
- **Inherent**: L=3, I=3 → **9 (Sedang)**. **Residual**: L=1, I=3 → **3 (Rendah)**.
- **Alasan menerima**: Seluruh verifikasi perangkat yang direncanakan untuk praktikum
  sudah dijalankan. Pengiriman push FCM nyata belum diuji karena tidak ada pengirim
  notifikasi, sehingga redaksi payload saat benar-benar diterima masih terbuka.
- **Rencana**: Uji `logcat` dengan payload FCM nyata saat pengirim tersedia; ulangi
  verifikasi dengan keystore produksi sebelum distribusi.
- **Status**: **Selesai untuk lingkup praktikum** — lihat
  [`verification.md`](verification.md).

### R-06 — API key AI tetap berada di klien

- **Terkait**: SEC-003, SEC-011.
- **Kondisi**: Key tidak lagi di URL/log dan disimpan di secure storage, tetapi aplikasi
  yang memanggil Gemini langsung tetap harus memegang key. Key dapat diekstrak dari
  memori/perangkat yang di-root atau dari build yang dimodifikasi.
- **Inherent**: L=3, I=5 → **15 (Tinggi)**. **Residual**: L=3, I=3 → **9 (Sedang)**.
- **Alasan menerima**: Arsitektur saat ini adalah aplikasi demo tanpa backend perantara.
  Secure storage + header + redaksi log menurunkan risiko kebocoran pasif, tetapi tidak
  menghilangkan risiko perangkat yang disusupi.
- **Rencana**: Pindahkan panggilan AI ke backend kampus; terbitkan token berumur pendek
  dengan scope terbatas; rotasi key bila dicurigai bocor.
- **Review**: sebelum produksi.

### R-07 — Build debug mengizinkan screenshot dan log

- **Terkait**: SEC-004, SEC-005, SEC-010.
- **Kondisi**: `safeLog` aktif di debug dan `FLAG_SECURE` tidak dipasang di debug agar
  bukti praktikum dapat diambil.
- **Inherent**: L=2, I=2 → **4 (Rendah)**. **Residual**: **4 (Rendah)**.
- **Alasan menerima**: Hanya untuk pengembangan; build release menonaktifkan log aman
  dan memasang `FLAG_SECURE`.
- **Rencana**: Jangan bagikan build debug ke pengguna luar; hapus data uji setelah demo.
- **Review**: setiap rilis.

### R-08 — `google-services.json` berada di repositori

- **Terkait**: manajemen konfigurasi Firebase.
- **Kondisi**: `android/app/google-services.json` berisi konfigurasi klien Firebase
  (project ID, API key klien, application ID), bukan service-account key.
- **Inherent**: L=2, I=2 → **4 (Rendah)**. **Residual**: **3 (Rendah)**.
- **Alasan menerima**: Konfigurasi ini memang dibutuhkan saat build dan bukan secret
  server. Penyalahgunaan dibatasi oleh aturan Firebase/Google Cloud (API restriction,
  App Check, security rules).
- **Rencana**: Batasi API key di Google Cloud Console, aktifkan App Check, dan jangan
  pernah commit service-account JSON/private key.
- **Review**: saat produksi.

### R-09 — Kepatuhan UU PDP untuk data nyata belum diaudit

- **Terkait**: M6.
- **Kondisi**: Aplikasi hanya diuji dengan data contoh. Belum ada analisis retensi,
  dasar pemrosesan, hak subjek data, atau perjanjian pengolahan data untuk data mahasiswa
  nyata.
- **Inherent**: L=3, I=4 → **12 (Tinggi)**. **Residual**: L=2, I=3 → **6 (Sedang)**.
- **Alasan menerima**: Praktikum menggunakan data uji; kepatuhan penuh memerlukan
  kebijakan institusi dan kajian hukum.
- **Rencana**: Sebelum memakai data nyata, lakukan data protection impact assessment,
  tetapkan retensi, dan sediakan mekanisme penghapusan/persetujuan.
- **Review**: sebelum pilot dengan pengguna nyata.

## 3. Risiko yang sudah dimitigasi

Risiko berikut tidak lagi diterima sebagai residual karena kontrol dan verifikasinya
sudah tersedia:

| Risiko awal | Kontrol | Bukti |
|---|---|---|
| Token disimpan dengan opsi default | Secure storage terpusat | SEC-001, `token_store_test` |
| Logout tidak mengarah ke login | Satu stack auth + router sinkron | SEC-002, `logout_redirect_test` |
| API key di URL | Header + `AppConfig` | SEC-003, `ai_service_test` |
| Payload FCM di log | `safeLog` + `LogSanitizer` | SEC-004, `log_sanitizer_test` |
| Token disalin ke clipboard | Tombol dihapus, UI tersamar | SEC-005, `home_token_card_test` |
| Backup/cleartext terbuka | Manifest + network security config | SEC-006/007, `android_config_test` |
| Release tanpa R8/obfuscation | Minify/shrink + ProGuard | SEC-009, build |
| Screenshot bebas | `FLAG_SECURE` release | SEC-010, `android_config_test` |
| Error AI membocorkan detail | Pemetaan status + sanitasi | SEC-011, `ai_service_test` |
| Token mock memuat email | Token acak `Random.secure()` | SEC-012, `auth_negative_test` |
| Regresi keamanan tidak terdeteksi | 21 test keamanan + secret scan | SEC-014, laporan test |

## 4. Rencana verifikasi ulang

| Waktu | Tindakan | Penanggung jawab |
|---|---|---|
| 9 Desember 2026 (selesai) | Checklist perangkat manual + screenshot | Mahasiswa |
| Sebelum distribusi | Keystore produksi + verifikasi fingerprint | Mahasiswa |
| Sprint berikutnya | Upgrade dependensi + regresi | Mahasiswa |
| Saat backend tersedia | Uji otorisasi server, pinning, rotasi token | Mahasiswa + backend |
| Sebelum data nyata | Kajian UU PDP + kebijakan retensi | Institusi |

## 5. Pernyataan penerimaan

Saya menerima risiko residual R-01 sampai R-09 dengan batasan dan justifikasi di atas.
Risiko ini tidak boleh dianggap hilang; statusnya wajib ditinjau ulang pada tanggal
review yang tercantum. Artefak dengan debug signing (R-02) tidak boleh didistribusikan
sebagai produk produksi.

- **Nama**: Muhammad Anka Reza
- **NIM**: 254107023002
- **Tanggal**: 9 Desember 2026