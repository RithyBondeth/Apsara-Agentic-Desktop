import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../core/code/code_theme.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';

/// User profile, app appearance, chat font style, and code syntax theme preferences.
class PreferencesViewModel extends ChangeNotifier {
  PreferencesViewModel({required this._settings});

  static const avatarSwatches = <Color>[
    Color(0xFF1F1E1C), // Obsidian (Claude classic)
    Color(0xFFC96442), // Terracotta
    Color(0xFF2B6C55), // Forest Jade
    Color(0xFF355998), // Slate Indigo
    Color(0xFF7B4B8A), // Imperial Plum
    Color(0xFF9C6B28), // Warm Ochre
  ];

  static const workRoles = <String>[
    'Software Engineering',
    'AI & Machine Learning',
    'Product & Design',
    'Founder / Leadership',
    'Security & Infrastructure',
    'Research & Science',
  ];

  final SettingsRepository _settings;

  ThemeMode _themeMode = ThemeMode.system;
  AppLocale _locale = AppLocale.en;
  EngineMode _engineMode = EngineMode.mock;
  bool _chatFontSerif = false;
  AppFontStyle _fontStyle = AppFontStyle.ubuntu;
  double _uiScale = 0.90;
  CodeThemeId _codeTheme = CodeThemeId.claudeWarm;
  double _codeFontSize = 12.0;
  bool _showLineNumbers = true;
  bool _wrapCodeLines = false;

  String _fullName = 'Rithy Bondeth';
  String _displayName = 'Bondeth';
  String _workRole = 'Software Engineering';
  int _avatarColorIndex = 0;
  String _personalPreferences = '';

  ThemeMode get themeMode => _themeMode;
  AppLocale get locale => _locale;
  EngineMode get engineMode => _engineMode;
  bool get chatFontSerif => _chatFontSerif;
  AppFontStyle get fontStyle => _fontStyle;
  double get uiScale => _uiScale;
  CodeThemeId get codeTheme => _codeTheme;
  double get codeFontSize => _codeFontSize;
  bool get showLineNumbers => _showLineNumbers;
  bool get wrapCodeLines => _wrapCodeLines;

  String get fullName => _fullName;
  String get displayName => _displayName;
  String get workRole => _workRole;
  int get avatarColorIndex => _avatarColorIndex.clamp(0, avatarSwatches.length - 1);
  Color get avatarColor => avatarSwatches[avatarColorIndex];
  String get personalPreferences => _personalPreferences;

  String get initials {
    final source = _displayName.trim().isNotEmpty ? _displayName.trim() : _fullName.trim();
    if (source.isEmpty) return 'A';
    final parts = source.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first[0].toUpperCase();
  }

  CodeThemePalette resolveCodePalette(Brightness appBrightness) =>
      CodeThemePalette.resolve(_codeTheme, appBrightness);

  Future<void> load({String? defaultPersonalPrefs, EngineMode? initialEngineMode}) async {
    if (initialEngineMode != null) {
      _engineMode = initialEngineMode;
    }
    final mode = await _settings.themeMode();
    if (mode != null) {
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == mode,
        orElse: () => ThemeMode.system,
      );
    }
    _locale = AppLocale.fromCode(await _settings.localeCode());
    final savedEngine = await _settings.engineMode();
    if (savedEngine != null) {
      _engineMode = savedEngine == 'process' ? EngineMode.process : EngineMode.mock;
    }
    _chatFontSerif = await _settings.chatSerif() ?? false;
    _fontStyle = AppFontStyle.fromName(await _settings.fontStyle());
    AppTheme.activeFontStyle = _fontStyle;
    _uiScale = (await _settings.uiScale() ?? 0.90).clamp(0.80, 1.15);
    _codeTheme = CodeThemeId.fromName(await _settings.codeTheme());
    _codeFontSize = (await _settings.codeFontSize() ?? 12.0).clamp(10.0, 16.0);
    _showLineNumbers = await _settings.codeLineNumbers() ?? true;
    _wrapCodeLines = await _settings.codeWordWrap() ?? false;

    _fullName = await _settings.fullName() ?? _fullName;
    _displayName = await _settings.displayName() ?? _displayName;
    _workRole = await _settings.workRole() ?? _workRole;
    _avatarColorIndex = (await _settings.avatarColorIndex() ?? 0).clamp(0, avatarSwatches.length - 1);
    _personalPreferences = await _settings.personalPreferences() ?? (defaultPersonalPrefs ?? '');
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    unawaited(_settings.setThemeMode(mode.name));
  }

  void setLocale(AppLocale locale) {
    if (_locale == locale) return;
    _locale = locale;
    notifyListeners();
    unawaited(_settings.setLocaleCode(locale.code));
  }

  void setEngineMode(EngineMode mode) {
    if (_engineMode == mode) return;
    _engineMode = mode;
    notifyListeners();
    unawaited(_settings.setEngineMode(mode.name));
  }

  void cycleTheme(Brightness platformBrightness) {
    final currentlyDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system && platformBrightness == Brightness.dark);
    setThemeMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }

  void setChatFontSerif(bool value) {
    if (_chatFontSerif == value) return;
    _chatFontSerif = value;
    notifyListeners();
    unawaited(_settings.setChatSerif(value));
  }

  void setFontStyle(AppFontStyle style) {
    if (_fontStyle == style) return;
    _fontStyle = style;
    AppTheme.activeFontStyle = style;
    notifyListeners();
    unawaited(_settings.setFontStyle(style.name));
  }

  void setUiScale(double scale) {
    final clamped = scale.clamp(0.80, 1.15);
    if ((_uiScale - clamped).abs() < 0.001) return;
    _uiScale = clamped;
    notifyListeners();
    unawaited(_settings.setUiScale(clamped));
  }

  void setCodeTheme(CodeThemeId theme) {
    if (_codeTheme == theme) return;
    _codeTheme = theme;
    notifyListeners();
    unawaited(_settings.setCodeTheme(theme.name));
  }

  void setCodeFontSize(double size) {
    final clamped = size.clamp(10.0, 16.0);
    if (_codeFontSize == clamped) return;
    _codeFontSize = clamped;
    notifyListeners();
    unawaited(_settings.setCodeFontSize(clamped));
  }

  void setShowLineNumbers(bool value) {
    if (_showLineNumbers == value) return;
    _showLineNumbers = value;
    notifyListeners();
    unawaited(_settings.setCodeLineNumbers(value));
  }

  void setWrapCodeLines(bool value) {
    if (_wrapCodeLines == value) return;
    _wrapCodeLines = value;
    notifyListeners();
    unawaited(_settings.setCodeWordWrap(value));
  }

  void updateProfile({
    String? fullName,
    String? displayName,
    String? workRole,
    int? avatarColorIndex,
    String? personalPreferences,
  }) {
    if (fullName != null) {
      _fullName = fullName.trim();
      unawaited(_settings.setFullName(_fullName));
    }
    if (displayName != null) {
      _displayName = displayName.trim();
      unawaited(_settings.setDisplayName(_displayName));
    }
    if (workRole != null) {
      _workRole = workRole;
      unawaited(_settings.setWorkRole(workRole));
    }
    if (avatarColorIndex != null) {
      _avatarColorIndex = avatarColorIndex.clamp(0, avatarSwatches.length - 1);
      unawaited(_settings.setAvatarColorIndex(_avatarColorIndex));
    }
    if (personalPreferences != null) {
      _personalPreferences = personalPreferences;
      unawaited(_settings.setPersonalPreferences(personalPreferences));
    }
    notifyListeners();
  }
}
