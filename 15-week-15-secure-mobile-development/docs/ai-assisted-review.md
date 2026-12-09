# AI-Assisted Review dan Verifikasi Manual

Dokumen ini mencatat penggunaan AI pada review keamanan `campus_notify`, sesuai
AI Prompt Challenge dan AI Verification Checklist pada codelab. AI dipakai untuk
mempercepat hipotesis, **bukan** untuk menggantikan verifikasi kode.

## 1. Batas dan sanitasi prompt

- Tidak ada token, API key, password, email asli, NIM, URL privat, atau data produksi
  yang dikirim ke AI.
- Potongan kode yang dianalisis adalah kode aplikasi sendiri yang sudah disamarkan;
  nilai sensitif diganti placeholder.
- Setiap temuan AI diverifikasi dengan membuka berkas aktual, mencari referensi silang,
  dan menjalankan test/build.
- Hasil AI tidak dimasukkan ke laporan sebelum ada bukti `file:line`, dampak, dan
  langkah verifikasi.

## 2. Prompt yang digunakan

```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter campus_notify, autentikasi token, Dio, secure storage,
Firebase Messaging, dan integrasi Gemini API.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan berikan: kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.

Kode (sudah disamarkan):
- TokenStore dengan FlutterSecureStorage default dan dua definisi kelas.
- Interceptor Dio dengan refresh 401.
- Pemanggilan AI: Uri.parse('$baseUrl?key=[API_KEY]').
- Logging: debugPrint('[FCM] Data payload: ${message.data}').
- HomePage: Clipboard.setData(ClipboardData(text: fcmToken)).
- AndroidManifest tanpa allowBackup/usesCleartextTraffic.
- build.gradle.kts: signingConfig = signingConfigs.getByName("debug").
```

## 3. Hipotesis AI dan hasil verifikasi

| # | Hipotesis AI | Verifikasi manual | Keputusan |
|---|---|---|---|
| 1 | API key di query string dapat bocor ke log/proxy | Ditemukan di `ai_service.dart:29` dan `:114`; URL juga berpotensi masuk `LogSanitizer` | **Diterima**, diperbaiki ke header `x-goog-api-key` |
| 2 | Payload FCM mentah membocorkan PII | Ditemukan `push_service.dart:20` dan judul di `:183` | **Diterima**, diganti `safeLog` + `messageId` |
| 3 | Token FCM di clipboard berisiko dibaca aplikasi lain | Ditemukan `home_page.dart:137-143` | **Diterima**, tombol salin dihapus |
| 4 | Dua `TokenStore` dan opsi default melemahkan storage | Dua berkas dengan isi sama; key sama; pemakaian default tersebar di AI/chat | **Diterima**, dikonsolidasi ke `core/security/secure_storage.dart` |
| 5 | Logout memakai provider berbeda dari router | `home_page.dart` mengimpor `providers/auth_provider.dart`; `main.dart` memakai provider fitur | **Diterima**, stack lama dihapus dan logout disatukan |
| 6 | Backup dan cleartext terbuka | Manifest baseline tidak memiliki `allowBackup`/`usesCleartextTraffic`/network config | **Diterima**, manifest + network security config diperbaiki |
| 7 | Release memakai debug key dan tanpa R8 | `build.gradle.kts:39`; tidak ada minify/shrink | **Diterima**, signing release + R8/ProGuard disiapkan |
| 8 | Error AI mentah membocorkan detail | Body error dilempar di `ai_service.dart:143-151`; tanpa timeout | **Diterima**, dipetakan berdasarkan status + timeout |
| 9 | Token mock memuat email | `auth_repository_impl.dart:21-22` | **Diterima**, diganti token acak `Random.secure()` |
| 10 | Perlu certificate pinning segera | Tidak ada backend/sertifikat nyata, backup pin, atau prosedur rotasi | **Ditolak untuk saat ini**; dicatat sebagai R-01 |
| 11 | Simpan API key lewat `--dart-define` agar “aman” | Nilai `--dart-define` ikut terkompilasi dan dapat diekstrak | **Ditolak**; key tetap di secure storage, rekomendasi backend proxy |
| 12 | Upgrade semua dependensi ke versi terbaru | Upgrade besar berpotensi mengubah API dan butuh regresi perangkat | **Ditunda**; dicatat sebagai R-03 |
| 13 | Hapus `google-services.json` dari repo | File berisi konfigurasi klien Firebase, bukan service-account key; dibutuhkan build | **Ditolak**; dibatasi lewat API key restriction/App Check |
| 14 | Tambahkan `NSAllowsArbitraryLoads=false` sebagai “perbaikan kritis” | Baseline iOS tidak membuka ATS; nilai default sudah aman | **Dikoreksi**: dianggap defense-in-depth, bukan temuan kritis |

## 4. Koreksi terhadap hasil AI

- **Pinning**: AI sempat menyarankan aktivasi pinning sebagai “quick win”. Saya menolak
  karena pinning tanpa sertifikat nyata dan rencana rotasi dapat mengunci pengguna.
  Yang dilakukan: TLS wajib, cleartext ditolak, dan risiko dicatat.
- **Logging**: AI menyarankan mencatat body error agar mudah didiagnosis. Saya menolak
  karena body dapat memuat API key/PII; yang dicatat hanya status HTTP.
- **Secure storage**: AI menyarankan membuat abstraksi baru, tetapi solusi yang dipilih
  adalah mempertahankan `TokenStore` yang sudah ada dan memusatkan konfigurasi storage,
  agar perubahan minimal dan tidak memutus test lama.
- **Analyzer**: AI mengasumsikan `flutter analyze --fatal-infos` selalu dapat dijalankan
  lokal. Pada mesin Windows ini proses tersebut pernah menggantung; verifikasi statis
  dilakukan dengan `dart analyze` dan hasilnya dicatat apa adanya.
- **Bukti**: AI tidak boleh menghasilkan screenshot atau log palsu. Karena perangkat
  belum terdeteksi pada sesi otomatis, bukti dinamis ditandai **belum** dan diserahkan
  ke checklist manual, bukan direkayasa.

## 5. Checklist verifikasi AI

| Pertanyaan | Jawaban |
|---|---|
| Apakah temuan merujuk kode yang benar-benar ada? | Ya, setiap temuan memiliki `file:line` pada baseline `38cac12`. |
| Apakah ada false positive? | Ya, usulan pinning dan `--dart-define` ditolak setelah verifikasi konteks. |
| Apakah ada false negative? | Ya, isu dependensi retracted/discontinued (SEC-015) ditemukan dari `flutter pub outdated`, bukan dari AI. |
| Apakah rekomendasi sesuai versi paket? | Diperiksa terhadap `pubspec.yaml`/`pubspec.lock`; upgrade besar tidak dipaksakan. |
| Apakah perbaikan menimbulkan risiko baru? | Dianalisis: fallback debug signing diberi batas distribusi; `FLAG_SECURE` hanya release agar bukti debug tetap bisa diambil. |
| Apakah ada test/bukti resmi? | Ya: 21 test keamanan, `dart analyze`, secret scan, dan dokumentasi OWASP/Android. |

## 6. Kesimpulan

AI mempercepat penemuan pola berisiko, tetapi keputusan akhir tetap berbasis kode dan
pengujian. Temuan yang tidak dapat diverifikasi atau tidak sesuai konteks tidak
dimasukkan sebagai “perbaikan”, melainkan sebagai risiko residual dengan justifikasi.