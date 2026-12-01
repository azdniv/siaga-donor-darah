import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/app_user.dart';
import '../services/api_client.dart';

enum AuthStatus { loading, loggedOut, loggedIn }

/// Mengelola login, register, logout, dan penyimpanan token JWT.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._api);

  static const _tokenKey = 'jwt_token';

  final ApiClient _api;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  AuthStatus status = AuthStatus.loading;
  AppUser? user;

  /// Kode pemulihan yang baru dibuat dan belum ditampilkan ke pengguna.
  /// Hanya ada di memori; dikosongkan setelah dialog ditutup.
  String? pendingRecoveryCode;

  /// Dipanggil sekali saat aplikasi dibuka: pulihkan sesi dari token tersimpan.
  Future<void> init() async {
    try {
      final saved = await _storage.read(key: _tokenKey);
      if (saved == null) {
        _setLoggedOut();
        return;
      }
      _api.token = saved;
      final data = await _api.get('/auth/me');
      user = AppUser.fromJson(data as Map<String, dynamic>);
      status = AuthStatus.loggedIn;
      notifyListeners();
    } on ApiException catch (e) {
      // Token ditolak server = sesi habis. Masalah jaringan: tetap ke layar login.
      if (e.status == 401) await _clearToken();
      _setLoggedOut();
    } catch (_) {
      _setLoggedOut();
    }
  }

  Future<void> login(String email, String password) async {
    final data = await _api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
    }) as Map<String, dynamic>;
    await _startSession(data);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    final data = await _api.post('/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
    }) as Map<String, dynamic>;
    pendingRecoveryCode = data['recovery_code'] as String?;
    await _startSession(data);
  }

  void clearPendingRecoveryCode() => pendingRecoveryCode = null;

  Future<void> updateProfile({required String name, String? phone}) async {
    final data = await _api.patch('/auth/me', {
      'name': name.trim(),
      'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
    });
    if (data is Map<String, dynamic>) await refreshUser();
  }

  Future<void> changeEmail(String email, String password) async {
    await _api.patch('/auth/email', {'email': email.trim(), 'password': password});
    await refreshUser();
  }

  Future<void> changePassword(String current, String next) async {
    await _api.post('/auth/change-password',
        {'current_password': current, 'new_password': next});
  }

  /// Membuat kode pemulihan baru. Kode lama otomatis tidak berlaku.
  Future<String> regenerateRecoveryCode(String password) async {
    final data = await _api.post('/auth/recovery-code', {'password': password})
        as Map<String, dynamic>;
    await refreshUser();
    return data['recovery_code'] as String;
  }

  /// Atur ulang kata sandi lewat kode pemulihan (tanpa login).
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _api.post('/auth/reset-password', {
      'email': email.trim(),
      'recovery_code': code.trim(),
      'new_password': newPassword,
    });
  }

  Future<void> deleteAccount(String password) async {
    await _api.delete('/auth/me', {'password': password});
    await logout();
  }

  Future<void> logout() async {
    await _clearToken();
    user = null;
    _setLoggedOut();
  }

  /// Muat ulang data pengguna (misalnya setelah profil pendonor diubah).
  Future<void> refreshUser() async {
    final data = await _api.get('/auth/me');
    user = AppUser.fromJson(data as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> _startSession(Map<String, dynamic> data) async {
    final token = data['token'] as String;
    _api.token = token;
    await _storage.write(key: _tokenKey, value: token);
    // /auth/me mengembalikan data lengkap termasuk profil pendonor.
    final me = await _api.get('/auth/me');
    user = AppUser.fromJson(me as Map<String, dynamic>);
    status = AuthStatus.loggedIn;
    notifyListeners();
  }

  Future<void> _clearToken() async {
    _api.token = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  void _setLoggedOut() {
    status = AuthStatus.loggedOut;
    notifyListeners();
  }
}
