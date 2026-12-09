# Threat Model — campus_notify (Week 15)

Dokumen ini memetakan aset, aktor, permukaan serangan, dan kontrol keamanan aplikasi
`campus_notify` versi `1.4.0+14`. Threat model ini menjadi dasar untuk temuan pada
[`security-review.md`](security-review.md) dan keputusan risiko pada
[`risk-register.md`](risk-register.md).

- **Ruang lingkup**: aplikasi Flutter Android/iOS, penyimpanan lokal, komunikasi ke
  backend kampus (mock `https://example-campus-api.test`), Firebase Cloud Messaging,
  Firebase Crashlytics/Analytics, serta integrasi Gemini API.
- **Di luar ruang lingkup**: keamanan infrastruktur backend kampus, konfigurasi
  Firebase Console, keamanan perangkat fisik, dan audit kriptografi pustaka pihak ketiga.
- **Batas etika**: seluruh pengujian dilakukan pada aplikasi milik sendiri dengan data
  uji. Tidak ada pemindaian layanan pihak lain dan tidak ada kredensial produksi yang
  digunakan.

## 1. Empat pertanyaan dasar

1. **Apa yang dilindungi?** Token sesi, API key AI, token perangkat FCM, data akademik
   pengguna, isi percakapan AI, dan integritas artefak rilis.
2. **Siapa yang berpotensi menyalahgunakan?** Penyerang dengan akses fisik, malware pada
   perangkat yang di-root, penyerang jaringan, aplikasi lain yang membaca clipboard/
   screenshot, pihak yang membongkar APK, dan rantai pasok dependensi.
3. **Bagaimana jalur serangannya?** Penyimpanan lokal, jaringan, log, clipboard,
   screenshot, notifikasi, backup, konfigurasi build, dan dependensi.
4. **Kontrol apa yang tersedia?** Secure storage yang dikelola OS, TLS tanpa cleartext,
   redaksi log, minimisasi data, hardening rilis, dan otorisasi di server.

## 2. Batas kepercayaan dan aliran data

```mermaid
flowchart LR
    U["Pengguna + perangkat"] -->|"kredensial"| A["Aplikasi Flutter"]
    A -->|"token akses (HTTPS)"| B["Backend kampus"]
    A -->|"token FCM"| F["Firebase Cloud Messaging"]
    A -->|"API key + prompt/gambar"| G["Gemini API"]
    A -->|"crash & event"| C["Crashlytics / Analytics"]
    A -->|"token, API key"| S[("Secure storage OS")]
    A -.->|"log debug"| L["Logcat / console"]
    A -.->|"clipboard / screenshot"| X["Aplikasi lain"]
    F -->|"payload notifikasi"| A
```

Batas kepercayaan utama:

- **Sandbox aplikasi ↔ OS**: data di secure storage dapat dibaca bila perangkat di-root;
  enkripsi OS mengurangi dampak, tetapi tidak menghilangkan risiko.
- **Aplikasi ↔ backend**: klien tidak boleh dipercaya. Otorisasi dan validasi wajib di
  server; aplikasi hanya menyembunyikan UI, bukan menegakkan hak akses.
- **Aplikasi ↔ pihak ketiga**: Gemini dan Firebase menerima data yang dikirim aplikasi.
  Data harus diminimalkan dan tidak boleh memuat kredensial.
- **Repositori ↔ mesin build**: keystore dan `key.properties` tidak boleh masuk Git.

## 3. Inventaris aset

