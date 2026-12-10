import 'package:flutter/cupertino.dart' show CupertinoPageRoute, CupertinoPageTransition;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/device/feedback.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_choice.dart';
import '../../domain/entities/reader_settings.dart';
import '../settings_providers.dart';
import '../widgets/reading_options.dart';

/// Reader settings on a screen of their own, which slides in from the left,
/// where its button is.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key, required this.onShowIntro});

  final void Function(BuildContext context) onShowIntro;

  static Route<void> route({required void Function(BuildContext context) onShowIntro}) =>
      _FromLeftRoute(builder: (_) => SettingsPage(onShowIntro: onShowIntro));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final update = ref.read(settingsProvider.notifier).update;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.settings)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              _Card(
                icon: Icons.palette_outlined,
                title: AppStrings.theme,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                    child: ThemeOptions(
                      selected: settings.theme,
                      onSelected: (t) => update((c) => c.copyWith(theme: t)),
                    ),
                  ),
                ],
              ),
              _Card(
                icon: Icons.language_rounded,
                title: AppStrings.language,
                trailing: SizedBox(
                  width: 184,
                  child: SoftChoice(
                    trackColor: AppPalette.of(context).canvas,
                    options: const [(AppLanguage.arabic, 'العربية'), (AppLanguage.english, 'English')],
                    selected: AppLanguage.current,
                    onSelected: (l) => update((c) => c.copyWith(language: l)),
                  ),
                ),
              ),
              _Card(
                icon: Icons.menu_book_outlined,
                title: AppStrings.readingPreferences,
                children: [
                  TafsirPreview(settings: settings, background: AppPalette.of(context).canvas),
                  TafsirSizeSlider(
                    settings: settings,
                    onChanged: (v) => update((c) => c.copyWith(tafsirFontSize: v)),
                  ),
                  SettingSlider(
                    label: AppStrings.tafsirLineHeight,
                    value: settings.tafsirLineHeight,
                    range: ReaderSettings.lineHeightRange,
                    display: AppStrings.decimal(settings.tafsirLineHeight, 1),
                    onChanged: (v) => update((c) => c.copyWith(tafsirLineHeight: v)),
                  ),
                  const _Divider(),
                  _Row(
                    glyph: 'عَ',
                    title: AppStrings.showTashkeel,
                    trailing: Switch(
                      value: settings.showTashkeel,
                      onChanged: (v) => update((c) => c.copyWith(showTashkeel: v)),
                    ),
                    onTap: () => update((c) => c.copyWith(showTashkeel: !c.showTashkeel)),
                  ),
                  const _Divider(),
                  _Row(
                    icon: Icons.link_rounded,
                    title: AppStrings.hideIsnad,
                    subtitle: AppStrings.hideIsnadHint,
                    trailing: Switch(
                      value: settings.hideIsnad,
                      onChanged: (v) => update((c) => c.copyWith(hideIsnad: v)),
                    ),
                    onTap: () => update((c) => c.copyWith(hideIsnad: !c.hideIsnad)),
                  ),
                ],
              ),
              _Card(
                icon: Icons.tune_rounded,
                title: AppStrings.general,
                children: [
                  _Row(
                    icon: Icons.light_mode_outlined,
                    title: AppStrings.keepAwake,
                    trailing: Switch(
                      value: settings.keepAwake,
                      onChanged: (v) => update((c) => c.copyWith(keepAwake: v)),
                    ),
                    onTap: () => update((c) => c.copyWith(keepAwake: !c.keepAwake)),
                  ),
                  const _Divider(),
                  _Row(
                    icon: Icons.play_arrow_rounded,
                    title: AppStrings.showIntro,
                    trailing: const _Chevron(),
                    onTap: () => onShowIntro(context),
                  ),
                  const _Divider(),
                  _Row(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: AppStrings.sendFeedback,
                    trailing: const _Chevron(icon: Icons.open_in_new_rounded),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      if (await AppFeedback.open()) return;
                      messenger.showSnackBar(SnackBar(content: Text(AppStrings.noBrowser)));
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Moves as a right-to-left page does, in English too: in from the left, and
/// back there with a swipe from the right edge. The pages keep their own direction.
class _FromLeftRoute extends CupertinoPageRoute<void> {
  _FromLeftRoute({required super.builder});

  static Widget _rightToLeft(BuildContext context, Widget child, Widget Function(BuildContext, Widget) move) {
    final own = Directionality.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Builder(
        builder: (context) => move(context, Directionality(textDirection: own, child: child)),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _rightToLeft(
    context,
    child,
    (context, child) => super.buildTransitions(context, animation, secondaryAnimation, child),
  );

  /// The mushaf underneath gives way in the same direction.
  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (context, animation, secondaryAnimation, allowSnapshotting, child) => _rightToLeft(
        context,
        child ?? const SizedBox.shrink(),
        (context, child) =>
            CupertinoPageTransition.delegatedTransition(
              context,
              animation,
              secondaryAnimation,
              allowSnapshotting,
              child,
            ) ??
            child,
      );
}

/// One soft card: an icon and a title, then its rows. A short setting keeps
/// its control on the title line instead.
class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.title, this.trailing, this.children = const []});

  final IconData icon;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: palette.controlSurface,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(bottom: children.isEmpty ? 0 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                child: Row(
                  children: [
                    Icon(icon, size: 22, color: palette.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: palette.title),
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// A setting in a card: a small round icon, its name, and its control.
class _Row extends StatelessWidget {
  const _Row({this.icon, this.glyph, required this.title, this.subtitle, required this.trailing, required this.onTap});

  final IconData? icon;

  /// A letter in place of [icon], for the diacritics.
  final String? glyph;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: palette.canvas, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: glyph != null
                  ? Text(
                      glyph!,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: UiFonts.reading,
                        fontSize: 19,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: palette.primary,
                      ),
                    )
                  : Icon(icon, size: 20, color: palette.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: palette.title),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(fontSize: 13, height: 1.35, color: palette.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, indent: 66, endIndent: 18, color: AppPalette.of(context).canvas);
}

/// Points the way the page moves: right in English, left in Arabic.
class _Chevron extends StatelessWidget {
  const _Chevron({this.icon});

  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Icon(icon ?? Icons.chevron_right_rounded, size: icon == null ? 24 : 19, color: AppPalette.of(context).muted),
  );
}
