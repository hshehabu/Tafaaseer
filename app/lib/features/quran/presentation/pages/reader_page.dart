import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_bar.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../tafsir/presentation/tafsir_sheet.dart';
import '../../domain/entities/mushaf_page.dart';
import '../providers/quran_providers.dart';
import '../widgets/mushaf_page_view.dart';
import '../widgets/page_scrubber.dart';
import '../widgets/reader_sheets.dart';
import '../widgets/search_sheet.dart';

/// The app's one screen: the Madani mushaf, page by page. Long-press an ayah
/// for its tafsir. A tap shows a slim title at the top (surah, juz, page) and
/// a bar at the bottom, under the thumb: the index, the reader's notes, jump
/// to an ayah, and settings, each as a sheet over the page.
class ReaderPage extends ConsumerStatefulWidget {
  const ReaderPage({super.key, required this.target, this.highlight = false});

  /// The ayah to open at; the reader shows the page it starts on.
  final AyahRef target;

  /// Briefly highlight [target] (after a jump or from a note).
  final bool highlight;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> {
  late final PageController _controller;
  late int _page;
  int? _highlighted;
  Timer? _saveTimer;
  Timer? _highlightTimer;
  Timer? _hintTimer;
  bool _hintVisible = true;

  /// Only the mushaf text: the top bar is hidden (toggled by a tap on the page).
  /// The app opens this way, so the first thing seen is the page itself.
  bool _immersive = true;

  /// The system bars' insets, kept at the largest seen. In focus mode Android
  /// hides the bars and reports zero insets; keeping the space they had stops
  /// the mushaf text from jumping or resizing when focus mode toggles.
  double _topInset = 0;
  double _bottomInset = 0;

  /// The page slider: the page it points at, and the page it was opened on
  /// (null while it is closed).
  final _scrubPage = ValueNotifier(1);
  int? _scrubOrigin;

  /// After a jump with the slider: the page to go back to, offered for a moment.
  int? _returnTo;
  Timer? _returnTimer;

  @override
  void initState() {
    super.initState();
    final repository = ref.read(quranRepositoryProvider);
    final location = repository.locate(widget.target);
    _page = location?.page ?? 1;
    _controller = PageController(initialPage: _page - 1);
    // One font size for every page, measured on a few ordinary pages with the real font.
    MushafFontScale.measure([
      for (final n in const [50, 150, 300, 450, 580]) repository.getPage(n),
    ]);
    if (widget.highlight && location != null) _flashHighlight(location.ayahId);
    _scheduleSave(); // the page it opens on counts as read too
    // The hint covers the bottom lines, so it only stays a few seconds.
    _hintTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _hintVisible = false);
    });
    // The system bars go away only after the first frame, which records their
    // height: the text keeps that space, so showing the bar later never moves it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _immersive) SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _highlightTimer?.cancel();
    _hintTimer?.cancel();
    _returnTimer?.cancel();
    _scrubPage.dispose();
    _controller.dispose();
    // Leaving the reader always brings the status and navigation bars back.
    if (_immersive) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// A tap on the page: focus mode hides our bar and the phone's status and
  /// navigation bars, leaving only the mushaf (as in Tarteel); another tap shows them.
  void _toggleFocus() {
    setState(() => _immersive = !_immersive);
    SystemChrome.setEnabledSystemUIMode(_immersive ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  void _flashHighlight(int ayahId) {
    _highlighted = ayahId;
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _highlighted = null);
    });
  }

  void _onPageChanged(int index) {
    setState(() => _page = index + 1);
    _scheduleSave();
  }

  /// Saves the page's first ayah as the reading position (D5), once the reader settles.
  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) ref.read(lastPositionProvider.notifier).update(ref.read(mushafPageProvider(_page)).firstAyah);
    });
  }

  Future<void> _openTafsir(int ayahId, {bool showNote = false}) async {
    HapticFeedback.selectionClick().ignore();
    _highlightTimer?.cancel();
    // The reader found the long-press: the hint has done its job.
    if (!ref.read(settingsProvider).tafsirHintSeen) {
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(tafsirHintSeen: true));
    }
    setState(() => _highlighted = ayahId);
    final ayah = await ref.read(quranRepositoryProvider).getAyahById(ayahId);
    if (ayah == null || !mounted) return;
    await showTafsirSheet(
      context,
      ayah: ayah,
      showNote: showNote,
      onAyahChanged: (next) {
        if (!mounted) return;
        setState(() => _highlighted = next.id);
        // Follow the sheet to the next page when the new ayah isn't on this one.
        if (!ref.read(mushafPageProvider(_page)).contains(next.id)) _controller.jumpToPage(next.page - 1);
      },
    );
    if (mounted) setState(() => _highlighted = null);
  }

  void _openScrubber() {
    HapticFeedback.mediumImpact().ignore();
    _scrubPage.value = _page;
    setState(() {
      _scrubOrigin = _page;
      _returnTo = null;
    });
  }

  void _scrubTo(int page) {
    if (page == _scrubPage.value) return;
    final starts = ref.read(quranRepositoryProvider).getPageStarts();
    // A tick at every new surah, and when back at the page being read.
    if (page == _scrubOrigin || starts[page - 1].surah != starts[_scrubPage.value - 1].surah) {
      HapticFeedback.selectionClick().ignore();
    }
    _scrubPage.value = page;
  }

  void _closeScrubber() => setState(() => _scrubOrigin = null);

  /// Let go: turn to the page the slider points at, with a way back.
  void _releaseScrubber() {
    final origin = _scrubOrigin;
    if (origin == null) return;
    final page = _scrubPage.value;
    _closeScrubber();
    if (page == origin) return;
    _controller.jumpToPage(page - 1);
    setState(() => _returnTo = origin);
    _returnTimer?.cancel();
    _returnTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _returnTo = null);
    });
  }

  ScrubHandle _scrubHandle({Widget? child, HitTestBehavior behavior = HitTestBehavior.translucent}) => ScrubHandle(
    behavior: behavior,
    onStart: _openScrubber,
    onMove: (pressX, x) {
      final origin = _scrubOrigin;
      if (origin == null) return;
      final width = MediaQuery.sizeOf(context).width;
      _scrubTo(pageUnderHeldFinger(origin: origin, pressX: pressX, x: x, width: width));
    },
    // Held and let go without choosing a page: the slider stays, to be dragged.
    onEnd: () {
      if (_scrubPage.value != _scrubOrigin) _releaseScrubber();
    },
    child: child,
  );

  String _surahNameOfPage(int page) {
    final surah = ref.read(quranRepositoryProvider).getPageStarts()[page - 1].surah;
    return AppStrings.surahName(surah, ref.read(surahsProvider).value?[surah - 1].nameAr ?? '');
  }

  Future<void> _search() async {
    final choice = await showSearchSheet(context);
    if (choice != null && mounted) _goTo(choice.ref, highlight: choice.highlight);
  }

  Future<void> _openIndex({int tab = 0}) async {
    final choice = await showIndexSheet(context, initialTab: tab);
    if (choice == null || !mounted) return;
    final ayahId = _goTo(choice.ref, highlight: choice.highlight);
    // A note picked from the list opens straight on that note.
    if (choice.openNote && ayahId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openTafsir(ayahId, showNote: true);
      });
    }
  }

  /// Turns to the page of [target], optionally marking the ayah for a moment.
  /// Returns the ayah's id, or null if there is no such ayah.
  int? _goTo(AyahRef target, {bool highlight = false}) {
    final location = ref.read(quranRepositoryProvider).locate(target);
    if (location == null) return null;
    if (highlight) setState(() => _flashHighlight(location.ayahId));
    _controller.jumpToPage(location.page - 1);
    return location.ayahId;
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(mushafPageProvider(_page));
    final showHint = _hintVisible && !ref.watch(settingsProvider.select((s) => s.tafsirHintSeen));
    final palette = AppPalette.of(context);
    final insets = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    _topInset = math.max(_topInset, insets.top);
    _bottomInset = math.max(_bottomInset, insets.bottom);
    // The page sits evenly between the top and bottom of the screen and never
    // moves: the title and the bar float over it.
    final lift = ((_topInset + _barHeight - _bottomInset) / 2).clamp(0.0, _barHeight);
    final scrubOrigin = _scrubOrigin;
    final scrubbing = scrubOrigin != null;
    final barHidden = _immersive || scrubbing;
    final returnTo = _returnTo;
    const animation = Duration(milliseconds: 220);

    // The top only says where the reader is; every action is in the bottom bar.
    // In portrait it is a slim line in the space between the phone's clock and
    // the first line of the page, so it covers no text.
    final title = _PageTitle(page: page, slim: !landscape, onTap: _openIndex);
    final bar = Padding(
      padding: EdgeInsets.fromLTRB(16, landscape ? insets.top + 4 : _topInset, 16, 8),
      child: Center(
        heightFactor: 1,
        child: _scrubHandle(
          child: landscape
              ? SoftGlass(radius: 21, opacity: 0.86, child: title)
              : Material(
                  color: palette.canvas.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(14),
                  child: title,
                ),
        ),
      ),
    );
    final bottomBar = SoftBar(
      children: [
        SoftBarButton(icon: Icons.format_list_bulleted_rounded, label: AppStrings.indexShort, onTap: _openIndex),
        SoftBarButton(icon: Icons.edit_note_rounded, label: AppStrings.myNote, onTap: () => _openIndex(tab: 2)),
        SoftBarButton(icon: Icons.search_rounded, label: AppStrings.searchShort, onTap: _search),
        SoftBarButton(
          icon: Icons.tune_rounded,
          label: AppStrings.settingsShort,
          onTap: () => showSettingsSheet(context),
        ),
      ],
    );

    // The bar floats over the page instead of taking space from it, so showing
    // or hiding it never resizes the mushaf text (a tap toggles it, as in Tarteel).
    // Back in focus mode brings the bars back first; otherwise it leaves the app.
    return PopScope(
      canPop: !_immersive && !scrubbing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        scrubbing ? _closeScrubber() : _toggleFocus();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: palette.brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          // The keyboard (jump to ayah) must not shrink the page: that re-lays out
          // the mushaf at a smaller size behind the dialog.
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              Padding(
                // Landscape pages scroll, so they use the whole height.
                padding: landscape
                    ? EdgeInsets.zero
                    : EdgeInsets.only(top: _topInset + _barHeight - lift, bottom: _bottomInset + lift),
                // The next page sits to the left, as in a printed mushaf, in English too.
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: PageView.builder(
                    controller: _controller,
                    physics: const _EasyPageTurnPhysics(),
                    itemCount: MushafConfig.pageCount,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, index) => LayoutBuilder(
                      builder: (context, box) {
                        final page = _PageFrame(
                          pageNumber: index + 1,
                          numberHandle: landscape
                              ? (number) => _scrubHandle(behavior: HitTestBehavior.opaque, child: number)
                              : null,
                          child: MushafPageView(
                            pageNumber: index + 1,
                            highlightedAyahId: _highlighted,
                            onAyahLongPress: _openTafsir,
                            onTap: _toggleFocus,
                          ),
                        );
                        if (box.maxWidth <= box.maxHeight) return page;
                        // Landscape: the page takes the full width at a readable size and
                        // scrolls up and down, instead of shrinking to fit the short height.
                        return SingleChildScrollView(
                          child: SizedBox(height: box.maxWidth * _landscapePageAspect, child: page),
                        );
                      },
                    ),
                  ),
                ),
              ),
              // Around the page number: hold it to slide through the mushaf. Taps
              // and swipes still reach the page underneath.
              if (!landscape)
                Positioned(
                  left: size.width / 2 - 70,
                  width: 140,
                  bottom: 0,
                  height: _bottomInset + lift + 22,
                  child: _scrubHandle(),
                ),
              if (showHint)
                PositionedDirectional(
                  start: 16,
                  end: 16,
                  // Above the bottom bar when it is showing.
                  bottom: _immersive ? 24 : 96,
                  child: const SafeArea(child: _LongPressHint()),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: barHidden,
                  child: AnimatedSlide(
                    offset: barHidden ? const Offset(0, 1.3) : Offset.zero,
                    duration: animation,
                    curve: Curves.easeOut,
                    child: AnimatedOpacity(opacity: barHidden ? 0 : 1, duration: animation, child: bottomBar),
                  ),
                ),
              ),
              // The phone's clock and icons stay readable over a landscape page.
              if (!_immersive && landscape)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: insets.top,
                  child: IgnorePointer(child: ColoredBox(color: palette.canvas.withValues(alpha: 0.9))),
                ),
              // Under the slider the page pales a little; a tap on it closes the slider.
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !scrubbing,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _closeScrubber,
                    child: AnimatedContainer(
                      duration: animation,
                      color: palette.canvas.withValues(alpha: scrubbing ? 0.6 : 0),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedSwitcher(
                  duration: animation,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, shown) => FadeTransition(
                    opacity: shown,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(shown),
                      child: child,
                    ),
                  ),
                  child: scrubbing
                      ? PageScrubber(
                          page: _scrubPage,
                          origin: scrubOrigin,
                          surahNameOf: _surahNameOfPage,
                          juzOf: (page) => ref.read(quranRepositoryProvider).getPageStarts()[page - 1].juz,
                          onChanged: _scrubTo,
                          onReleased: _releaseScrubber,
                        )
                      : returnTo != null
                      ? _ReturnPill(
                          key: ValueKey(returnTo),
                          page: returnTo,
                          // Above the bottom bar when it is showing, else under the page number.
                          bottom: _immersive ? math.max(6, (_bottomInset + lift - 40) / 2) : _bottomInset + 84,
                          onTap: () {
                            setState(() => _returnTo = null);
                            _controller.jumpToPage(returnTo - 1);
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: _immersive,
                  child: AnimatedSlide(
                    offset: _immersive ? const Offset(0, -1) : Offset.zero,
                    duration: animation,
                    curve: Curves.easeOut,
                    child: AnimatedOpacity(opacity: _immersive ? 0 : 1, duration: animation, child: bar),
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

/// The reader's slim top bar: one line, so the mushaf keeps most of the screen.
const _barHeight = 48.0;

/// "Back to page 350", for a few seconds after a jump with the slider.
class _ReturnPill extends StatelessWidget {
  const _ReturnPill({super.key, required this.page, required this.bottom, required this.onTap});

  final int page;
  final double bottom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Center(
        heightFactor: 1,
        child: SoftGlass(
          radius: 20,
          opacity: 0.94,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.undo_rounded, size: 18, color: palette.primary),
                  const SizedBox(width: 8),
                  Text(
                    AppStrings.backToPage(page),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: palette.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageTitle extends ConsumerWidget {
  const _PageTitle({required this.page, required this.slim, required this.onTap});

  final MushafPage page;
  final bool slim;

  /// Opens the index: the title is the way to move around the mushaf.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surahs = ref.watch(surahsProvider).value;
    final name = surahs == null ? '' : AppStrings.surahName(page.surah, surahs[page.surah - 1].nameAr);
    final palette = AppPalette.of(context);
    // One line: the surah name and a small arrow (it opens the index), then the
    // juz and page in small muted text.
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).appBarTheme.titleTextStyle?.copyWith(fontSize: slim ? 15 : 17, height: slim ? 1.3 : null),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          AppStrings.joinFacts([AppStrings.juz(page.juz), AppStrings.pageShort(page.number)]),
          style: TextStyle(fontSize: 12.5, height: slim ? 1.3 : null, color: palette.muted),
        ),
      ],
    );
    return Semantics(
      button: true,
      label: AppStrings.openIndex,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppPalette.controlRadius),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: slim ? 1 : 8),
          child: title,
        ),
      ),
    );
  }
}

