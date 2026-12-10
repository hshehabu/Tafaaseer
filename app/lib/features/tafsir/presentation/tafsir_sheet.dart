import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/device/feedback.dart';
import '../../../core/domain/ayah_ref.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/quran_text.dart';
import '../../../core/widgets/soft_bar.dart';
import '../../notes/domain/note_body.dart';
import '../../notes/presentation/providers/note_audio_providers.dart';
import '../../notes/presentation/providers/note_photos_providers.dart';
import '../../notes/presentation/providers/notes_providers.dart';
import '../../notes/presentation/widgets/note_audio.dart';
import '../../quran/domain/entities/ayah.dart';
import '../../quran/presentation/providers/quran_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/entities/highlight.dart';
import '../domain/entities/tafsir_document.dart';
import '../domain/entities/tafsir_entry.dart';
import '../domain/usecases/get_ayah_tafsirs.dart';
import 'providers/highlights_providers.dart';
import 'providers/tafsir_providers.dart';
import 'widgets/ayah_note_editor.dart';
import 'widgets/ayah_picker.dart';
import 'widgets/handle_sized_sheet.dart';
import 'widgets/selection_menu.dart';
import 'widgets/tafsir_paragraph_view.dart';

/// Opens the tafsir sheet for [ayah]. This is the tafsir feature's public entry
/// point; the reader calls it on long-press (E1, E2). [onAyahChanged] fires when
/// the reader steps to the next or previous ayah inside the sheet, so the
/// mushaf page can move its highlight.
/// [showNote] opens on the reader's own note instead of a tafsir (from the notes list).
Future<void> showTafsirSheet(
  BuildContext context, {
  required Ayah ayah,
  ValueChanged<Ayah>? onAyahChanged,
  bool showNote = false,
}) {
  // The ayah being explained, shown above the sheet; it follows the reader
  // stepping to the next or previous ayah inside the sheet.
  final current = ValueNotifier(ayah);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // HandleSizedSheet draws the sheet's surface itself, so the space above
    // it is free for the ayah preview.
    backgroundColor: Colors.transparent,
    shape: const RoundedRectangleBorder(),
    elevation: 0,
    // Dark enough that the ayah card above the sheet stands out from the page.
    barrierColor: Colors.black.withValues(alpha: 0.3),
    // HandleSizedSheet does the dragging (text scroll and handle), so the modal's own drag is off.
    enableDrag: false,
    builder: (_) => HandleSizedSheet(
      above: (context) => _AyahPreview(ayah: current),
      builder: (context, scrollController) => TafsirSheet(
        initialAyah: ayah,
        scrollController: scrollController,
        onAyahChanged: (next) {
          current.value = next;
          onAyahChanged?.call(next);
        },
        showNote: showNote,
      ),
    ),
  ).whenComplete(current.dispose);
}

/// The ayah above the sheet, so it can be read with its tafsir even when the
/// sheet covers it on the page. Long ayahs (al-Baqarah 282) scroll inside.
class _AyahPreview extends StatelessWidget {
  const _AyahPreview({required this.ayah});

