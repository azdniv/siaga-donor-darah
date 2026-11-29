import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Pengaturan tampilan: bahasa dan tema. Disimpan di perangkat.
class SettingsProvider extends ChangeNotifier {
  static const _langKey = 'pref_lang';
  static const _themeKey = 'pref_theme';
  static const _onboardKey = 'pref_onboarded';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// 'id', 'en', atau null (ikuti bahasa perangkat).
  String? localeCode;
  ThemeMode themeMode = ThemeMode.system;

  /// Pengaturan sudah dibaca dari penyimpanan.
  bool loaded = false;

  /// Pengguna sudah melihat layar pengantar.
  bool onboardingDone = false;

  Locale? get locale => localeCode == null ? null : Locale(localeCode!);

  Future<void> load() async {
    try {
      final lang = await _storage.read(key: _langKey);
      final theme = await _storage.read(key: _themeKey);
      onboardingDone = (await _storage.read(key: _onboardKey)) == '1';
      localeCode = (lang == 'id' || lang == 'en') ? lang : null;
      themeMode = switch (theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      // Penyimpanan tidak bisa dibaca: pakai bawaan.
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    onboardingDone = true;
    notifyListeners();
    try {
      await _storage.write(key: _onboardKey, value: '1');
    } catch (_) {}
  }

  Future<void> setLocaleCode(String? code) async {
    localeCode = code;
    notifyListeners();
    try {
      if (code == null) {
        await _storage.delete(key: _langKey);
      } else {
        await _storage.write(key: _langKey, value: code);
      }
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    try {
      if (mode == ThemeMode.system) {
        await _storage.delete(key: _themeKey);
      } else {
        await _storage.write(key: _themeKey, value: mode.name);
      }
    } catch (_) {}
  }
}