/// Page margins and the page number under the text.
/// Landscape pages are this many times as tall as they are wide (a printed
/// Madani page is about 1.5), so the text keeps its portrait proportions.
const _landscapePageAspect = 1.5;

class _PageFrame extends StatelessWidget {
  const _PageFrame({required this.pageNumber, required this.child, this.numberHandle});

  final int pageNumber;
  final Widget child;

  /// Makes the page number something to hold.
  final Widget Function(Widget number)? numberHandle;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    // The stacked page edges of a mushaf, on each page's outer edge: odd pages
    // sit on the right of a spread, so their outer edge is on the right; even
    // pages on the left. The lines move with the page during a swipe.
    final boundOnLeft = pageNumber.isEven;
    // A faint capsule: the number can be held.
    final number = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: palette.controlSurface, borderRadius: BorderRadius.circular(10)),
      child: Text(AppStrings.n(pageNumber), style: TextStyle(fontSize: 13, color: palette.muted)),
    );
    final edge = SizedBox(
      width: 4,
      child: CustomPaint(painter: _PageEdgePainter(palette.border.withValues(alpha: 0.5))),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (boundOnLeft) edge,
          Expanded(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                // Narrow side margins, as in Tarteel: the width sets the mushaf font size.
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 2),
                child: Column(
                  children: [
                    Expanded(child: child),
                    const SizedBox(height: 4),
                    numberHandle?.call(Padding(padding: const EdgeInsets.fromLTRB(40, 8, 40, 14), child: number)) ??
                        number,
                  ],
                ),
              ),
            ),
          ),
          if (!boundOnLeft) edge,
        ],
      ),
    );
  }
}