| ID | Aset | Klasifikasi | Lokasi | Kontrol saat ini |
|---|---|---|---|---|
| A-01 | Access token | Terbatas | Secure storage | Keystore/Keychain, `encryptedSharedPreferences` |
| A-02 | Refresh token | Terbatas | Secure storage | Keystore/Keychain, dihapus saat logout |
| A-03 | API key Gemini | Terbatas | Secure storage | Tidak lagi di URL/log; header `x-goog-api-key` |
| A-04 | Token perangkat FCM | Konfidensial | Memori + backend | Hanya panjang token yang dicatat; UI debug tersamar |
| A-05 | Email/NIM mahasiswa | Konfidensial | Input login, backend | Tidak dicetak; disamarkan di telemetri |
| A-06 | Isi chat/OCR/STT | Konfidensial | Memori, Gemini API | Dikirim hanya saat pengguna meminta; tanpa log mentah |
| A-07 | Payload notifikasi | Internal | FCM → aplikasi | Tidak dicetak mentah; hanya `messageId` |
| A-08 | Data tugas/pengumuman | Internal | Backend/memori | Tidak disimpan ke storage tidak aman |
| A-09 | Signing key rilis | Terbatas | Di luar repo | `.gitignore`; `key.properties` tidak di-commit |
| A-10 | Artefak rilis (APK/AAB) | Internal | `build/` | Obfuscation, R8/minify, `FLAG_SECURE` |
| A-11 | Telemetri crash/analytics | Internal | Firebase | Tanpa PII; `LogSanitizer` |

## 4. Aktor dan kemampuan

| Aktor | Kemampuan | Motivasi |
|---|---|---|
| Penyerang oportunistik | Menemukan perangkat hilang/terbuka | Membaca token, menyamar sebagai pengguna |
| Malware dengan akses lokal | Membaca file, clipboard, log; root | Mencuri sesi dan API key |
| Penyerang jaringan | Menyadap Wi-Fi publik, MITM | Mengambil token/PII |
| Pembongkar APK | Decompile, mencari string sensitif | Menemukan endpoint, key, logika |
| Pihak ketiga/SDK | Menerima data dari aplikasi | Analitik berlebih, kebocoran data |
| Penyerang rantai pasok | Mengganti dependensi/versi | Menyisipkan kode berbahaya |
| Insider/operator | Akses ke mesin build atau repo | Mencuri signing key/secret |

## 5. Permukaan serangan

| Permukaan | Contoh risiko | OWASP Mobile 2024 |
|---|---|---|
| Penyimpanan lokal | Token/API key di SharedPreferences atau opsi secure storage default | M9, M1 |
| Jaringan | HTTP cleartext, sertifikat palsu, API key di query string | M5, M1 |
| Log | Payload FCM, token, email, API key tercetak | M6, M9 |
| Clipboard & screenshot | Token disalin, layar sensitif direkam | M6 |
| Notifikasi | Payload memuat PII dan muncul di lock screen | M6 |
| Backup | Data aplikasi ikut cloud backup/device transfer | M8, M9 |
| Build & artefak | Debug signing, tanpa minify, simbol terbaca | M7, M8 |
| Dependensi | Versi usang, paket discontinued/retracted | M2 |
| Autentikasi | Pengecekan hanya di klien, logout tidak sinkron | M3 |
| Input/output | Error server mentah ditampilkan/dilempar | M4 |

## 6. Daftar ancaman dan risiko awal

Skor = Likelihood (1–5) × Impact (1–5). Kategori: **Rendah** 1–4,
**Sedang** 5–9, **Tinggi** 10–16, **Kritis** 17–25.

