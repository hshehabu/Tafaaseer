import 'dart:ui' show PlatformDispatcher, TextDirection;

/// The interface languages. The Quran and the tafsirs are always Arabic.
enum AppLanguage {
  arabic('ar'),
  english('en');

  const AppLanguage(this.code);

  final String code;

  /// What the interface shows now. The app sets it before building (app.dart);
  /// everything that reads [AppStrings] is rebuilt when it changes.
  static AppLanguage current = arabic;

  /// How its words read. Buttons and tabs keep their sides in both languages.
  TextDirection get textDirection => this == english ? TextDirection.ltr : TextDirection.rtl;

  static bool get isEnglish => current == english;

  /// Until the reader chooses: Arabic on an Arabic phone, English on any other.
  static AppLanguage get ofPhone => PlatformDispatcher.instance.locale.languageCode == 'ar' ? arabic : english;
}
