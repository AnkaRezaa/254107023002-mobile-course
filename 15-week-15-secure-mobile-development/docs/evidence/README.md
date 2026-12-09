# Evidence Index

Log mentah dari verifikasi Week 15. Semua berkas dihasilkan dari perintah yang
benar-benar dijalankan pada lingkungan yang tercatat di `environment.txt`.

| Berkas | Perintah | Ringkasan |
|---|---|---|
| `environment.txt` | `flutter --version`, `flutter devices`, `adb devices` | Flutter 3.47.5, Dart 3.13.4; tidak ada perangkat Android terdeteksi; `adb` tidak di PATH |
| `dart-format.txt` | `dart format --output=none --set-exit-if-changed lib test tool` | 57 berkas, 0 berubah |
| `dart-analyze.txt` | `dart analyze` | Tidak ada isu |
| `flutter-test.txt` | `flutter test --no-pub` | 66 test lulus |
| `secret-scan.txt` | `dart run tool/secret_scan.dart` | Tidak ada indikasi secret hardcoded |
| `pub-outdated.txt` | `flutter pub outdated --no-dev-dependencies` | 26 dependensi terkunci versi lama; paket discontinued/retracted |
| `keystore-check.txt` | Pemeriksaan `*.jks`/`*.keystore` dan `key.properties` | Hanya debug keystore; tidak ada keystore/`key.properties` produksi |
| `build-release.txt` | `flutter build apk --release --obfuscate --split-debug-info=build/symbols` | Build berhasil, APK 50.1MB (debug signing fallback) |
| `apk-inspection.txt` | `aapt2 dump xmltree` + `apksigner verify --print-certs` | Manifest release terverifikasi; sertifikat `CN=Android Debug` |
| `device-info.txt` | `adb shell getprop` | Redmi 2201117TY, Android 11 (API 30), serial `bafef203` |
| `flag-secure.txt` | `adb shell run-as`, `dumpsys window windows`, `screencap` | Build release (`not debuggable`), flag `SECURE` aktif, screencap hitam 15.580 byte |
| `logcat-redaction.txt` | `adb logcat -c` lalu buka aplikasi, `adb logcat -d` | 1.331 baris; 0 baris memuat pola token/payload |

Catatan:

- Log test memuat nama test dan status, bukan token atau data pribadi.
- Log tidak menyertakan API key, password, atau isi payload notifikasi.
- `build-release.txt` dan `keystore-check.txt` dapat berisi path lokal; path tersebut
  bukan rahasia, tetapi tetap tidak memuat kredensial.
- Jika build release gagal karena lisensi Android SDK/keystore, kegagalan dicatat apa
  adanya dan tidak diubah menjadi klaim berhasil.