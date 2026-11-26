import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers.dart';
import '../providers/auth_provider.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  void _onLogout(WidgetRef ref) {
    ref.read(authStateProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Notify - Home'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () => _onLogout(ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: const [
          RepaintBoundary(child: AuthStatusCard()),
          SizedBox(height: 16),
          RepaintBoundary(child: FcmTokenCard()),
          SizedBox(height: 16),
          RepaintBoundary(child: AnnouncementNavCard()),
          SizedBox(height: 12),
          RepaintBoundary(child: AiAssistantNavCard()),
          SizedBox(height: 16),
          RepaintBoundary(child: BetaMonitoringCard()),
        ],
      ),
    );
  }
}

class AuthStatusCard extends StatelessWidget {
  const AuthStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.deepPurple.shade50,
      child: const Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.verified_user, color: Colors.deepPurple),
                SizedBox(width: 8),
                Text(
                  'Status Autentikasi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'Login Berhasil! Token tersimpan aman di FlutterSecureStorage.',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class FcmTokenCard extends ConsumerWidget {
  const FcmTokenCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Isolasi scoped rebuild: hanya rebuild widget ini saat nilai fcmToken berubah
    final fcmToken = ref.watch(fcmTokenProvider.select((token) => token));

    final maskedToken = (fcmToken != null && fcmToken.length > 12)
        ? '${fcmToken.substring(0, 12)}...'
        : (fcmToken ?? 'Mengambil token...');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.notifications_active, color: Colors.orange),
                SizedBox(width: 8),
                Text(
                  'Halaman Debug: FCM Token',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Token Perangkat (Sensor untuk Screenshot Laporan):',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      maskedToken,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (fcmToken != null)
                    IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      tooltip: 'Salin Token Lengkap',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: fcmToken));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Token disalin ke clipboard!'),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnnouncementNavCard extends StatelessWidget {
  const AnnouncementNavCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFF3E8FF),
          child: Icon(Icons.campaign, color: Colors.deepPurple),
        ),
        title: const Text(
          'Pengumuman Terkini',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text('Lihat detail pengumuman kampus #101'),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () => context.push('/announcements'),
      ),
    );
  }
}

class AiAssistantNavCard extends StatelessWidget {
  const AiAssistantNavCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFEDE9FE),
          child: Icon(Icons.smart_toy_rounded, color: Colors.deepPurple),
        ),
        title: const Text(
          'Tanya Asisten AI',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text('Chat cerdas seputar jadwal & info kampus'),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () => context.push('/chat'),
      ),
    );
  }
}

class BetaMonitoringCard extends ConsumerWidget {
  const BetaMonitoringCard({super.key});

  Future<void> _sendBetaFeedback(BuildContext context, WidgetRef ref) async {
    await ref
        .read(telemetryServiceProvider)
        .logEvent(
          name: 'beta_feedback_sent',
          parameters: const {'screen_name': 'home'},
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Event beta_feedback_sent tercatat di Analytics.'),
      ),
    );
  }

  Future<void> _recordSyntheticNonFatal(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      throw StateError('Synthetic beta non-fatal verification error');
    } catch (error, stack) {
      await ref
          .read(telemetryServiceProvider)
          .recordNonFatalError(
            error,
            stack,
            reason: 'Verifikasi Crashlytics non-fatal dari layar home',
          );
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Error non-fatal uji dikirim ke Crashlytics.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      color: Colors.amber.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.monitor_heart_outlined, color: Colors.deepOrange),
                SizedBox(width: 8),
                Text(
                  'Beta Telemetry & Monitoring',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Kirim sinyal event non-sensitif atau uji laporan Crashlytics tanpa data pribadi.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('beta-feedback-button'),
                  onPressed: () => _sendBetaFeedback(context, ref),
                  icon: const Icon(Icons.analytics_outlined),
                  label: const Text('Kirim Beta Feedback'),
                ),
                OutlinedButton.icon(
                  key: const Key('non-fatal-error-button'),
                  onPressed: () => _recordSyntheticNonFatal(context, ref),
                  icon: const Icon(Icons.bug_report_outlined),
                  label: const Text('Uji Non-Fatal Error'),
                ),
                if (kDebugMode)
                  TextButton.icon(
                    key: const Key('fatal-crash-test-button'),
                    onPressed: () =>
                        ref.read(telemetryServiceProvider).triggerTestCrash(),
                    icon: const Icon(Icons.warning_amber_rounded),
                    label: const Text('Test Crash (Debug)'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
