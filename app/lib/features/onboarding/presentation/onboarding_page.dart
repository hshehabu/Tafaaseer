import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/domain/ayah_ref.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/quran_text.dart';
import '../../quran/presentation/providers/quran_providers.dart';
import '../../quran/presentation/widgets/page_scrubber.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../settings/presentation/widgets/reading_options.dart';
import '../../tafsir/presentation/providers/tafsir_providers.dart';

/// "With hardship comes ease": the ayah to try the long press on.
const _sample = AyahRef(94, 5);

/// From al-Muyassar on it: the words the introduction highlights.
const _sampleWords = 'فإن مع الضيق فرجًا';

/// The sample ayah and what al-Muyassar says about it.
final _sampleProvider = FutureProvider.autoDispose<({String ayah, String tafsir})>((ref) async {
  final ayah = (await ref.watch(quranRepositoryProvider).getAyah(_sample))!;
  final tafsirs = await ref.watch(getAyahTafsirsProvider)(ayah.id);
  final document = await ref.watch(tafsirRepositoryProvider).getDocument(tafsirs.entries[tafsirs.initialIndex].id);
  return (ayah: ayah.text, tafsir: document.toPlainText(includeIsnad: false));
});

/// The introduction, shown once: what the app is, its two
/// gestures (tried for real), highlights and notes, and how it should look. Every step has the same shape
/// as in the Khatmah app: soft content, and one button pinned at the bottom.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const _steps = 5;
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) =>
      _pages.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeInOut);

  void _next() => _page < _steps - 1 ? _goTo(_page + 1) : widget.onDone();

  void _switchLanguage() => ref
      .read(settingsProvider.notifier)
      .update((s) => s.copyWith(language: AppLanguage.isEnglish ? AppLanguage.arabic : AppLanguage.english));

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: palette.brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                _buildTop(palette),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: const [_Welcome(), _TryIt(), _Slide(), _Notes(), _Look()],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _next,
                      child: Text(switch (_page) {
                        0 => AppStrings.start,
                        const (_steps - 1) => AppStrings.openMushaf,
                        _ => AppStrings.next,
                      }, style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Back, where we are, and the other language.
  Widget _buildTop(AppPalette palette) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 16, 4),
    child: Row(
      children: [
        SizedBox(
          width: 88,
          height: 48,
          child: _page == 0
              ? null
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                    tooltip: AppStrings.back,
                    icon: const Icon(Icons.arrow_back_rounded, size: 22),
                    onPressed: () => _goTo(_page - 1),
                  ),
                ),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _steps; i++)
                Flexible(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 20,
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i <= _page ? palette.primary : palette.secondaryNeutral,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: 88,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              child: ActionChip(
                avatar: Icon(Icons.translate_rounded, size: 15, color: palette.primaryDark),
                label: Text(AppStrings.otherLanguage),
                onPressed: _switchLanguage,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The shape every step shares: centred when it fits, scrolling when it doesn't.
class _Step extends StatelessWidget {
  const _Step({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w700, color: palette.title),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.5, color: palette.muted),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: palette.secondaryNeutral, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: palette.primaryDark),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w600, color: palette.title),
            ),
          ),
        ],
      ),
    );
    return _Step(
      children: [
        Center(
          child: Container(
            width: 136,
            height: 136,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: palette.controlSurface, shape: BoxShape.circle),
            child: const AppLogo(size: 84),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          AppStrings.appName,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppLanguage.isEnglish ? UiFonts.latin : UiFonts.classical,
            fontSize: AppLanguage.isEnglish ? 34 : 42,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: palette.title,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          AppStrings.welcomeTagline,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.5, color: palette.muted),
        ),
        const SizedBox(height: 26),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: palette.controlSurface,
            borderRadius: BorderRadius.circular(AppPalette.cardRadius),
          ),
          child: Column(
            children: [
              point(Icons.menu_book_rounded, AppStrings.welcomePoint1),
              point(Icons.edit_note_rounded, AppStrings.welcomePoint2),
              point(Icons.cloud_off_rounded, AppStrings.welcomePoint3),
            ],
          ),
        ),
      ],
    );
  }
}

/// Opening a tafsir, on a real ayah with its real tafsir.
class _TryIt extends ConsumerStatefulWidget {
  const _TryIt();

  @override
  ConsumerState<_TryIt> createState() => _TryItState();
}

class _TryItState extends ConsumerState<_TryIt> with AutomaticKeepAliveClientMixin {
  bool _pressed = false;

  @override
  bool get wantKeepAlive => true;

