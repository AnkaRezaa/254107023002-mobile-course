# Aturan R8/ProGuard untuk build release campus_notify.
# Tujuan: tetap mengizinkan Flutter engine dan Firebase bekerja setelah
# minify/shrink, tanpa membuka kembali seluruh aplikasi.

-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }

-dontwarn io.flutter.embedding.**
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**