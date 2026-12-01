import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Pengaturan tampilan: bahasa dan tema. Disimpan di perangkat.
class SettingsProvider extends ChangeNotifier {
  static const _langKey = 'pref_lang';
  static const _themeKey = 'pref_theme';
  static const _onboardKey = 'pref_onboarded';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// 'id' atau 'en'. Bawaan: Indonesia.
  String localeCode = 'id';

  /// Hanya terang atau gelap (tidak ada "ikuti sistem"). Bawaan: terang.
  ThemeMode themeMode = ThemeMode.light;

  /// Pengaturan sudah dibaca dari penyimpanan.
  bool loaded = false;

  /// Pengguna sudah melihat layar pengantar.
  bool onboardingDone = false;

  Locale get locale => Locale(localeCode);

  Future<void> load() async {
    try {
      final lang = await _storage.read(key: _langKey);
      final theme = await _storage.read(key: _themeKey);
      onboardingDone = (await _storage.read(key: _onboardKey)) == '1';
      localeCode = lang == 'en' ? 'en' : 'id';
      themeMode = theme == 'dark' ? ThemeMode.dark : ThemeMode.light;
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

  Future<void> setLocaleCode(String code) async {
    localeCode = code == 'en' ? 'en' : 'id';
    notifyListeners();
    try {
      await _storage.write(key: _langKey, value: localeCode);
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    try {
      await _storage.write(key: _themeKey, value: themeMode.name);
    } catch (_) {}
  }
}