  void _press() {
    HapticFeedback.selectionClick().ignore();
    setState(() => _pressed = true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = AppPalette.of(context);
    final sample = ref.watch(_sampleProvider).value;
    return _Step(
      children: [
        _Heading(
          _pressed ? AppStrings.tryDone : AppStrings.tryTitle,
          _pressed ? AppStrings.tryMore : AppStrings.tryBody,
        ),
        GestureDetector(
          // Tapping counts too: the card is small, so a tap is a tap on its number.
          onTap: _press,
          onLongPress: _press,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: _pressed ? palette.secondaryNeutral : palette.controlSurface,
              borderRadius: BorderRadius.circular(AppPalette.cardRadius),
            ),
            child: QuranText(sample?.ayah ?? '', fontSize: 27, textAlign: TextAlign.center, color: palette.mushafInk),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _pressed && sample != null
              ? Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppPalette.cardRadius),
                    border: Border.all(color: palette.secondaryNeutral),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.tafsirName('muyassar', 'التفسير الميسر'),
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: palette.primary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sample.tafsir,
                        textDirection: TextDirection.rtl,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: UiFonts.reading,
                          fontWeight: UiFonts.readingWeight,
                          fontSize: 17,
                          height: 1.8,
                          color: palette.body,
                        ),
                      ),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Icon(Icons.touch_app_outlined, size: 40, color: palette.primary),
                ),
        ),
      ],
    );
  }
}

/// The page slider, on a small page that works as the reader's does.
class _Slide extends ConsumerStatefulWidget {
  const _Slide();

  @override
  ConsumerState<_Slide> createState() => _SlideState();
}

