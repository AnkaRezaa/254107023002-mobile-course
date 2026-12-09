import 'dart:convert';
import 'dart:math';

import '../../../../core/failures.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/auth_session_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  final Random _random = Random.secure();

  /// Token mock yang tidak memuat email/NIM dan tidak dapat ditebak.
  ///
  /// Ini tetap bukan JWT produksi; backend nyata wajib menerbitkan token
  /// dengan masa berlaku, audience, dan signature yang diverifikasi server.
  String _opaqueToken(String prefix) {
    final bytes = List<int>.generate(24, (_) => _random.nextInt(256));
    return '$prefix-${base64UrlEncode(bytes).replaceAll('=', '')}';
  }

  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    try {
      await Future.delayed(const Duration(milliseconds: 300));
      if (!email.contains('@') || password.length < 6) {
        return (
          session: null,
          failure: const AuthFailure('Email atau kata sandi tidak valid'),
        );
      }
      final model = AuthSessionModel(
        access: _opaqueToken('mock-access'),
        refresh: _opaqueToken('mock-refresh'),
      );
      return (session: model.toEntity(), failure: null);
    } catch (e) {
      return (
        session: null,
        failure: NetworkFailure('Gagal melakukan login: $e'),
      );
    }
  }

  @override
  Future<({String? access, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    try {
      await Future.delayed(const Duration(milliseconds: 200));
      if (refreshToken.isEmpty) {
        return (
          access: null,
          failure: const AuthFailure('Refresh token kosong'),
        );
      }
      return (access: _opaqueToken('mock-access-renewed'), failure: null);
    } catch (e) {
      return (
        access: null,
        failure: NetworkFailure('Gagal memperbarui token: $e'),
      );
    }
  }
}
