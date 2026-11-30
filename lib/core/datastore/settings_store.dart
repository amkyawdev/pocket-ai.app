import 'package:shared_preferences/shared_preferences.dart';

/// Acts on the libre properties of the app through `SharedPreferences`.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static const _themeMode = 'settings.themeMode'; // system | light | dark
  static const _appLanguage = 'settings.appLanguage';
  static const _locale = 'settings.locale'; // system | en | my
  static const _autoSystemPrompt = 'settings.autoSystemPrompt';
  static const _systemPromptCustom = 'settings.systemPromptCustom';
  static const _recapSkillScript = 'settings.recapSkillScript';
  static const _demoModeNoticeSeen = 'settings.demoModeNoticeSeen';

  String get themeMode => _prefs.getString(_themeMode) ?? 'system';
  Future<void> setThemeMode(String value) =>
      _prefs.setString(_themeMode, value);

  String get appLanguage => _prefs.getString(_appLanguage) ?? 'en';
  Future<void> setAppLanguage(String value) =>
      _prefs.setString(_appLanguage, value);

  /// Interface locale: `system`, `en` or `my`.
  String get locale => _prefs.getString(_locale) ?? 'system';
  Future<void> setLocale(String value) => _prefs.setString(_locale, value);

  bool get autoSystemPrompt => _prefs.getBool(_autoSystemPrompt) ?? true;
  Future<void> setAutoSystemPrompt(bool value) =>
      _prefs.setBool(_autoSystemPrompt, value);

  String get systemPromptCustom =>
      _prefs.getString(_systemPromptCustom) ?? _defaultSystemPrompt;
  Future<void> setSystemPromptCustom(String value) =>
      _prefs.setString(_systemPromptCustom, value);

  String get recapSkillScript =>
      _prefs.getString(_recapSkillScript) ?? _defaultSkillScript;
  Future<void> setRecapSkillScript(String value) =>
      _prefs.setString(_recapSkillScript, value);

  bool get demoModeNoticeSeen => _prefs.getBool(_demoModeNoticeSeen) ?? false;
  Future<void> setDemoModeNoticeSeen(bool value) =>
      _prefs.setBool(_demoModeNoticeSeen, value);

  static const String _defaultSystemPrompt =
      'You are a cinematic short-video recap scriptwriter. Keep lines short, '
      'punchy and self-contained, matching the chosen language.';

  static const String _defaultSkillScript =
      '{\n'
      '  "name": "recap-skill",\n'
      '  "version": 1,\n'
      '  "steps": [\n'
      '    {"extract": "scene beats from source and transcript"},\n'
      '    {"plan": "shot list with timings and motion hints"},\n'
      '    {"voiceover": "narration lines matching mood + language"},\n'
      '    {"subtitles": "clean on-screen captions"}\n'
      '  ]\n'
      '}';
}