class _SlideState extends ConsumerState<_Slide> with AutomaticKeepAliveClientMixin {
  /// Al-Kahf, in the middle of the mushaf: there is room to slide both ways.
  int _page = 295;
  late final _pointed = ValueNotifier(_page);
  bool _open = false;
  bool _done = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _pointed.dispose();
    super.dispose();
  }

  ({int surah, int juz}) _startOf(int page) => ref.read(quranRepositoryProvider).getPageStarts()[page - 1];

  String _surahNameOf(int page) {
    final surah = _startOf(page).surah;
    return AppStrings.surahName(surah, ref.read(surahsProvider).value?[surah - 1].nameAr ?? '');
  }

  void _start() {
    HapticFeedback.vibrate().ignore();
    _pointed.value = _page;
    setState(() => _open = true);
  }

  void _pointAt(int page) {
    if (_startOf(page).surah != _startOf(_pointed.value).surah) HapticFeedback.selectionClick().ignore();
    _pointed.value = page;
  }

  void _release() => setState(() {
    _open = false;
    _done = _done || _pointed.value != _page;
    _page = _pointed.value;
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = AppPalette.of(context);
    ref.watch(surahsProvider);
    return _Step(
      children: [
        _Heading(
          _done ? AppStrings.slideDone : AppStrings.slideTitle,
          _done ? AppStrings.slideMore : AppStrings.slideBody,
        ),
        Container(
          height: 310,
          decoration: BoxDecoration(
            color: palette.controlSurface,
            borderRadius: BorderRadius.circular(AppPalette.cardRadius),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _open ? 0.4 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      Text(
                        _surahNameOf(_page),
                        style: TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w700, color: palette.title),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(34, 14, 34, 0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              for (var i = 0; i < 6; i++)
                                Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: palette.secondaryNeutral,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      ScrubHandle(
                        behavior: HitTestBehavior.opaque,
                        onStart: _start,
                        onMove: (pressX, x) => _pointAt(
                          pageUnderHeldFinger(
                            origin: _page,
                            pressX: pressX,
                            x: x,
                            width: MediaQuery.sizeOf(context).width,
                          ),
                        ),
                        // Held and let go without sliding: it stays, to be dragged.
                        onEnd: () {
                          if (_pointed.value != _page) _release();
                        },
                        child: Padding(
                          // Room below the number for the hand that shows the move.
                          padding: const EdgeInsets.fromLTRB(48, 14, 48, 44),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                            decoration: BoxDecoration(
                              color: palette.canvas,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: palette.primary.withValues(alpha: 0.5)),
                            ),
                            child: Text(
                              AppStrings.n(_page),
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.primary),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // A hand shows the move until it has been done once.
              if (!_open && !_done) const Positioned(left: 0, right: 0, bottom: 6, child: _HoldHint()),
              if (_open) ...[
                Positioned.fill(
                  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => _open = false)),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: PageScrubber(
                    page: _pointed,
                    origin: _page,
                    surahNameOf: _surahNameOf,
                    juzOf: (page) => _startOf(page).juz,
                    onChanged: _pointAt,
                    onReleased: _release,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A hand that presses the page number, holds it (a ring grows under the
/// finger), slides, and lets go, over and over. It never takes a touch.
class _HoldHint extends StatefulWidget {
  const _HoldHint();

  @override
  State<_HoldHint> createState() => _HoldHintState();
}

class _HoldHintState extends State<_HoldHint> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat(count: _times);

  /// Enough to be seen; then it rests, out of the way.
  static const _times = 5;

  static const _size = 44.0;

  /// The index fingertip in the hand icon, from its top-left corner.
  static const _tip = Offset(19, 4);

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  /// [t] as 0 to 1 between [from] and [to] of the loop, eased.
  static double _span(double t, double from, double to) =>
      Curves.easeInOut.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final slide = Directionality.of(context) == TextDirection.rtl ? 54.0 : -54.0;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _loop,
        builder: (context, _) {
          final t = _loop.value;
          final opacity = _span(t, 0, 0.12) * (1 - _span(t, 0.78, 0.9));
          final down = 1 - _span(t, 0, 0.16);
          final hold = _span(t, 0.16, 0.42);
          final dx = slide * _span(t, 0.46, 0.76);
          return Opacity(
            opacity: opacity,
            child: Center(
              child: Transform.translate(
                offset: Offset(_size / 2 - _tip.dx + dx, 26 * down),
                child: SizedBox(
                  width: _size,
                  height: _size,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // The hold: a soft ring spreads from the fingertip.
                      Positioned(
                        left: _tip.dx - 20,
                        top: _tip.dy - 20,
                        child: Opacity(
                          opacity: t < 0.16 || t > 0.78 ? 0 : 0.35 * (1 - hold * 0.6),
                          child: Transform.scale(
                            scale: 0.4 + hold * 0.8,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: palette.primary),
                            ),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.touch_app_rounded,
                        size: _size,
                        color: palette.title,
                        shadows: [Shadow(color: palette.canvas, blurRadius: 6)],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// What the reader can add, on one small card: a highlight in the tafsir, and
/// a note of words, a photo and a voice.
class _Notes extends ConsumerWidget {
  const _Notes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    // The pieces arrive one after another.
    Widget piece(int order, IconData icon, Widget child) => TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 500 + 300 * order),
      curve: Interval(300 * order / (500 + 300 * order), 1, curve: Curves.easeOutCubic),
      builder: (context, shown, child) => Opacity(
        opacity: shown,
        child: Transform.translate(offset: Offset(0, 10 * (1 - shown)), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: palette.primary),
            const SizedBox(width: 14),
            Expanded(child: child),
          ],
        ),
      ),
    );
    final soft = BoxDecoration(color: palette.secondaryNeutral, borderRadius: BorderRadius.circular(16));
    return _Step(
      children: [
        _Heading(AppStrings.notesTitle, AppStrings.notesBody),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: BoxDecoration(
            color: palette.controlSurface,
            borderRadius: BorderRadius.circular(AppPalette.cardRadius),
          ),
          child: Column(
            children: [
              QuranText(
                ref.watch(_sampleProvider).value?.ayah ?? '',
                fontSize: 22,
                textAlign: TextAlign.center,
                color: palette.mushafInk,
              ),
              piece(
                1,
                Icons.border_color_outlined,
                const Align(alignment: AlignmentDirectional.centerStart, child: _MarkedWords()),
              ),
              piece(
                2,
                Icons.edit_outlined,
                Text(AppStrings.notesSample, style: TextStyle(fontSize: 15.5, height: 1.5, color: palette.body)),
              ),
              piece(
                3,
                Icons.photo_camera_outlined,
                Container(
                  height: 68,
                  decoration: soft,
                  child: Icon(Icons.landscape_rounded, size: 38, color: palette.primary.withValues(alpha: 0.35)),
                ),
              ),
              piece(
                4,
                Icons.mic_none_rounded,
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: soft,
                  child: Row(
                    children: [
                      for (final height in const [8.0, 16.0, 24.0, 12.0, 20.0, 28.0, 14.0, 22.0, 10.0, 18.0, 8.0])
                        Container(
                          width: 3,
                          height: height,
                          margin: const EdgeInsetsDirectional.only(end: 5),
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      const Spacer(),
                      Text(
                        AppStrings.duration(const Duration(seconds: 32)),
                        style: TextStyle(fontSize: 13, color: palette.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Words of a tafsir, with the marker sweeping over them from the right.
class _MarkedWords extends StatelessWidget {
  const _MarkedWords();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: TweenAnimationBuilder(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 1500),
            // Once the words are there.
            curve: const Interval(0.5, 1, curve: Curves.easeInOut),
            builder: (context, width, stroke) =>
                FractionallySizedBox(alignment: Alignment.centerRight, widthFactor: width, child: stroke),
            child: DecoratedBox(
              decoration: BoxDecoration(color: palette.markers.first, borderRadius: BorderRadius.circular(7)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            _sampleWords,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: UiFonts.reading,
              fontWeight: UiFonts.readingWeight,
              fontSize: 17,
              height: 1.7,
              color: palette.body,
            ),
          ),
        ),
      ],
    );
  }
}

class _Look extends ConsumerWidget {
  const _Look();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return _Step(
      children: [
        _Heading(AppStrings.lookTitle, AppStrings.lookBody),
        ThemeOptions(
          selected: settings.theme,
          onSelected: (t) => controller.update((s) => s.copyWith(theme: t)),
        ),
        const SizedBox(height: 20),
        TafsirSizeSlider(
          settings: settings,
          onChanged: (v) => controller.update((s) => s.copyWith(tafsirFontSize: v)),
        ),
        TafsirPreview(settings: settings),
      ],
    );
  }
}
