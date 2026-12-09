import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/monitoring/safe_log.dart';
import '../routes.dart';

// ============================================================================
// ⚠️ BAGIAN YANG TIDAK BOLEH MENGAKSES BuildContext (Isolate Terpisah)
// ============================================================================
/// Background message handler WAJIB berupa fungsi top-level atau static.
/// Berjalan di Background Isolate terpisah dari UI Engine utama.
/// ❌ DILARANG KERAS mengakses: BuildContext, Riverpod ref, atau memanggil Navigator/Router di sini.
/// ✅ Hanya boleh: Melakukan logging ringan, penyimpanan lokal sederhana, atau kalkulasi background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Jangan pernah mencetak data payload: dapat memuat token/PII.
  safeLog('[FCM Background]', 'Pesan masuk id=${message.messageId}');
}

class PushService {
  PushService({
    required this.dio,
    required this.onNavigate,
    this.onTokenReceived,
  });

  final Dio dio;
  final void Function(String route) onNavigate;
  final void Function(String token)? onTokenReceived;

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String topicPengumuman = 'pengumuman-kampus';
  static const String channelId = 'campus_announcements';
  static const String channelName = 'Pengumuman Kampus';

  // --------------------------------------------------------------------------
  // 1. Inisialisasi & Request Permission
  // --------------------------------------------------------------------------
  Future<void> initialize() async {
    // Daftarkan background handler sebelum event handler lainnya
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Minta izin notifikasi
    await requestPermission();

    // Inisialisasi local notifications untuk Foreground Banner
    await _initLocalNotifications();

    // Setup listener untuk 3 State aplikasi
    _setupMessageHandlers();

    // Setup Token Lifecycle (Get, Refresh, & Kirim ke Backend)
    await _setupTokenLifecycle();

    // Otomatis subscribe ke topik broadcast kampus
    await subscribePengumuman();
  }

  /// Meminta izin notifikasi runtime
  Future<bool> requestPermission() async {
    // ========================================================================
    // 🔍 PERBEDAAN ANDROID 13+ vs iOS:
    // - Android < 13: Izin notifikasi otomatis AKTIF saat instalasi (install-time).
    // - Android 13+ (API 33+): Wajib izin runtime pop-up dialog.
    //   Wajib deklarasikan: <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/> di AndroidManifest.xml.
    // - iOS: Selalu wajib meminta izin runtime (alert, badge, sound).
    //   Di iOS, APNs token harus siap sebelum FCM token bisa di-generate.
    // ========================================================================
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false, // iOS: set true jika ingin silent trial notification
    );

    // Khusus iOS: Mengatur agar notifikasi tetap berbunyi/muncul saat foreground
    if (Platform.isIOS) {
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    final isGranted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;

    safeLog('[FCM]', 'Status izin notifikasi: ${settings.authorizationStatus}');
    return isGranted;
  }

  // --------------------------------------------------------------------------
  // 2. Inisialisasi Local Notifications
  // --------------------------------------------------------------------------
  Future<void> _initLocalNotifications() async {
    // ========================================================================
    // 🔍 PERBEDAAN ANDROID vs iOS (Inisialisasi Plugin):
    // - Android: Butuh nama icon resource (mis. '@mipmap/ic_launcher').
    // - iOS: Menggunakan DarwinInitializationSettings dengan request izin spesifik.
    // ========================================================================
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Klik banner local notification saat Foreground -> Navigasi
        final route = response.payload;
        if (route != null && route.isNotEmpty) {
          onNavigate(route);
        }
      },
    );
  }

  // --------------------------------------------------------------------------
  // 3. Token Lifecycle: Get, onTokenRefresh, Kirim ke Backend
  // --------------------------------------------------------------------------
  Future<void> _setupTokenLifecycle() async {
    try {
      // 1. Ambil token saat ini
      final token = await _fcm.getToken();
      if (token != null) {
        // Log hanya panjang token, bukan isi token.
        safeLog('[FCM]', 'Token perangkat diterima (len=${token.length})');
        onTokenReceived?.call(token);
        await sendTokenToBackend(token);
      }

      // 2. Pantau rotasi token (reinstall, clear cache, update keamanan)
      // Wajib ada agar backend tidak menyimpan token basi!
      _fcm.onTokenRefresh.listen((newToken) async {
        safeLog('[FCM]', 'Token perangkat diperbarui (len=${newToken.length})');
        onTokenReceived?.call(newToken);
        await sendTokenToBackend(newToken);
      });
    } catch (e) {
      safeLog('[FCM]', 'Gagal mengambil token: $e');
    }
  }

  /// Kirim token ke backend kampus
  Future<void> sendTokenToBackend(String token) async {
    try {
      final platform = Platform.isAndroid ? 'android' : 'ios';
      await dio.post(
        '/devices',
        data: {'fcm_token': token, 'platform': platform},
      );
      safeLog('[FCM]', 'Token berhasil disinkronkan ke backend');
    } catch (e) {
      safeLog('[FCM]', 'Gagal mengirim token ke backend (Mock/Offline): $e');
    }
  }

  // --------------------------------------------------------------------------
  // 4. Message Handlers (Foreground, Background Click, Terminated)
  // --------------------------------------------------------------------------
  void _setupMessageHandlers() {
    // A. STATE 1: FOREGROUND (Aplikasi sedang aktif dibuka)
    // Sistem OS TIDAK memunculkan banner otomatis -> buat banner manual via local notification
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      // Judul notifikasi bisa memuat PII; cukup catat id pesan.
      safeLog('[FCM Foreground]', 'Pesan masuk id=${message.messageId}');

      final notification = message.notification;
      final route = routeFromMessage(message.data);

      if (notification != null) {
        // Android Notification Channel (Wajib untuk Android 8.0+)
        const androidDetails = AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'Saluran resmi pengumuman darurat dan akademik',
          importance: Importance.high,
          priority: Priority.high,
        );

        const notificationDetails = NotificationDetails(
          android: androidDetails,
          iOS: DarwinNotificationDetails(),
        );

        await _localNotifications.show(
          id: message.hashCode,
          title: notification.title,
          body: notification.body,
          notificationDetails: notificationDetails,
          payload: route, // Sisipkan rute untuk navigasi saat banner diklik
        );
      }
    });

    // B. STATE 2: BACKGROUND (Aplikasi di-minimize -> Banner sistem diklik)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      safeLog('[FCM]', 'Notifikasi background diklik');
      final route = message.data['route'];
      if (route != null && route.isNotEmpty) {
        onNavigate(route);
      }
    });

    // C. STATE 3: TERMINATED (Aplikasi mati total -> Dibuka via klik notifikasi)
    _checkInitialMessage();
  }

  Future<void> _checkInitialMessage() async {
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      safeLog('[FCM]', 'Aplikasi dibuka dari notifikasi terminated');
      final route = initialMessage.data['route'];
      if (route != null && route.isNotEmpty) {
        // Tunda sekejap memastikan router sudah siap me-mount rute awal
        Future.microtask(() => onNavigate(route));
      }
    }
  }

  // --------------------------------------------------------------------------
  // 5. Topic Messaging: Subscribe / Unsubscribe
  // --------------------------------------------------------------------------
  Future<void> subscribePengumuman() async {
    await _fcm.subscribeToTopic(topicPengumuman);
    safeLog('[FCM]', 'Berlangganan topik: $topicPengumuman');
  }

  Future<void> unsubscribePengumuman() async {
    await _fcm.unsubscribeFromTopic(topicPengumuman);
    safeLog('[FCM]', 'Berhenti langganan topik: $topicPengumuman');
  }
}
