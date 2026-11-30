import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../l10n/server_messages.dart';

/// Error dari API atau jaringan, dengan pesan yang siap ditampilkan ke pengguna.
class ApiException implements Exception {
  /// Pesan asli dari server (berbahasa Indonesia).
  final String rawMessage;
  final int? status;

  ApiException(this.rawMessage, {this.status});

  /// Pesan dalam bahasa yang sedang aktif.
  String get message => translateServerError(rawMessage);

  @override
  String toString() => message;
}

/// Klien HTTP tunggal untuk semua panggilan ke API.
/// Token JWT diisi lewat [token] dan otomatis dikirim di setiap permintaan.
class ApiClient {
  final http.Client _client = http.Client();

  String? token;

  /// true bila panggilan terakhir gagal karena jaringan atau server tidak merespons.
  final ValueNotifier<bool> offline = ValueNotifier<bool>(false);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      _send('POST', path, body);

  Future<dynamic> put(String path, [Map<String, dynamic>? body]) =>
      _send('PUT', path, body);

  Future<dynamic> delete(String path, [Map<String, dynamic>? body]) =>
      _send('DELETE', path, body);

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) =>
      _send('PATCH', path, body);

  /// Ambil isi berupa teks (mis. file CSV) dari API.
  Future<String> getText(String path) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    http.Response response;
    try {
      response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      offline.value = true;
      throw ApiException(
          'Server tidak merespons. Pastikan API sudah dijalankan.');
    } catch (_) {
      offline.value = true;
      throw ApiException(
          'Tidak bisa terhubung ke server. Cek alamat API dan koneksimu.');
    }
    offline.value = false;
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return text.startsWith('\uFEFF') ? text.substring(1) : text;
    }
    String message = 'Terjadi kesalahan (${response.statusCode}).';
    try {
      final data = jsonDecode(text);
      if (data is Map && data['error'] is String) message = data['error'] as String;
    } catch (_) {}
    throw ApiException(message, status: response.statusCode);
  }

  Future<dynamic> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    final request = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) request.body = jsonEncode(body);

    http.Response response;
    try {
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 15));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      offline.value = true;
      throw ApiException(
          'Server tidak merespons. Pastikan API sudah dijalankan.');
    } catch (_) {
      offline.value = true;
      throw ApiException(
          'Tidak bisa terhubung ke server. Cek alamat API dan koneksimu.');
    }

    offline.value = false;
    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        data = null;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = (data is Map && data['error'] is String)
        ? data['error'] as String
        : 'Terjadi kesalahan (${response.statusCode}).';
    throw ApiException(message, status: response.statusCode);
  }
}