| ID | Ancaman | Aset | L | I | Skor awal | Kontrol/gap | Temuan |
|---|---|---|---|---|---|---|---|
| T-01 | Token dibaca dari storage karena opsi platform tidak dikonfigurasi | A-01, A-02 | 3 | 4 | 12 (Tinggi) | Belum ada opsi Android/iOS terpusat | SEC-001 |
| T-02 | Logout tidak mengarahkan ke login karena dua stack auth terpisah | A-01, A-02 | 4 | 3 | 12 (Tinggi) | Router dan tombol logout memakai provider berbeda | SEC-002 |
| T-03 | API key AI bocor melalui URL, proxy, atau log | A-03 | 4 | 5 | 20 (Kritis) | Key di query string | SEC-003 |
| T-04 | Payload notifikasi/PII terbaca di log | A-05, A-06, A-07 | 3 | 3 | 9 (Sedang) | `debugPrint` payload mentah | SEC-004 |
| T-05 | Token FCM disalin ke clipboard dan dibaca aplikasi lain | A-04 | 3 | 3 | 9 (Sedang) | Tombol salin token penuh | SEC-005 |
| T-06 | Backup cloud/device transfer menyalin token | A-01, A-02 | 3 | 4 | 12 (Tinggi) | `allowBackup` default true | SEC-006 |
| T-07 | Lalu lintas HTTP diizinkan atau CA tidak tepercaya | A-01, A-05 | 3 | 5 | 15 (Tinggi) | Tidak ada network security config | SEC-007 |
| T-08 | APK dirilis dengan debug key sehingga dapat diganti/di-repack | A-10 | 2 | 5 | 10 (Tinggi) | Release memakai signing debug | SEC-008 |
| T-09 | Kode rilis mudah dibongkar karena tanpa minify/obfuscation | A-10 | 3 | 3 | 9 (Sedang) | Tidak ada R8/shrink | SEC-009 |
| T-10 | Screenshot/screen recording menangkap data sensitif | A-01, A-06 | 3 | 3 | 9 (Sedang) | Tidak ada `FLAG_SECURE` | SEC-010 |
| T-11 | Error AI membocorkan detail internal/API key | A-03 | 3 | 4 | 12 (Tinggi) | Body error dilempar mentah, tanpa timeout | SEC-011 |
| T-12 | Token mock memuat email dan mudah ditebak | A-01, A-05 | 4 | 3 | 12 (Tinggi) | Token berisi email | SEC-012 |
| T-13 | Error handler ganda menyebabkan pelaporan tidak konsisten | A-11 | 2 | 2 | 4 (Rendah) | Duplikasi inisialisasi | SEC-013 |
| T-14 | Regresi keamanan tidak terdeteksi karena tidak ada uji negatif | Semua | 3 | 3 | 9 (Sedang) | Tidak ada test security/secret scan | SEC-014 |
| T-15 | Dependensi usang/discontinued/retracted membawa risiko | A-10 | 3 | 3 | 9 (Sedang) | 26 dependensi terkunci versi lama; `jni_flutter 1.0.4` retracted | SEC-015 |
| T-16 | MITM dengan sertifikat palsu | A-01, A-05 | 2 | 5 | 10 (Tinggi) | Belum ada certificate pinning | Risiko diterima R-01 |

## 7. Asumsi dan keterbatasan

- Backend kampus masih berupa mock `https://example-campus-api.test`; tidak ada
  endpoint produksi atau sertifikat nyata yang dapat dipin.
- Otorisasi server tidak dapat diuji karena backend nyata tidak tersedia. Temuan yang
  membutuhkan server (IDOR, rate limiting, pencabutan token) dicatat sebagai risiko
  residual, bukan diklaim telah diperbaiki.
- Pengujian dinamis pada perangkat fisik dan inspeksi `run-as` belum dijalankan saat
  dokumen ini dibuat; statusnya dicatat di [`../screenshots/README.md`](../screenshots/README.md).
- Tidak ada data produksi atau kredensial nyata yang digunakan pada seluruh proses.

## 8. Kesimpulan

Ancaman paling berdampak adalah kebocoran API key AI (T-03) dan pencurian token sesi
(T-01, T-06, T-07). Keduanya memiliki dampak tinggi karena memberi akses langsung ke
layanan atau sesi pengguna. Perbaikan diprioritaskan pada kontrol yang dapat
diverifikasi lokal: secure storage, penghapusan key dari URL, redaksi log, hardening
Android, dan uji negatif. Risiko yang tidak dapat diselesaikan tanpa backend/perangkat
nyata diterima secara eksplisit pada [`risk-register.md`](risk-register.md).