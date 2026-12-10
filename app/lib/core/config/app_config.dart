import 'package:flutter/painting.dart';

import '../l10n/app_language.dart';

/// Build-time constants. Change these, not literals scattered through the code.
abstract final class ContentDbConfig {
  /// Where the pipeline output is bundled (see ../pipeline/README.md).
  static const assetPath = 'assets/db/tafaseer.db';
  static const fileName = 'tafaseer.db';

  /// Bump whenever an app update ships a new tafaseer.db. The app then
  /// replaces its on-device copy on the next launch.
  static const bundleVersion = 7;

  /// The schema this code understands (PRAGMA user_version of the database).
  /// Version 2 added the mushaf page layout (mushaf_lines, mushaf_words),
  /// version 3 the text ayahs are searched by (ayahs.text_search),
  /// version 4 a zlib dictionary per tafsir (tafsir_dictionaries).
  static const schemaVersion = 4;
}

abstract final class QuranFontConfig {
  /// Family name the Quran text is styled with.
  static const family = 'KFGQPCHafs';

  /// Downloaded by the pipeline (see assets/fonts/README.md). Loaded at runtime
  /// so a missing file shows a clear log line instead of breaking the build.
  static const assetPath = 'assets/fonts/UthmanicHafs.ttf';

  static const fallback = <String>['Amiri', 'serif'];

  /// QUL's "quran-common" font: the ornate surah header frame (ligature
  /// "header") and the calligraphic bismillah (U+FDFD). Optional, like the Hafs font.
  static const commonFamily = 'QuranCommon';
  static const commonAssetPath = 'assets/fonts/QuranCommon.ttf';

  /// QUL's surah-name font (v4): "surah001".."surah114" draw each name in calligraphy.
  static const surahNamesFamily = 'SurahNames';
  static const surahNamesAssetPath = 'assets/fonts/SurahNames.ttf';
}

/// Bundled OFL fonts, declared in pubspec.yaml.
abstract final class UiFonts {
  /// Interface text: titles, buttons, lists (design system). English uses the
  /// Latin font, with Tajawal for any Arabic inside it.
  static String get interface => AppLanguage.isEnglish ? latin : _arabicInterface;
  static const interfaceFallback = [_arabicInterface];
  static const _arabicInterface = 'Tajawal';

  /// Tafsir body text: a plain Naskh for long reading.
  static const reading = 'NotoNaskhArabic';

  /// Medium, not Regular: Regular Naskh looks thin and grey at reading size
  /// on a phone, and long tafsir is easier to follow in a firmer stroke.
  static const readingWeight = FontWeight.w500;

  /// Latin letters in notes (English, transliteration): Plus Jakarta Sans,
  /// bundled, as in the Khatmah app. Never a system font by name: "Roboto"
  /// isn't on every phone (Samsung's is SamsungOne), and a missing family
  /// fell back to Noto Naskh, whose Latin letters look odd.
  static const latin = 'PlusJakartaSans';

  /// The style of a reader's note, Arabic, English or mixed. Every Latin
  /// letter, digit and mark comes from the Latin font; it has no Arabic, so
  /// Arabic letters fall through to the Naskh font, even inside an English
  /// sentence (and English words inside an Arabic note look right too).
  /// [rtl] (the note's first letter) only sets the weight and line spacing.
  static TextStyle note({required bool rtl, required double fontSize, required Color color}) => TextStyle(
    fontFamily: latin,
    fontFamilyFallback: const [reading],
    fontWeight: rtl ? readingWeight : FontWeight.w400,
    fontSize: fontSize,
    height: rtl ? 1.8 : 1.55,
    letterSpacing: rtl ? null : 0.1,
    color: color,
  );

  /// Tafsir headings and surah titles on the mushaf page.
  static const classical = 'Amiri';
}

abstract final class ReadingConfig {
  /// Words per minute for the reading-time badge on each tafsir pill.
  static const wordsPerMinute = 150;
}

abstract final class MushafConfig {
  static const pageCount = 604;
  static const linesPerPage = 15;
}