  final ValueListenable<Ayah> ayah;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    // In dark mode the page colour would melt into the dimmed page: the card
    // takes the raised surface and a stronger edge there.
    final dark = palette.brightness == Brightness.dark;
    return Material(
      color: dark ? palette.secondaryNeutral : palette.canvas,
      elevation: 2,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        side: BorderSide(color: dark ? palette.secondaryBorder : palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ValueListenableBuilder<Ayah>(
        valueListenable: ayah,
        // Stepping to another ayah: the card's height eases to the new ayah's
        // while the old text fades out inside it (clipped to the new size, so it
        // never props the card up and then lets it snap).
        builder: (context, value, _) => AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.bottomCenter,
              children: [
                for (final old in previous) Positioned.fill(child: ClipRect(child: old)),
                ?current,
              ],
            ),
            child: Scrollbar(
              key: ValueKey(value.id),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: QuranText(value.text, fontSize: 22, textAlign: TextAlign.center, color: palette.mushafInk),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TafsirSheet extends ConsumerStatefulWidget {
  const TafsirSheet({
    super.key,
    required this.initialAyah,
    required this.scrollController,
    this.onAyahChanged,
    this.showNote = false,
  });

  final Ayah initialAyah;
  final ScrollController scrollController;
  final ValueChanged<Ayah>? onAyahChanged;
  final bool showNote;

  @override
  ConsumerState<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends ConsumerState<TafsirSheet> with TickerProviderStateMixin {
  // Read up front: the last save follows dispose(), where reading providers isn't allowed.
  late final NoteRecorder _recorder;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _recorder = ref.read(noteRecorderProvider.notifier);
    // Leaving the app (or the screen turning off) takes the microphone away: keep what was recorded.
    _lifecycle = AppLifecycleListener(onPause: () => _recorder.finish().ignore());
  }

  late Ayah _ayah = widget.initialAyah;

  /// Fades the text in after a swipe to another tafsir, so the change is seen.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  /// Horizontal distance dragged so far in the current swipe.
  double _swipeDx = 0;

  /// The reader is scrolling down the text: the action bar is out of the way.
  bool _readingOn = false;

  /// How far the finger has scrolled in its current direction; positive is down the text.
  double _fingerScroll = 0;

  /// How far the tafsir text is shifted sideways: it follows the finger during
  /// a swipe (so the gesture is obvious), springs back if the swipe is too
  /// short, and slides in from the side after switching.
  late final AnimationController _shift = AnimationController.unbounded(vsync: this);

  static const _shiftMotion = Duration(milliseconds: 220);

  @override
  void dispose() {
    _lifecycle.dispose();
    // Closing the sheet saves a recording in progress.
    scheduleMicrotask(() => _recorder.finish().ignore());
    _fade.dispose();
    _shift.dispose();
    super.dispose();
  }

  /// The tafsir the reader picked; null means "the default" (al-Muyassar).
  /// Kept when stepping to the next ayah, so someone reading al-Tabari stays in al-Tabari.
  int? _selectedSourceId;
  int? _shownEntryId;

  /// The note pill is selected: the sheet shows the reader's own note instead of a tafsir.
  late bool _noteOpen = widget.showNote;

  ScrollController get _scroll => widget.scrollController;

  // Selecting and highlighting ----------------------------------------------

  final _area = GlobalKey<SelectionAreaState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _selection = TafsirSelection();

  /// Words are selected: their own menu shows, so the action bar steps aside.
  bool _selecting = false;

  void _setSelecting(bool selecting) {
    if (mounted && selecting != _selecting) setState(() => _selecting = selecting);
  }

  void _clearSelection() {
    _area.currentState?.selectableRegion
      ?..clearSelection()
      ..hideToolbar();
    _setSelecting(false);
  }

  /// The menu for [picks]: selected words, or a highlight that was tapped.
  Widget _buildMenu(
    TafsirEntry entry,
    List<TafsirParagraph> paragraphs,
    List<TextPick> picks, {
    required Offset above,
    required Offset below,
    required VoidCallback close,
    bool colorsOnly = false,
  }) {
    final stored = highlightsOf(ref.read(highlightsProvider), entry);
    final placed = [for (final h in stored) ?h.placedIn(paragraphs)];
    final marks = highlightsIn(placed, picks);
    final colors = {for (final h in marks) h.color};
    final text = _selection.textOf(picks);
    void then(VoidCallback action) {
      HapticFeedback.selectionClick().ignore();
      close();
      action();
    }

    return SelectionMenu(
      above: above,
      below: below,
      colorsOnly: colorsOnly,
      highlighted: marks.isNotEmpty,
      color: colors.length == 1 ? colors.single : null,
      onHighlight: (color) => then(
        () => ref.read(highlightsProvider.notifier).write(entry, [
          ...paintHighlights(placed, picks, paragraphs, color),
          // Words this version of the tafsir no longer has: kept, not shown.
          for (final h in stored)
            if (h.placedIn(paragraphs) == null) h,
        ]),
      ),
      onNote: () => then(() => _addToNote('«$text» (${entry.source.shortName})')),
      // No message: the phone shows its own.
      onCopy: () => then(() => Clipboard.setData(ClipboardData(text: text)).ignore()),
    );
  }

  void _openHighlight(TafsirEntry entry, List<TafsirParagraph> paragraphs, Highlight highlight, Offset position) {
    _clearSelection();
    final pick = (paragraph: highlight.paragraph, start: highlight.start, end: highlight.end);
    showGeneralDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: const Duration(milliseconds: 80),
      pageBuilder: (context, _, _) => _buildMenu(
        entry,
        paragraphs,
        [pick],
        above: position - const Offset(0, 14),
        below: position,
        close: () => Navigator.of(context).pop(),
        colorsOnly: true,
      ),
    ).ignore();
  }

  /// Puts [quote] at the end of the ayah's note.
  void _addToNote(String quote) {
    final ayah = _ayah.ref;
    final blocks = parseNote(ref.read(noteProvider(ayah)), ref.read(notePhotosOfProvider(ayah)));
    final last = (blocks.removeLast() as NoteText).text.trimRight();
    blocks.add(NoteText(last.isEmpty ? quote : '$last\n\n$quote'));
    ref.read(notesProvider.notifier).write(ayah, serializeNote(blocks));
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppStrings.addedToNotes),
          margin: sheetSnackMargin,
          duration: const Duration(seconds: 4),
          persist: false,
          action: SnackBarAction(
            label: AppStrings.open,
            onPressed: () {
              // Stepped to another ayah meanwhile: its note is not this one.
              if (mounted && _ayah.ref == ayah) _openNote();
            },
          ),
        ),
      );
  }