/// Three hairlines down the outer edge, like the stacked pages of a mushaf.
class _PageEdgePainter extends CustomPainter {
  _PageEdgePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.6;
    for (final x in const [0.5, 2.0, 3.5]) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_PageEdgePainter old) => old.color != color;
}

class _LongPressHint extends ConsumerWidget {
  const _LongPressHint();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.brightness == Brightness.dark ? palette.secondaryNeutral : palette.canvas,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.touch_app_outlined, color: palette.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(AppStrings.longPressHint, style: TextStyle(color: palette.title)),
            ),
            TextButton(
              onPressed: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(tafsirHintSeen: true)),
              child: Text(AppStrings.gotIt),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page turns that follow the finger: any flick turns the page in its
/// direction, however short. Only a slow drag that stops snaps back to the
/// nearest page. (PageView's own physics turn the page only past halfway.)
class _EasyPageTurnPhysics extends ScrollPhysics {
  const _EasyPageTurnPhysics({super.parent});

  /// Slower than this (logical px/s) counts as letting go, not a flick.
  static const _flick = 80.0;

  @override
  _EasyPageTurnPhysics applyTo(ScrollPhysics? ancestor) => _EasyPageTurnPhysics(parent: buildParent(ancestor));

  @override
  double get minFlingVelocity => _flick;

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final atStart = velocity <= 0 && position.pixels <= position.minScrollExtent;
    final atEnd = velocity >= 0 && position.pixels >= position.maxScrollExtent;
    if (atStart || atEnd) return super.createBallisticSimulation(position, velocity);

    final width = position.viewportDimension;
    final page = position.pixels / width;
    final double target;
    if (velocity > _flick) {
      target = page.floorToDouble() + 1;
    } else if (velocity < -_flick) {
      target = page.ceilToDouble() - 1;
    } else {
      target = page.roundToDouble();
    }
    final pixels = (target * width).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((pixels - position.pixels).abs() < toleranceFor(position).distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, pixels, velocity, tolerance: toleranceFor(position));
  }

  @override
  bool get allowImplicitScrolling => false;
}
