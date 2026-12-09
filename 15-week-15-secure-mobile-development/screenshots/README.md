# Screenshots dan Bukti Manual

Folder ini berisi bukti tangkapan layar yang **benar-benar dijalankan** pada perangkat
Android fisik pada 9 Desember 2026. Semua gambar sudah diperiksa dan disamarkan:
nilai token ditutup, email hanya memakai akun uji, dan wallpaper/status bar pribadi
tidak ditampilkan.

## 1. Status bukti

| No | Bukti | Berkas | Status |
|---|---|---|---|
| 1 | Halaman login setelah hardening | `01-login.png` | ✅ Selesai |
| 2 | Home debug: token tersamar, tanpa tombol salin | `02-home-token-masked.png` | ✅ Selesai (nilai token ditutup penuh) |
| 3 | Logout kembali ke halaman login | `03-logout-redirect.png` | ✅ Selesai |
| 4 | Isi `shared_prefs` debug (nilai terenkripsi) | `04-secure-storage.png` | ✅ Selesai (tidak ada token plaintext) |
| 5 | Manifest release: `allowBackup=false`, cleartext false | `05-manifest-hardening.png` | ✅ Selesai |
| 6 | Bukti `FLAG_SECURE` pada build release | `06-flag-secure.png` | ✅ Selesai (screencap hitam penuh) |
| 7 | `flutter test` lulus (66 test) | `07-flutter-test.png` | ✅ Selesai |
| 8 | `dart analyze` dan secret scan bersih | `08-analyze-secret-scan.png` | ✅ Selesai |

## 2. Perangkat dan build yang diuji

| Komponen | Nilai |
|---|---|
| Perangkat | Redmi 2201117TY |
| Android | 11 (API 30) |
| Serial ADB | `bafef203` |
| Build untuk bukti 1–4 | debug (`flutter run`) |
| Build untuk bukti 5–6 | release (`flutter build apk --release`) |
| Package | `com.example.campus_notify` |

Detail fingerprint dan waktu pengambilan ada di
[`../docs/evidence/device-info.txt`](../docs/evidence/device-info.txt).

## 3. Ringkasan tiap bukti

### 3.1 `01-login.png`

Halaman login dengan akun uji `mahasiswa@kampus.ac.id` dan kata sandi tersamar.
Tidak ada kredensial nyata.

### 3.2 `02-home-token-masked.png`

Halaman home build debug. Kartu **Halaman Debug: FCM Token** tampil, tidak memiliki
tombol salin, dan nilai token **ditutup penuh dengan kotak hitam** saat sanitasi.
Yang ditunjukkan adalah perilaku UI (token tidak dapat disalin), bukan nilai token.

### 3.3 `03-logout-redirect.png`

Setelah menekan ikon logout, aplikasi kembali ke halaman login dan token dihapus dari
secure storage.

### 3.4 `04-secure-storage.png`

Tangkapan terminal perintah:

```powershell
adb shell run-as com.example.campus_notify cat shared_prefs/FlutterSecureStorage.xml
adb shell run-as com.example.campus_notify sh -c 'cat shared_prefs/*.xml' |
  Select-String "mock-access|mock-refresh"
```

Isi file hanya menunjukkan nilai `__androidx_security_crypto_encrypted_prefs_value__`
berupa ciphertext base64. Perintah `Select-String` tidak menghasilkan output, sehingga
tidak ada `mock-access-...` atau `mock-refresh-...` yang terbaca sebagai plaintext.

### 3.5 `05-manifest-hardening.png`

Tangkapan terminal `aapt2 dump xmltree` pada APK release yang menunjukkan:

```text
allowBackup=false
usesCleartextTraffic=false
networkSecurityConfig=@0x7f100002
dataExtractionRules=@0x7f100000
```

### 3.6 `06-flag-secure.png`

`adb shell screencap` pada build release menghasilkan PNG hitam penuh 15.580 byte.
Bukti pendukung di [`../docs/evidence/flag-secure.txt`](../docs/evidence/flag-secure.txt)
mencatat:

```text
run-as: package not debuggable: com.example.campus_notify
fl=LAYOUT_IN_SCREEN SECURE LAYOUT_INSET_DECOR ...
```

`run-as` gagal karena yang terpasang adalah build release, dan flag `SECURE` aktif pada
window `MainActivity`. Membuat gambar hitam secara manual **tidak** dilakukan; berkas
ini adalah hasil `screencap` asli.

### 3.7 `07-flutter-test.png`

Tangkapan terminal ringkas yang menunjukkan hasil akhir:

```text
00:04 +66: All tests passed!
```

### 3.8 `08-analyze-secret-scan.png`

Tangkapan terminal:

```text
Analyzing campus_notify...
No issues found!
Secret scan: OK (tidak ada indikasi secret hardcoded).
```

## 4. Redaksi yang sudah dilakukan

- [x] Token FCM ditutup penuh; tidak ada nilai token yang terlihat.
- [x] Tidak ada API key, password, cookie, atau header `Authorization`.
- [x] Email hanya akun uji; tidak ada NIM/nama mahasiswa nyata.
- [x] Status bar perangkat tidak memuat nomor telepon atau notifikasi pribadi.
- [x] Wallpaper desktop tidak lagi terlihat pada bukti 7–8 (terminal diambil ulang
      dengan latar belakang hitam solid).
- [x] Tidak ada wajah, KTP, atau dokumen pribadi.

## 5. Keterbatasan

- Pengiriman push FCM nyata belum diuji karena tidak ada pengirim/server notifikasi.
  Pemeriksaan `logcat` membuktikan tidak ada token yang tercetak saat aplikasi dibuka,
  tetapi belum menguji payload yang benar-benar diterima. Bukti:
  [`../docs/evidence/logcat-redaction.txt`](../docs/evidence/logcat-redaction.txt).
- APK release masih memakai debug signing karena keystore produksi tidak tersedia
  (R-02). Jangan mendistribusikan APK ini.
- Backend masih mock, sehingga uji otorisasi server, IDOR, dan rate limiting belum
  dilakukan (R-04).

## 6. Format nama

```text
screenshots/
├── 01-login.png
├── 02-home-token-masked.png
├── 03-logout-redirect.png
├── 04-secure-storage.png
├── 05-manifest-hardening.png
├── 06-flag-secure.png
├── 07-flutter-test.png
└── 08-analyze-secret-scan.png
```

Semua bukti di atas dihasilkan dari perintah yang benar-benar dijalankan. Jika ada
pemeriksaan yang tidak dapat dilakukan, alasannya ditulis eksplisit dan tidak diganti
dengan klaim atau gambar palsu.