  TafsirEntry _selected(AyahTafsirs tafsirs) {
    final picked = tafsirs.entries.where((e) => e.source.id == _selectedSourceId);
    return picked.isNotEmpty ? picked.first : tafsirs.entries[tafsirs.initialIndex];
  }

  void _rememberScroll() {
    final id = _shownEntryId;
    if (id != null && _scroll.hasClients) ref.read(tafsirScrollMemoryProvider)[id] = _scroll.offset;
  }

  void _selectSource(int sourceId) {
    _clearSelection();
    _rememberScroll();
    setState(() {
      _selectedSourceId = sourceId;
      _noteOpen = false;
    });
  }

  void _openNote() {
    _clearSelection();
    _rememberScroll();
    setState(() => _noteOpen = true);
  }

  /// Moves to the neighbouring tafsir (the note, when there is one, comes
  /// first, as in the pill row). [forward] is the next pill along.
  void _swipeTo(AyahTafsirs tafsirs, TafsirEntry current, {required bool forward, required bool hasNotePill}) {
    final count = tafsirs.entries.length + (hasNotePill ? 1 : 0);
    final offset = hasNotePill ? 1 : 0;
    final index = _noteOpen ? 0 : offset + tafsirs.entries.indexWhere((e) => e.id == current.id);
    final target = index + (forward ? 1 : -1);
    if (target < 0 || target >= count) {
      _shift.animateTo(0, duration: _shiftMotion, curve: Curves.easeOut);
      return;
    }
    HapticFeedback.selectionClick().ignore();
    if (!ref.read(settingsProvider).swipeHintSeen) {
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(swipeHintSeen: true));
    }
    if (hasNotePill && target == 0) {
      _openNote();
    } else {
      _selectSource(tafsirs.entries[target - offset].source.id);
    }
    // The new tafsir comes in from the side the finger was pulling from.
    _shift.value = forward ? -64 : 64;
    _shift.animateTo(0, duration: _shiftMotion, curve: Curves.easeOutCubic);
    _fade.forward(from: 0.25);
  }

  /// The text follows the finger, with resistance past the last tafsir.
  void _onSwipeUpdate(DragUpdateDetails d, AyahTafsirs tafsirs, TafsirEntry current, bool hasNotePill) {
    _swipeDx += d.delta.dx;
    final count = tafsirs.entries.length + (hasNotePill ? 1 : 0);
    final offset = hasNotePill ? 1 : 0;
    final index = _noteOpen ? 0 : offset + tafsirs.entries.indexWhere((e) => e.id == current.id);
    // The next pill sits to the left: pulling right brings it in.
    final canGo = _swipeDx > 0 ? index < count - 1 : index > 0;
    _shift.value = _swipeDx * (canGo ? 0.45 : 0.12);
  }

  /// A horizontal swipe over the sheet switches tafsir. The next
  /// pill sits to the left, in English too: pulling the text to the right
  /// brings it in, as when turning a mushaf page.
  void _onSwipeEnd(DragEndDetails details, AyahTafsirs tafsirs, TafsirEntry current, bool hasNotePill) {
    final velocity = details.primaryVelocity ?? 0;
    final dx = _swipeDx;
    _swipeDx = 0;
    const minDistance = 56.0;
    const minVelocity = 350.0;
    if (dx.abs() < minDistance && velocity.abs() < minVelocity) {
      _shift.animateTo(0, duration: _shiftMotion, curve: Curves.easeOut);
      return;
    }
    final towardsRight = velocity.abs() >= minVelocity ? velocity > 0 : dx > 0;
    _swipeTo(tafsirs, current, forward: towardsRight, hasNotePill: hasNotePill);
  }

  /// Scrolling down the text hides the action bar; scrolling back up, or
  /// reaching the end, brings it back.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    final nearEnd = n.metrics.extentAfter < _actionBarRoom;
    // Only the finger counts, not a jump to where the reader left off; and only
    // a real move: a finger lifting off often slips back by a fraction of a pixel.
    if (n is ScrollStartNotification) _fingerScroll = 0;
    if (n case ScrollUpdateNotification(dragDetails: _?, :final scrollDelta?)) {
      _fingerScroll = scrollDelta.sign == _fingerScroll.sign ? _fingerScroll + scrollDelta : scrollDelta;
    }
    final hide = !nearEnd && (_fingerScroll.abs() > 12 ? _fingerScroll > 0 : _readingOn);
    if (hide != _readingOn) setState(() => _readingOn = hide);
    return false;
  }

  Future<void> _step(int delta) async {
    final next = await ref.read(quranRepositoryProvider).getAyahById(_ayah.id + delta);
    if (next != null && mounted) _show(next);
  }

  /// The ayah number was tapped: any ayah of the surah, one tap away.
  Future<void> _pickAyah() async {
    final surah = ref.read(surahsProvider).value?[_ayah.surah - 1];
    if (surah == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final number = await showAyahPicker(context, surah: surah, current: _ayah.number);
    if (number == null || number == _ayah.number || !mounted) return;
    final next = await ref.read(quranRepositoryProvider).getAyah(AyahRef(surah.id, number));
    if (next != null && mounted) _show(next);
  }

  void _show(Ayah next) {
    _clearSelection();
    _rememberScroll();
    setState(() {
      _ayah = next;
      // Stay on the note pill only if the next ayah has a note too.
      _noteOpen = _noteOpen && ref.read(hasNoteProvider(next.ref));
    });
    widget.onAyahChanged?.call(next);
  }

  /// After a different entry appears, restore where the reader was in it (E7).
  void _restoreScroll(int entryId) {
    if (_shownEntryId == entryId) return;
    _shownEntryId = entryId;
    _readingOn = false;
    _fingerScroll = 0;
    final offset = ref.read(tafsirScrollMemoryProvider)[entryId] ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(offset.clamp(0, _scroll.position.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    final tafsirsAsync = ref.watch(ayahTafsirsProvider(_ayah.id));
    final settings = ref.watch(settingsProvider);
    final options = TafsirTextOptions(
      fontSize: settings.tafsirFontSize,
      lineHeight: settings.tafsirLineHeight,
      showTashkeel: settings.showTashkeel,
      hideIsnad: settings.hideIsnad,
    );

    // The sheet gets its own messenger so messages appear above the sheet,
    // not behind it on the reader page.
    return ScaffoldMessenger(
      key: _messenger,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // HandleSizedSheet already keeps the content above the keyboard; resizing here too
        // would take the keyboard's height away twice and squeeze the note field out of sight.
        resizeToAvoidBottomInset: false,
        body: switch (tafsirsAsync) {
          AsyncData(:final value) when value.isEmpty => _Message(AppStrings.noTafsir),
          AsyncData(:final value) => _buildContent(value, options),
          AsyncError() => _Message(AppStrings.tafsirLoadFailed),
          _ => const SizedBox.shrink(), // index lookup takes ~0.1 ms; no spinner flash
        },
      ),
    );
  }

  Widget _buildContent(AyahTafsirs tafsirs, TafsirTextOptions options) {
    final entry = _selected(tafsirs);
    final documentAsync = ref.watch(tafsirDocumentProvider(entry.id));
    final paragraphs = documentAsync.value?.paragraphs;
    if (paragraphs != null && !_noteOpen) _restoreScroll(entry.id);
    // The note pill exists while a note has text, or while the reader is writing one.
    final hasNote = ref.watch(hasNoteProvider(_ayah.ref));

    final hasNotePill = hasNote || _noteOpen;
    final barHidden = MediaQuery.viewInsetsOf(context).bottom > 0 || ((_readingOn || _selecting) && !_noteOpen);
    final stored = highlightsOf(ref.watch(highlightsProvider), entry);
    final highlights = [
      if (paragraphs != null)
        for (final h in stored) ?h.placedIn(paragraphs),
    ];

    // Long-press and drag selects part of the tafsir to highlight, note or copy; the header and pills stay plain controls.
    // A sideways swipe anywhere on the sheet moves to the next or previous tafsir;
    // the pill row keeps its own sideways scrolling (the inner scrollable wins).
    final content = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _swipeDx = 0,
      onHorizontalDragUpdate: (d) => _onSwipeUpdate(d, tafsirs, entry, hasNotePill),
      onHorizontalDragEnd: (d) => _onSwipeEnd(d, tafsirs, entry, hasNotePill),
      onHorizontalDragCancel: () {
        _swipeDx = 0;
        _shift.animateTo(0, duration: _shiftMotion, curve: Curves.easeOut);
      },
      child: SelectionArea(
        key: _area,
        onSelectionChanged: (content) => _setSelecting(content != null && content.plainText.isNotEmpty),
        contextMenuBuilder: (context, region) {
          final picks = _selection.picks;
          if (paragraphs == null || picks.isEmpty) return const SizedBox.shrink();
          final anchors = region.contextMenuAnchors;
          return _buildMenu(
            entry,
            paragraphs,
            picks,
            above: anchors.primaryAnchor,
            below: anchors.secondaryAnchor ?? anchors.primaryAnchor,
            close: _clearSelection,
          );
        },
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            PinnedHeaderSliver(
              child: SelectionContainer.disabled(
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  // Everything keeps its side when the language changes.
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SheetHeader(
                          ayah: _ayah,
                          onPick: _pickAyah,
                          onPrevious: _ayah.id > 1 ? () => _step(-1) : null,
                          onNext: _ayah.id < 6236 ? () => _step(1) : null,
                        ),
                        _SourcePills(
                          entries: tafsirs.entries,
                          selected: _noteOpen ? null : entry,
                          hideIsnad: options.hideIsnad,
                          onSelected: _selectSource,
                          showNotePill: hasNotePill,
                          noteSelected: _noteOpen,
                          onNoteSelected: _openNote,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!ref.watch(settingsProvider.select((s) => s.swipeHintSeen)) && tafsirs.entries.length > 1)
              SliverToBoxAdapter(
                child: _SwipeHint(
                  onDismiss: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(swipeHintSeen: true)),
                ),
              ),
            // Which ayahs the commentary is for, when it is for several.
            if (!_noteOpen && entry.coversRange)
              SliverToBoxAdapter(
                child: SelectionContainer.disabled(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        AppStrings.commentaryRange(entry.first.ayah, entry.last.ayah),
                        textDirection: AppLanguage.current.textDirection,
                        style: TextStyle(fontSize: 12.5, color: AppPalette.of(context).muted),
                      ),
                    ),
                  ),
                ),
              ),
            if (_noteOpen)
              // The note has its own text fields and photos to drag: no tafsir text selection over it.
              SelectionContainer.disabled(
                child: AyahNoteEditor(key: ValueKey(_ayah.ref), ayah: _ayah.ref, bottomPadding: _actionBarRoom),
              )
            else
              switch (documentAsync) {
                AsyncError() => SliverFillRemaining(hasScrollBody: false, child: _Message(AppStrings.tafsirLoadFailed)),
                _ when paragraphs == null => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                ),
                _ => SliverFadeTransition(
                  opacity: _fade,
                  sliver: SliverPadding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, _actionBarRoom),
                    sliver: SliverList.builder(
                      itemCount: paragraphs.length,
                      // Built lazily: al-Qurtubi's longest entry has ~100k characters.
                      itemBuilder: (context, i) => _Shifted(
                        key: ValueKey('${entry.id}-$i'),
                        shift: _shift,
                        // The tafsirs are Arabic whatever the interface language.
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: TafsirParagraphView(
                            paragraph: paragraphs[i],
                            options: options,
                            index: i,
                            selection: _selection,
                            highlights: [
                              for (final h in highlights)
                                if (h.paragraph == i) h,
                            ],
                            onHighlightTap: (h, position) => _openHighlight(entry, paragraphs, h, position),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              },
          ],
        ),
      ),
    );

    // The actions sit at the bottom, under the thumb, floating over the text.
    // The bar steps aside while the reader scrolls on through the text, and
    // while the keyboard is open.
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: content),
        ),
        PositionedDirectional(
          start: 0,
          end: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: barHidden,
            child: AnimatedSlide(
              offset: barHidden ? const Offset(0, 1.3) : Offset.zero,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: _SheetActions(
                ayah: _ayah,
                entry: entry,
                hideIsnad: options.hideIsnad,
                noteOpen: _noteOpen,
                hasNote: hasNote,
                onNote: _openNote,
                onTafsir: () => _selectSource(entry.source.id),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Space kept under the sheet's text so the floating action bar never hides its end.
const _actionBarRoom = 104.0;

/// Snack bars in the sheet appear above its action bar, not on top of it.
const sheetSnackMargin = EdgeInsets.fromLTRB(16, 0, 16, 84);

/// The ayah the sheet is about, on the right in both languages, within reach
/// of the right thumb. Between the arrows to the ayah before and
/// after it: the surah name large and the ayah number in a soft pill, which
/// opens the surah's ayahs.
class _SheetHeader extends ConsumerWidget {
  const _SheetHeader({required this.ayah, required this.onPick, required this.onPrevious, required this.onNext});

  final Ayah ayah;
  final VoidCallback onPick;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final surahName = AppStrings.surahName(ayah.surah, ref.watch(surahsProvider).value?[ayah.surah - 1].nameAr ?? '');
    Widget arrow(IconData icon, String label, VoidCallback? onTap) => IconButton(
      tooltip: label,
      onPressed: onTap,
      color: palette.title,
      // Close to the name, still a full-height target.
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 38, height: 48),
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      icon: Icon(icon, size: 26),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 20, 0),
      child: Row(
        children: [
          arrow(Icons.chevron_left_rounded, AppStrings.previousAyah, onPrevious),
          // A long name gets smaller rather than cut off.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                textDirection: AppLanguage.current.textDirection,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    surahName,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.title),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    hint: AppStrings.chooseAyah,
                    // As tall as the arrows, around a smaller pill.
                    // The arrow follows the words, whichever way they run.
                    child: Directionality(
                      textDirection: AppLanguage.current.textDirection,
                      child: GestureDetector(
                        key: const ValueKey('pick_ayah'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onPick,
                        child: SizedBox(
                          height: 48,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsetsDirectional.fromSTEB(10, 3, 5, 3),
                              decoration: BoxDecoration(
                                color: palette.secondaryNeutral,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AppStrings.ayahLabel(ayah.number),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: palette.primaryDark,
                                    ),
                                  ),
                                  Icon(Icons.expand_more_rounded, size: 18, color: palette.primaryDark),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          arrow(Icons.chevron_right_rounded, AppStrings.nextAyah, onNext),
        ],
      ),
    );
  }
}

/// The sheet's actions in a soft floating bar at the bottom: the note, copy
/// share and reporting a mistake for a tafsir; adding photos and audio, and going back, for a
/// note. While recording it shows the recording instead.
class _SheetActions extends ConsumerWidget {
  const _SheetActions({
    required this.ayah,
    required this.entry,
    required this.hideIsnad,
    required this.noteOpen,
    required this.hasNote,
    required this.onNote,
    required this.onTafsir,
  });

  final Ayah ayah;
  final TafsirEntry entry;
  final bool hideIsnad;
  final bool noteOpen;
  final bool hasNote;
  final VoidCallback onNote;
  final VoidCallback onTafsir;

  Future<String> _shareText(WidgetRef ref) async {
    final surahs = await ref.read(surahsProvider.future);
    final document = await ref.read(tafsirRepositoryProvider).getDocument(entry.id);
    return ref.read(buildShareTextProvider)(
      ayahText: ayah.text,
      surahName: surahs[ayah.surah - 1].nameAr,
      ayahNumber: ayah.number,
      entry: entry,
      document: document,
      includeIsnad: !hideIsnad,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recording = ref.watch(noteRecorderProvider);
    if (recording != null) return RecordingBar(startedAt: recording.startedAt);
    final buttons = noteOpen
        ? [
            SoftBarButton(
              icon: Icons.add_circle_outline_rounded,
              label: AppStrings.addToNote,
              onTap: () => showNoteAdders(context, ref, ayah.ref),
            ),
            SoftBarButton(icon: Icons.menu_book_outlined, label: AppStrings.backToTafsir, onTap: onTafsir),
          ]
        : [
            SoftBarButton(
              icon: hasNote ? Icons.sticky_note_2_rounded : Icons.sticky_note_2_outlined,
              active: hasNote,
              label: AppStrings.myNote,
              onTap: onNote,
            ),
            _CopyButton(text: () => _shareText(ref)),
            SoftBarButton(
              icon: Icons.ios_share_rounded,
              label: AppStrings.share,
              onTap: () async {
                // iPad needs to know where the share card comes from: the bar.
                final box = context.findRenderObject() as RenderBox?;
                final text = await _shareText(ref);
                await SharePlus.instance.share(
                  ShareParams(
                    text: text,
                    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
                  ),
                );
              },
            ),
            SoftBarButton(
              icon: Icons.outlined_flag_rounded,
              label: AppStrings.report,
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                if (await AppFeedback.open(ayah: ayah.ref, tafsir: entry.source.shortName)) return;
                messenger.showSnackBar(SnackBar(content: Text(AppStrings.noBrowser), margin: sheetSnackMargin));
              },
            ),
          ];

    return SoftBar(compact: true, children: buttons);
  }
}

/// Copies, and shows a tick for a moment. No message: the phone shows its own.
class _CopyButton extends StatefulWidget {
  const _CopyButton({required this.text});

  final Future<String> Function() text;

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: await widget.text()));
    if (!mounted) return;
    _tick?.cancel();
    setState(() => _tick = Timer(const Duration(milliseconds: 1600), () => setState(() => _tick = null)));
  }

  @override
  Widget build(BuildContext context) => SoftBarButton(
    icon: _tick == null ? Icons.content_copy_outlined : Icons.check_rounded,
    active: _tick != null,
    label: AppStrings.copy,
    onTap: _copy,
  );
}

