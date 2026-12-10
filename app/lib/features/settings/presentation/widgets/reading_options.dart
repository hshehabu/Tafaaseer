import 'package:flutter/material.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../domain/entities/reader_settings.dart';

/// The tafsir text size, here and in the introduction.
class TafsirSizeSlider extends StatelessWidget {
  const TafsirSizeSlider({super.key, required this.settings, required this.onChanged});

  final ReaderSettings settings;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SettingSlider(
    label: AppStrings.tafsirFontSize,
    value: settings.tafsirFontSize,
    range: ReaderSettings.tafsirFontRange,
    display: AppStrings.n(settings.tafsirFontSize.round()),
    onChanged: onChanged,
  );
}

/// A slider under its name, with its value in a small pill.
class SettingSlider extends StatelessWidget {
  const SettingSlider({
    super.key,
    required this.label,
    required this.value,
    required this.range,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ({double min, double max}) range;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: palette.title),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 44),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.canvas,
                  borderRadius: BorderRadius.circular(AppPalette.controlRadius),
                ),
                alignment: Alignment.center,
                child: Text(
                  display,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: palette.primaryDark),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: palette.primary,
              inactiveTrackColor: palette.secondaryNeutral,
              thumbColor: palette.primary,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            ),
            child: Slider(
              value: value.clamp(range.min, range.max),
              min: range.min,
              max: range.max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// The four theme options as plain text boxes, each in the colours of the
/// theme it switches to. "تلقائي" has no colours of its own (it follows the
/// phone's light or dark mode), so it is a plain box with an auto icon.
class ThemeOptions extends StatelessWidget {
  const ThemeOptions({super.key, required this.selected, required this.onSelected});

  final ThemePreference selected;
  final ValueChanged<ThemePreference> onSelected;

  static List<(ThemePreference, String)> get _options => [
    (ThemePreference.system, AppStrings.themeSystem),
    (ThemePreference.light, AppStrings.themeLight),
    (ThemePreference.sepia, AppStrings.themeSepia),
    (ThemePreference.dark, AppStrings.themeDark),
  ];

  @override
  Widget build(BuildContext context) {
    final current = AppPalette.of(context);
    return Row(
      textDirection: TextDirection.rtl,
      children: [
        for (final (i, (pref, label)) in _options.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _ThemeTile(
              preference: pref,
              label: label,
              selected: pref == selected,
              accent: current.primary,
              onTap: () => onSelected(pref),
            ),
          ),
        ],
      ],
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.preference,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final ThemePreference preference;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (light, dark) = (AppPalette.light, AppPalette.dark);
    final palette = switch (preference) {
      // Automatic has no look of its own: it uses the screen's current colours.
      ThemePreference.system => AppPalette.of(context),
      ThemePreference.light => light,
      ThemePreference.sepia => AppPalette.sepia,
      ThemePreference.dark => dark,
    };
    final radius = BorderRadius.circular(AppPalette.controlRadius);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: selected ? accent : palette.border, width: selected ? 2 : 1),
            // Automatic takes the softer control shade, so it never looks like the dark box beside it.
            color: preference == ThemePreference.system ? palette.controlSurface : palette.canvas,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (preference == ThemePreference.system) ...[
                Icon(Icons.brightness_auto_outlined, size: 17, color: palette.title),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: palette.title,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two lines of tafsir in the chosen size, line spacing and diacritics, so the
/// sliders can be judged without opening a tafsir.
class TafsirPreview extends StatelessWidget {
  const TafsirPreview({super.key, required this.settings, this.background});

  final ReaderSettings settings;

  /// The box behind the text, when the default would match the surface it sits on.
  final Color? background;

  static const _quote = 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ';
  static const _bracket = TextStyle(
    fontFamily: QuranFontConfig.family,
    fontFamilyFallback: QuranFontConfig.fallback,
    fontWeight: FontWeight.w400,
  );
  static const _text =
      ' الثَّنَاءُ عَلَى اللَّهِ بِصِفَاتِهِ الَّتِي كُلُّهَا أَوْصَافُ كَمَالٍ، وَبِنِعَمِهِ الظَّاهِرَةِ وَالْبَاطِنَةِ.';

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    String show(String t) => settings.showTashkeel ? t : stripTashkeel(t);
    final base = TextStyle(
      fontFamily: UiFonts.reading,
      fontWeight: UiFonts.readingWeight,
      fontSize: settings.tafsirFontSize,
      height: settings.tafsirLineHeight,
      color: palette.title,
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? palette.controlSurface,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
      ),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            // Brackets in the Hafs font, as in the tafsir sheet (Noto Naskh draws them like "·{").
            TextSpan(
              style: TextStyle(color: palette.primary, fontWeight: FontWeight.w600),
              children: [
                const TextSpan(text: '﴿', style: _bracket),
                TextSpan(text: show(_quote)),
                const TextSpan(text: '﴾', style: _bracket),
              ],
            ),
            TextSpan(text: show(_text)),
          ],
        ),
        textDirection: TextDirection.rtl,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
