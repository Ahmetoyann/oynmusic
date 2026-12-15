import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider with ChangeNotifier {
  static const Map<String, Color> _premiumThemeAccents = {
    'midnight': Color(0xFF635BFF),
    'ocean': Color(0xFF00B8D9),
    'aurora': Color(0xFFFF5DA2),
  };
  static const Map<String, Color> _premiumThemeBackgrounds = {
    'midnight': Color(0xFF090B1A),
    'ocean': Color(0xFF062C3A),
    'aurora': Color(0xFF26113D),
  };

  final SharedPreferences _prefs;
  late Color _primaryColor;
  late bool _isDarkMode;
  late String _premiumThemePreset;
  late String _playerAppearance;
  List<Map<String, String>> _savedAppearanceProfiles = [];

  Color get primaryColor => _primaryColor;
  bool get isDarkMode => _isDarkMode;
  String get premiumThemePreset => _premiumThemePreset;
  Color get backgroundColor =>
      _premiumThemeBackgrounds[_premiumThemePreset] ?? const Color(0xFF121212);
  String get playerAppearance => _playerAppearance;
  List<Map<String, String>> get savedAppearanceProfiles =>
      List.unmodifiable(_savedAppearanceProfiles);

  ThemeProvider(this._prefs) {
    _isDarkMode = _prefs.getBool('is_dark_mode') ?? true;
    _premiumThemePreset = _prefs.getString('premium_theme_preset') ?? 'custom';
    _playerAppearance =
        _prefs.getString('premium_player_appearance') ?? 'immersive';
    final colorValue = _prefs.getInt('primary_color');
    _primaryColor = _premiumThemeAccents[_premiumThemePreset] ??
        (colorValue != null ? Color(colorValue) : Colors.white);

    final savedProfilesJson = _prefs.getString('premium_appearance_profiles');
    if (savedProfilesJson != null) {
      try {
        final decoded = jsonDecode(savedProfilesJson) as List<dynamic>;
        _savedAppearanceProfiles = decoded
            .map((profile) => Map<String, String>.from(profile as Map))
            .toList();
      } catch (e) {
        debugPrint('Premium görünüm profilleri yüklenemedi: $e');
      }
    }
  }

  void setPrimaryColor(Color color) {
    _primaryColor = color;
    _premiumThemePreset = 'custom';
    _prefs.setInt('primary_color', color.toARGB32());
    _prefs.setString('premium_theme_preset', _premiumThemePreset);
    notifyListeners();
  }

  void applyPremiumThemePreset(String preset) {
    final color = _premiumThemeAccents[preset];
    if (color == null) {
      throw ArgumentError.value(preset, 'preset', 'Unknown Premium theme.');
    }
    _premiumThemePreset = preset;
    _primaryColor = color;
    _prefs.setInt('primary_color', color.toARGB32());
    _prefs.setString('premium_theme_preset', preset);
    notifyListeners();
  }

  Future<void> setPlayerAppearance(String appearance) async {
    _playerAppearance = appearance;
    await _prefs.setString('premium_player_appearance', appearance);
    notifyListeners();
  }

  Future<void> saveAppearanceProfile(String name) async {
    final profile = {
      'name': name,
      'theme': _premiumThemePreset,
      'primaryColor': _primaryColor.toARGB32().toString(),
      'playerAppearance': _playerAppearance,
    };
    _savedAppearanceProfiles = [
      ..._savedAppearanceProfiles.where((item) => item['name'] != name),
      profile,
    ];
    await _saveAppearanceProfiles();
    notifyListeners();
  }

  Future<void> applyAppearanceProfile(String name) async {
    final profile = _savedAppearanceProfiles.firstWhere(
      (item) => item['name'] == name,
      orElse: () => throw StateError('Appearance profile not found: $name'),
    );
    final theme = profile['theme'];
    if (theme != null && _premiumThemeAccents.containsKey(theme)) {
      _premiumThemePreset = theme;
      _primaryColor = _premiumThemeAccents[theme]!;
      await _prefs.setString('premium_theme_preset', theme);
    } else {
      _premiumThemePreset = 'custom';
      final primaryColor = int.tryParse(profile['primaryColor'] ?? '');
      if (primaryColor != null) _primaryColor = Color(primaryColor);
      await _prefs.setString('premium_theme_preset', 'custom');
    }
    await _prefs.setInt('primary_color', _primaryColor.toARGB32());
    final appearance = profile['playerAppearance'];
    if (appearance != null) {
      _playerAppearance = appearance;
      await _prefs.setString('premium_player_appearance', appearance);
    }
    notifyListeners();
  }

  Future<void> deleteAppearanceProfile(String name) async {
    _savedAppearanceProfiles =
        _savedAppearanceProfiles.where((item) => item['name'] != name).toList();
    await _saveAppearanceProfiles();
    notifyListeners();
  }

  Future<void> _saveAppearanceProfiles() async {
    await _prefs.setString(
      'premium_appearance_profiles',
      jsonEncode(_savedAppearanceProfiles),
    );
  }

  void toggleTheme(bool isDark) {
    _isDarkMode = isDark;
    _prefs.setBool('is_dark_mode', isDark);
    notifyListeners();
  }
}
