import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_choice.dart';
import '../../domain/entities/reader_settings.dart';
import '../settings_providers.dart';

/// Reader settings, shown in a sheet over the mushaf so changes (the theme
/// above all) can be seen on the page while choosing.
class SettingsView extends ConsumerWidget {
  const SettingsView({super.key, this.controller, required this.onShowIntro});

  final VoidCallback onShowIntro;

  /// The sheet's scroll controller, so dragging the list also moves the sheet.
  final ScrollController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final settingsController = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);

    return ListView(
      controller: controller,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ListTile(title: Text(AppStrings.language, style: theme.textTheme.titleSmall)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SoftChoice(
            options: const [(AppLanguage.arabic, 'العربية'), (AppLanguage.english, 'English')],
            selected: AppLanguage.current,
            onSelected: (l) => settingsController.update((c) => c.copyWith(language: l)),
          ),
        ),
        ListTile(title: Text(AppStrings.theme, style: theme.textTheme.titleSmall)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ThemeOptions(
            selected: settings.theme,
            onSelected: (t) => settingsController.update((c) => c.copyWith(theme: t)),
          ),
        ),
        const SizedBox(height: 12),
        TafsirSizeSlider(
          settings: settings,
          onChanged: (v) => settingsController.update((c) => c.copyWith(tafsirFontSize: v)),
        ),
        _SliderTile(
          label: AppStrings.tafsirLineHeight,
          value: settings.tafsirLineHeight,
          range: ReaderSettings.lineHeightRange,
          display: AppStrings.decimal(settings.tafsirLineHeight, 1),
          onChanged: (v) => settingsController.update((c) => c.copyWith(tafsirLineHeight: v)),
        ),
        TafsirPreview(settings: settings),
        SwitchListTile(
          title: Text(AppStrings.showTashkeel),
          value: settings.showTashkeel,
          onChanged: (v) => settingsController.update((c) => c.copyWith(showTashkeel: v)),
        ),
        SwitchListTile(
          title: Text(AppStrings.hideIsnad),
          subtitle: Text(AppStrings.hideIsnadHint),
          value: settings.hideIsnad,
          onChanged: (v) => settingsController.update((c) => c.copyWith(hideIsnad: v)),
        ),
        const Divider(height: 32),
        ListTile(
          leading: const Icon(Icons.waving_hand_outlined),
          title: Text(AppStrings.showIntro),
          onTap: onShowIntro,
        ),
        ListTile(
          title: Text(AppStrings.sources, style: theme.textTheme.titleSmall),
          subtitle: Padding(padding: const EdgeInsets.only(top: 8), child: Text(AppStrings.sourcesBody)),
        ),
      ],
    );
  }
}

/// The tafsir text size, here and in the introduction.
class TafsirSizeSlider extends StatelessWidget {
  const TafsirSizeSlider({super.key, required this.settings, required this.onChanged});

  final ReaderSettings settings;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => _SliderTile(
    label: AppStrings.tafsirFontSize,
    value: settings.tafsirFontSize,
    range: ReaderSettings.tafsirFontRange,
    display: AppStrings.n(settings.tafsirFontSize.round()),
    onChanged: onChanged,
  );
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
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
    return ListTile(
      title: Text(label),
      trailing: Text(display),
      subtitle: Slider(value: value.clamp(range.min, range.max), min: range.min, max: range.max, onChanged: onChanged),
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
  const TafsirPreview({super.key, required this.settings});

  final ReaderSettings settings;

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
        color: palette.controlSurface,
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
