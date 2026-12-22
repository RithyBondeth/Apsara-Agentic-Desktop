import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Persists workspace history, engine CLI path, user profile, appearance, and code theme settings.
class SettingsRepository {
  SettingsRepository(this._prefs);

  static const _recentKey = 'workspaces.recent';
  static const _engineKey = 'engine.executable';
  static const _engineModelKey = 'engine.model';
  static const _themeModeKey = 'appearance.themeMode';
  static const _chatSerifKey = 'appearance.chatSerif';
  static const _fontStyleKey = 'appearance.fontStyle';
  static const _uiScaleKey = 'appearance.uiScale';
  static const _codeThemeKey = 'code.themeId';
  static const _codeFontSizeKey = 'code.fontSize';
  static const _codeLineNumbersKey = 'code.lineNumbers';
  static const _codeWrapKey = 'code.wordWrap';
  static const _profileFullNameKey = 'profile.fullName';
  static const _profileDisplayNameKey = 'profile.displayName';
  static const _profileRoleKey = 'profile.role';
  static const _profileAvatarColorKey = 'profile.avatarColor';
  static const _profileCustomPrefsKey = 'profile.customPrefs';
  static const _savedThreadsKey = 'chat.savedThreads.v1';
  static const _engineModeKey = 'engine.mode';
  static const _localeKey = 'appearance.locale';
  static const _platformStateKey = 'platform.state.v1';
  static const _maxRecent = 10;

  final SharedPreferencesAsync _prefs;

  Future<List<String>> recentWorkspaces() async => await _prefs.getStringList(_recentKey) ?? const [];

  Future<List<String>> addRecentWorkspace(String path) async {
    final normalized = p.normalize(path);
    final current = await recentWorkspaces();
    final updated = [normalized, ...current.where((w) => w != normalized)].take(_maxRecent).toList();
    await _prefs.setStringList(_recentKey, updated);
    return updated;
  }

  Future<List<String>> removeRecentWorkspace(String path) async {
    final updated = (await recentWorkspaces()).where((w) => w != path).toList();
    await _prefs.setStringList(_recentKey, updated);
    return updated;
  }

  Future<String?> engineExecutable() => _prefs.getString(_engineKey);

  Future<void> setEngineExecutable(String? path) async {
    if (path == null || path.trim().isEmpty) {
      await _prefs.remove(_engineKey);
    } else {
      await _prefs.setString(_engineKey, path.trim());
    }
  }

  /// Model the user last picked; the engine itself starts on its default.
  Future<String?> engineModel() => _prefs.getString(_engineModelKey);
  Future<void> setEngineModel(String id) => _prefs.setString(_engineModelKey, id);

  // ── Appearance & Code Theme ───────────────────────────────────────────────

  Future<String?> themeMode() => _prefs.getString(_themeModeKey);
  Future<void> setThemeMode(String mode) => _prefs.setString(_themeModeKey, mode);

  Future<bool?> chatSerif() => _prefs.getBool(_chatSerifKey);
  Future<void> setChatSerif(bool value) => _prefs.setBool(_chatSerifKey, value);

  Future<String?> fontStyle() => _prefs.getString(_fontStyleKey);
  Future<void> setFontStyle(String style) => _prefs.setString(_fontStyleKey, style);

  Future<double?> uiScale() => _prefs.getDouble(_uiScaleKey);
  Future<void> setUiScale(double scale) => _prefs.setDouble(_uiScaleKey, scale);

  Future<String?> codeTheme() => _prefs.getString(_codeThemeKey);
  Future<void> setCodeTheme(String id) => _prefs.setString(_codeThemeKey, id);

  Future<double?> codeFontSize() => _prefs.getDouble(_codeFontSizeKey);
  Future<void> setCodeFontSize(double size) => _prefs.setDouble(_codeFontSizeKey, size);

  Future<bool?> codeLineNumbers() => _prefs.getBool(_codeLineNumbersKey);
  Future<void> setCodeLineNumbers(bool value) => _prefs.setBool(_codeLineNumbersKey, value);

  Future<bool?> codeWordWrap() => _prefs.getBool(_codeWrapKey);
  Future<void> setCodeWordWrap(bool value) => _prefs.setBool(_codeWrapKey, value);

  // ── User Profile ──────────────────────────────────────────────────────────

  Future<String?> fullName() => _prefs.getString(_profileFullNameKey);
  Future<void> setFullName(String value) => _prefs.setString(_profileFullNameKey, value);

  Future<String?> displayName() => _prefs.getString(_profileDisplayNameKey);
  Future<void> setDisplayName(String value) => _prefs.setString(_profileDisplayNameKey, value);

  Future<String?> workRole() => _prefs.getString(_profileRoleKey);
  Future<void> setWorkRole(String value) => _prefs.setString(_profileRoleKey, value);

  Future<int?> avatarColorIndex() => _prefs.getInt(_profileAvatarColorKey);
  Future<void> setAvatarColorIndex(int index) => _prefs.setInt(_profileAvatarColorKey, index);

  Future<String?> personalPreferences() => _prefs.getString(_profileCustomPrefsKey);
  Future<void> setPersonalPreferences(String value) =>
      _prefs.setString(_profileCustomPrefsKey, value);

  // ── Saved Conversations ───────────────────────────────────────────────────

  Future<String?> savedThreadsJson() => _prefs.getString(_savedThreadsKey);
  Future<void> setSavedThreadsJson(String json) => _prefs.setString(_savedThreadsKey, json);

  // ── Engine Mode, Locale & Platform State ──────────────────────────────────

  Future<String?> engineMode() => _prefs.getString(_engineModeKey);
  Future<void> setEngineMode(String mode) => _prefs.setString(_engineModeKey, mode);

  Future<String?> localeCode() => _prefs.getString(_localeKey);
  Future<void> setLocaleCode(String code) => _prefs.setString(_localeKey, code);

  Future<String?> platformStateJson() => _prefs.getString(_platformStateKey);
  Future<void> setPlatformStateJson(String json) => _prefs.setString(_platformStateKey, json);
}
