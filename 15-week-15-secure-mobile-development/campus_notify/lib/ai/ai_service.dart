import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../core/config/app_config.dart';
import '../core/monitoring/safe_log.dart';
import '../core/monitoring/telemetry_service.dart';
import '../core/security/secure_storage.dart';

class AiService {
  final FlutterSecureStorage _storage;
  final http.Client _client;

  AiService({http.Client? client, FlutterSecureStorage? storage})
    : _client = client ?? http.Client(),
      _storage = storage ?? secureStorage;

  // Model dan base URL dapat di-override saat build, tanpa menaruh key di URL.
  final _apiUrl =
      '${AppConfig.aiApiBaseUrl}/${AppConfig.aiModel}:generateContent';

  Future<String> ask(String question) async {
    final apiKey = await _readApiKey();

    try {
      final response = await _client
          .post(
            Uri.parse(_apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': question},
                  ],
                },
              ],
            }),
          )
          .timeout(AppConfig.aiRequestTimeout);

      return _parseResponse(response);
    } on TimeoutException {
      throw Exception('Permintaan AI melebihi batas waktu. Silakan coba lagi.');
    } on http.ClientException catch (e) {
      throw Exception(
        'Gagal menghubungi AI API: ${LogSanitizer.sanitize(e.toString())}',
      );
    }
  }

  /// Ekstraksi teks dari gambar (OCR) untuk KTM, struk, dokumen, dan papan pengumuman
  Future<String> recognizeText(dynamic imageFile) async {
    final bytes = await _readFileBytes(imageFile);
    final mimeType = _detectMimeType(imageFile, isImage: true);

    const prompt =
        'Tolong lakukan Optical Character Recognition (OCR) secara akurat pada gambar ini. '
        'Ekstrak seluruh teks yang terbaca (seperti pada KTM, kuitansi/receipt, dokumen akademik, atau papan pengumuman) '
        'dan pertahankan struktur teks aslinya tanpa opini tambahan. '
        'Jika tidak ada teks sama sekali, kembalikan "Tidak ada teks yang dapat dikenali pada gambar."';

    return await _callMultimodal(
      prompt: prompt,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  /// Analisis dan pemahaman konteks gambar (Image Understanding)
  Future<String> understandImage(dynamic imageFile, {String? prompt}) async {
    final bytes = await _readFileBytes(imageFile);
    final mimeType = _detectMimeType(imageFile, isImage: true);

    final finalPrompt = (prompt != null && prompt.trim().isNotEmpty)
        ? prompt
        : 'Jelaskan dan deskripsikan secara mendalam konten yang ada di dalam gambar ini. '
              'Identifikasi objek utama, teks yang tampak, serta konteks visualnya untuk aksesibilitas pengguna.';

    return await _callMultimodal(
      prompt: finalPrompt,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  /// Transkripsi suara ke teks (Speech-to-Text) untuk input cepat dan aksesibilitas
  Future<String> speechToText(dynamic audioFile) async {
    final bytes = await _readFileBytes(audioFile);
    final mimeType = _detectMimeType(audioFile, isImage: false);

    const prompt =
        'Transkripsikan rekaman suara berikut ini ke dalam teks bahasa Indonesia secara presisi dan natural. '
        'Hanya kembalikan teks hasil transkripsi tanpa tanda kutip pembungkus atau teks pembuka. '
        'Jika rekaman suara kosong atau tidak terdengar ucapan, kembalikan "Tidak ada suara yang terdeteksi."';

    return await _callMultimodal(
      prompt: prompt,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  Future<String> _callMultimodal({
    required String prompt,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final apiKey = await _readApiKey();

    if (bytes.isEmpty) {
      throw Exception('Berkas kosong tidak dapat diproses oleh AI.');
    }

    final base64Data = base64Encode(bytes);

    try {
      final response = await _client
          .post(
            Uri.parse(_apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt},
                    {
                      'inline_data': {
                        'mime_type': mimeType,
                        'data': base64Data,
                      },
                    },
                  ],
                },
              ],
            }),
          )
          .timeout(AppConfig.aiRequestTimeout);

      return _parseResponse(response);
    } on TimeoutException {
      throw Exception('Permintaan AI melebihi batas waktu. Silakan coba lagi.');
    } on http.ClientException catch (e) {
      throw Exception(
        'Gagal menghubungi AI API: ${LogSanitizer.sanitize(e.toString())}',
      );
    }
  }

  Future<String> _readApiKey() async {
    final apiKey = await _storage.read(key: 'ai_api_key');
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('API key tidak tersedia. Silakan atur di pengaturan.');
    }
    return apiKey;
  }

  String _parseResponse(http.Response response) {
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final candidates = data['candidates'] as List?;
      if (candidates != null && candidates.isNotEmpty) {
        return candidates[0]['content']['parts'][0]['text'] ?? '';
      }
      return 'Tidak ada respon yang dihasilkan oleh AI.';
    }

    final status = response.statusCode;
    // Jangan pernah melempar/mencatat body mentah dari server: bisa memuat API key.
    safeLog('[AI]', 'Permintaan gagal dengan status $status');

    if (status == 400 || status == 403) {
      throw Exception(
        'API key AI tidak valid atau tidak memiliki akses (status $status).',
      );
    }
    if (status == 429) {
      throw Exception('Kuota AI habis. Silakan coba lagi nanti (status 429).');
    }
    if (status >= 500) {
      throw Exception('Layanan AI sedang bermasalah (status $status).');
    }
    throw Exception('Gagal memanggil AI API (status $status).');
  }

  Future<Uint8List> _readFileBytes(dynamic file) async {
    if (file is Uint8List) return file;
    if (file is List<int>) return Uint8List.fromList(file);
    if (file is XFile) return await file.readAsBytes();
    if (file is File) return await file.readAsBytes();
    try {
      return await file.readAsBytes();
    } catch (_) {
      throw ArgumentError('Tipe berkas tidak didukung: ${file.runtimeType}');
    }
  }

  String _detectMimeType(dynamic file, {required bool isImage}) {
    String path = '';
    if (file is XFile) {
      path = file.path;
    } else if (file is File) {
      path = file.path;
    } else if (file != null) {
      try {
        path = (file as dynamic).path ?? '';
      } catch (_) {}
    }

    final ext = path.contains('.') ? path.split('.').last.toLowerCase() : '';
    if (isImage) {
      if (ext == 'png') return 'image/png';
      if (ext == 'webp') return 'image/webp';
      if (ext == 'heic') return 'image/heic';
      return 'image/jpeg';
    } else {
      if (ext == 'wav') return 'audio/wav';
      if (ext == 'mp3') return 'audio/mp3';
      if (ext == 'ogg') return 'audio/ogg';
      if (ext == 'aac') return 'audio/aac';
      return 'audio/m4a';
    }
  }

  Future<void> saveApiKey(String key) async {
    await _storage.write(key: 'ai_api_key', value: key);
  }

  Future<String?> getApiKey() async {
    return await _storage.read(key: 'ai_api_key');
  }
}
