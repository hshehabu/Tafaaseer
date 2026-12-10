import 'package:flutter/foundation.dart';

import '../../../../core/l10n/app_language.dart';

enum ThemePreference { system, light, dark, sepia }

@immutable
class ReaderSettings {
  const ReaderSettings({
    this.language,
    this.theme = ThemePreference.system,
    this.tafsirFontSize = 18,
    this.tafsirLineHeight = 1.9,
    this.showTashkeel = true,
    this.hideIsnad = false,
    this.keepAwake = true,
    this.tafsirHintSeen = false,
    this.swipeHintSeen = false,
    this.introSeen = false,
  });

  static const tafsirFontRange = (min: 14.0, max: 30.0);
  static const lineHeightRange = (min: 1.4, max: 2.6);

  /// The interface language the reader chose; null follows the phone.
  final AppLanguage? language;
  final ThemePreference theme;
  final double tafsirFontSize;
  final double tafsirLineHeight;

  /// Show diacritics in tafsir text (C3). Quran quotes always keep them.
  final bool showTashkeel;

  /// Collapse chains of narrators into a tappable marker (C1).
  final bool hideIsnad;

  /// The screen stays on while the mushaf is open.
  final bool keepAwake;

  /// The one-time "long-press an ayah" hint was dismissed (E1).
  final bool tafsirHintSeen;

  /// The reader has swiped between tafsirs once, so the hint for it is gone.
  final bool swipeHintSeen;

  /// The introduction was shown (once, on the first launch that has it).
  final bool introSeen;

  ReaderSettings copyWith({
    AppLanguage? language,
    ThemePreference? theme,
    double? tafsirFontSize,
    double? tafsirLineHeight,
    bool? showTashkeel,
    bool? hideIsnad,
    bool? keepAwake,
    bool? tafsirHintSeen,
    bool? swipeHintSeen,
    bool? introSeen,
  }) => ReaderSettings(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    tafsirFontSize: tafsirFontSize ?? this.tafsirFontSize,
    tafsirLineHeight: tafsirLineHeight ?? this.tafsirLineHeight,
    showTashkeel: showTashkeel ?? this.showTashkeel,
    hideIsnad: hideIsnad ?? this.hideIsnad,
    keepAwake: keepAwake ?? this.keepAwake,
    tafsirHintSeen: tafsirHintSeen ?? this.tafsirHintSeen,
    swipeHintSeen: swipeHintSeen ?? this.swipeHintSeen,
    introSeen: introSeen ?? this.introSeen,
  );

  @override
  bool operator ==(Object other) =>
      other is ReaderSettings &&
      other.language == language &&
      other.theme == theme &&
      other.tafsirFontSize == tafsirFontSize &&
      other.tafsirLineHeight == tafsirLineHeight &&
      other.showTashkeel == showTashkeel &&
      other.hideIsnad == hideIsnad &&
      other.keepAwake == keepAwake &&
      other.tafsirHintSeen == tafsirHintSeen &&
      other.swipeHintSeen == swipeHintSeen &&
      other.introSeen == introSeen;

  @override
  int get hashCode => Object.hash(
    language,
    theme,
    tafsirFontSize,
    tafsirLineHeight,
    showTashkeel,
    hideIsnad,
    keepAwake,
    tafsirHintSeen,
    swipeHintSeen,
    introSeen,
  );
}