class _SourcePills extends StatefulWidget {
  const _SourcePills({
    required this.entries,
    required this.selected,
    required this.hideIsnad,
    required this.onSelected,
    required this.showNotePill,
    required this.noteSelected,
    required this.onNoteSelected,
  });

  final List<TafsirEntry> entries;

  /// Null while the note pill is selected.
  final TafsirEntry? selected;
  final bool hideIsnad;
  final ValueChanged<int> onSelected;
  final bool showNotePill;
  final bool noteSelected;
  final VoidCallback onNoteSelected;

  @override
  State<_SourcePills> createState() => _SourcePillsState();
}

class _SourcePillsState extends State<_SourcePills> {
  final _selectedKey = GlobalKey();
  Object? _shownSelection;

  /// Brings the selected pill on screen when the selection changes (stepping
  /// ayahs, or the note pill appearing), so it is never left scrolled away.
  void _revealSelected(Object selection) {
    if (selection == _shownSelection) return;
    _shownSelection = selection;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _selectedKey.currentContext;
      final pill = context?.findRenderObject();
      if (context == null || !context.mounted || pill == null) return;
      // Only the pill row scrolls. Scrollable.ensureVisible would also move the
      // sheet's own vertical list off its top, and then pulling the text up
      // scrolls it instead of lifting the sheet.
      Scrollable.of(context).position.ensureVisible(pill, alignment: 0.5, duration: const Duration(milliseconds: 250));
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final entries = widget.entries;
    final showNotePill = widget.showNotePill;
    final noteSelected = widget.noteSelected;
    final selected = widget.selected;
    _revealSelected(noteSelected ? 'note' : selected?.id ?? 'none');
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        itemCount: entries.length + (showNotePill ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          // The reader's own note comes first, so it is never scrolled out of sight.
          if (showNotePill && index == 0) {
            return _Pill(
              key: noteSelected ? _selectedKey : null,
              selected: noteSelected,
              onTap: widget.onNoteSelected,
              children: [
                Icon(Icons.edit_note_rounded, size: 18, color: noteSelected ? palette.onPrimary : palette.primary),
                const SizedBox(width: 4),
                Text(AppStrings.myNote),
              ],
            );
          }
          final e = entries[index - (showNotePill ? 1 : 0)];
          final isSelected = e.id == selected?.id;
          return _Pill(
            key: isSelected ? _selectedKey : null,
            selected: isSelected,
            onTap: () => widget.onSelected(e.source.id),
            children: [
              Text(AppStrings.tafsirName(e.source.slug, e.source.shortName)),
              const SizedBox(width: 6),
              // The reading time is a separate, quieter label: "الميسر ١ د", never "الميسر · ١ د".
              Text(
                AppStrings.minutes(e.readingMinutes(hideIsnad: widget.hideIsnad)),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? palette.onPrimary.withValues(alpha: 0.8) : palette.muted,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One soft pill: filled green when it is the one being read.
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.selected, required this.onTap, required this.children});

  final bool selected;
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.controlSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? palette.onPrimary : palette.body,
                ),
                child: Directionality(
                  textDirection: AppLanguage.current.textDirection,
                  child: Row(mainAxisSize: MainAxisSize.min, children: children),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
    ),
  );
}

/// Moves [child] sideways by [shift] pixels, repainting only (no relayout),
/// so the tafsir text can follow a swipe smoothly.
class _Shifted extends StatelessWidget {
  const _Shifted({super.key, required this.shift, required this.child});

  final Animation<double> shift;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: shift,
    builder: (context, child) => Transform.translate(offset: Offset(shift.value, 0), child: child),
    child: child,
  );
}

/// Shown until the reader swipes between tafsirs once (or closes it).
class _SwipeHint extends StatelessWidget {
  const _SwipeHint({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.controlSurface,
          borderRadius: BorderRadius.circular(AppPalette.controlRadius),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
          child: Row(
            children: [
              Icon(Icons.swipe_rounded, size: 20, color: palette.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(AppStrings.swipeHint, style: TextStyle(fontSize: 13.5, color: palette.title)),
              ),
              IconButton(
                tooltip: AppStrings.gotIt,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close, size: 18, color: palette.muted),
                onPressed: onDismiss,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
