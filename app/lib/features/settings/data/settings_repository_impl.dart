import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/app_language.dart';
import '../domain/entities/reader_settings.dart';
import '../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  const SettingsRepositoryImpl(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static const _language = 'settings.language';
  static const _introSeen = 'settings.intro_seen';
  static const _theme = 'settings.theme';
  static const _tafsirFont = 'settings.tafsir_font_size';
  static const _lineHeight = 'settings.tafsir_line_height';
  static const _tashkeel = 'settings.show_tashkeel';
  static const _hideIsnad = 'settings.hide_isnad';
  static const _keepAwake = 'settings.keep_awake';
  static const _hintSeen = 'settings.tafsir_hint_seen';
  static const _swipeHintSeen = 'settings.swipe_hint_seen';

  @override
  ReaderSettings load() {
    const defaults = ReaderSettings();
    final themeName = _prefs.getString(_theme);
    final languageCode = _prefs.getString(_language);
    return ReaderSettings(
      language: AppLanguage.values.where((l) => l.code == languageCode).firstOrNull,
      theme: ThemePreference.values.firstWhere((t) => t.name == themeName, orElse: () => defaults.theme),
      tafsirFontSize: _prefs.getDouble(_tafsirFont) ?? defaults.tafsirFontSize,
      tafsirLineHeight: _prefs.getDouble(_lineHeight) ?? defaults.tafsirLineHeight,
      showTashkeel: _prefs.getBool(_tashkeel) ?? defaults.showTashkeel,
      hideIsnad: _prefs.getBool(_hideIsnad) ?? defaults.hideIsnad,
      keepAwake: _prefs.getBool(_keepAwake) ?? defaults.keepAwake,
      tafsirHintSeen: _prefs.getBool(_hintSeen) ?? defaults.tafsirHintSeen,
      swipeHintSeen: _prefs.getBool(_swipeHintSeen) ?? defaults.swipeHintSeen,
      introSeen: _prefs.getBool(_introSeen) ?? defaults.introSeen,
    );
  }

  @override
  Future<void> save(ReaderSettings s) async {
    await Future.wait([
      if (s.language case final language?) _prefs.setString(_language, language.code),
      _prefs.setString(_theme, s.theme.name),
      _prefs.setDouble(_tafsirFont, s.tafsirFontSize),
      _prefs.setDouble(_lineHeight, s.tafsirLineHeight),
      _prefs.setBool(_tashkeel, s.showTashkeel),
      _prefs.setBool(_hideIsnad, s.hideIsnad),
      _prefs.setBool(_keepAwake, s.keepAwake),
      _prefs.setBool(_hintSeen, s.tafsirHintSeen),
      _prefs.setBool(_swipeHintSeen, s.swipeHintSeen),
      _prefs.setBool(_introSeen, s.introSeen),
    ]);
  }
}
