import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/arabic/arabic_text.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/quran_text.dart';
import '../../notes/presentation/providers/note_photos_providers.dart';
import '../../quran/domain/entities/ayah.dart';
import '../../quran/presentation/providers/quran_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/entities/tafsir_entry.dart';
import '../domain/usecases/get_ayah_tafsirs.dart';
import 'providers/tafsir_providers.dart';
import 'widgets/ayah_note_editor.dart';
import 'widgets/handle_sized_sheet.dart';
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
        borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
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
  late Ayah _ayah = widget.initialAyah;

  /// Fades the text in after a swipe to another tafsir, so the change is seen.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  /// Horizontal distance dragged so far in the current swipe.
  double _swipeDx = 0;

  /// How far the tafsir text is shifted sideways: it follows the finger during
  /// a swipe (so the gesture is obvious), springs back if the swipe is too
  /// short, and slides in from the side after switching.
  late final AnimationController _shift = AnimationController.unbounded(vsync: this);

  static const _shiftMotion = Duration(milliseconds: 220);

  @override
  void dispose() {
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

  TafsirEntry _selected(AyahTafsirs tafsirs) {
    final picked = tafsirs.entries.where((e) => e.source.id == _selectedSourceId);
    return picked.isNotEmpty ? picked.first : tafsirs.entries[tafsirs.initialIndex];
  }

  void _rememberScroll() {
    final id = _shownEntryId;
    if (id != null && _scroll.hasClients) ref.read(tafsirScrollMemoryProvider)[id] = _scroll.offset;
  }

  void _selectSource(int sourceId) {
    _rememberScroll();
    setState(() {
      _selectedSourceId = sourceId;
      _noteOpen = false;
    });
  }

  void _openNote() {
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
    // Pulling right goes forward (right to left reading).
    final canGo = _swipeDx > 0 ? index < count - 1 : index > 0;
    _shift.value = _swipeDx * (canGo ? 0.45 : 0.12);
  }

  /// A horizontal swipe over the sheet switches tafsir. The app is right to
  /// left, so the next pill sits to the left: pulling the text to the right
  /// brings in the next one, as when turning a mushaf page.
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

  Future<void> _step(int delta) async {
    final next = await ref.read(quranRepositoryProvider).getAyahById(_ayah.id + delta);
    if (next == null || !mounted) return;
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

    // The sheet gets its own messenger so "copied" appears above the sheet,
    // not behind it on the reader page.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // HandleSizedSheet already keeps the content above the keyboard; resizing here too
        // would take the keyboard's height away twice and squeeze the note field out of sight.
        resizeToAvoidBottomInset: false,
        body: switch (tafsirsAsync) {
          AsyncData(:final value) when value.isEmpty => const _Message(AppStrings.noTafsir),
          AsyncData(:final value) => _buildContent(value, options),
          AsyncError() => const _Message(AppStrings.tafsirLoadFailed),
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

    // Long-press and drag selects part of the tafsir to copy; the header and pills stay plain controls.
    // A sideways swipe anywhere on the sheet moves to the next or previous tafsir;
    // the pill row keeps its own sideways scrolling (the inner scrollable wins).
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _swipeDx = 0,
      onHorizontalDragUpdate: (d) => _onSwipeUpdate(d, tafsirs, entry, hasNotePill),
      onHorizontalDragEnd: (d) => _onSwipeEnd(d, tafsirs, entry, hasNotePill),
      onHorizontalDragCancel: () {
        _swipeDx = 0;
        _shift.animateTo(0, duration: _shiftMotion, curve: Curves.easeOut);
      },
      child: SelectionArea(
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            PinnedHeaderSliver(
              child: SelectionContainer.disabled(
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SheetHeader(
                        ayah: _ayah,
                        entry: entry,
                        hideIsnad: options.hideIsnad,
                        onPrevious: _ayah.id > 1 ? () => _step(-1) : null,
                        onNext: _ayah.id < 6236 ? () => _step(1) : null,
                        onNote: _openNote,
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
                      const Divider(height: 1),
                    ],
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
            if (_noteOpen)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _Shifted(
                  shift: _shift,
                  child: AyahNoteEditor(key: ValueKey(_ayah.ref), ayah: _ayah.ref),
                ),
              )
            else
              switch (documentAsync) {
                AsyncError() => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(AppStrings.tafsirLoadFailed),
                ),
                _ when paragraphs == null => const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
                _ => SliverFadeTransition(
                  opacity: _fade,
                  sliver: SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
                    sliver: SliverList.builder(
                      itemCount: paragraphs.length,
                      // Built lazily: al-Qurtubi's longest entry has ~100k characters.
                      itemBuilder: (context, i) => _Shifted(
                        key: ValueKey('${entry.id}-$i'),
                        shift: _shift,
                        child: TafsirParagraphView(paragraph: paragraphs[i], options: options),
                      ),
                    ),
                  ),
                ),
              },
          ],
        ),
      ),
    );
  }
}

class _SheetHeader extends ConsumerWidget {
  const _SheetHeader({
    required this.ayah,
    required this.entry,
    required this.hideIsnad,
    required this.onPrevious,
    required this.onNext,
    required this.onNote,
  });

  final Ayah ayah;
  final TafsirEntry entry;
  final bool hideIsnad;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onNote;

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
    final theme = Theme.of(context);
    final surahName = ref.watch(surahsProvider).value?[ayah.surah - 1].nameAr ?? '';
    final messenger = ScaffoldMessenger.of(context);

    // Compact icons: six controls share the row, and the ayah title needs the room.
    return IconButtonTheme(
      data: const IconButtonThemeData(style: ButtonStyle(visualDensity: VisualDensity.compact)),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 0),
        // Two groups: the arrows with the title, and the actions. The free space
        // goes between them, so the title is never squeezed by a spacer.
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: AppStrings.previousAyah,
                    onPressed: onPrevious,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.ayahShort(surahName, toArabicDigits(ayah.number)),
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (entry.coversRange)
                          Text(
                            AppStrings.commentaryRange(
                              '${toArabicDigits(entry.first.ayah)}–${toArabicDigits(entry.last.ayah)}',
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
                          ),
                      ],
                    ),
                  ),
                  IconButton(tooltip: AppStrings.nextAyah, onPressed: onNext, icon: const Icon(Icons.chevron_right)),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: AppStrings.myNote,
                  icon: Icon(ref.watch(hasNoteProvider(ayah.ref)) ? Icons.edit_note : Icons.edit_outlined),
                  onPressed: onNote,
                ),
                IconButton(
                  tooltip: AppStrings.copy,
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () async {
                    final text = await _shareText(ref);
                    await Clipboard.setData(ClipboardData(text: text));
                    messenger.showSnackBar(const SnackBar(content: Text(AppStrings.copied)));
                  },
                ),
                Builder(
                  builder: (buttonContext) => IconButton(
                    tooltip: AppStrings.share,
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () async {
                      final box = buttonContext.findRenderObject() as RenderBox?;
                      final text = await _shareText(ref);
                      await SharePlus.instance.share(
                        ShareParams(
                          text: text,
                          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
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
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: entries.length + (showNotePill ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          // The reader's own note comes first, so it is never scrolled out of sight.
          if (showNotePill && index == 0) {
            return ChoiceChip(
              key: noteSelected ? _selectedKey : null,
              avatar: Icon(Icons.edit_note, size: 18, color: noteSelected ? palette.onPrimary : palette.primary),
              label: Text(
                AppStrings.myNote,
                style: TextStyle(color: noteSelected ? palette.onPrimary : null, fontWeight: FontWeight.w700),
              ),
              selected: noteSelected,
              selectedColor: palette.primary,
              showCheckmark: false,
              side: BorderSide(color: noteSelected ? palette.primary : palette.border),
              onSelected: (_) => widget.onNoteSelected(),
            );
          }
          final e = entries[index - (showNotePill ? 1 : 0)];
          final minutes = toArabicDigits(e.readingMinutes(hideIsnad: widget.hideIsnad));
          final isSelected = e.id == selected?.id;
          return ChoiceChip(
            key: isSelected ? _selectedKey : null,
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  e.source.shortName,
                  style: TextStyle(
                    color: isSelected ? palette.onPrimary : null,
                    fontWeight: isSelected ? FontWeight.w700 : null,
                  ),
                ),
                const SizedBox(width: 8),
                // The reading time is a separate, quieter label: "الميسر ١ د", never "الميسر · ١ د".
                Text(
                  AppStrings.minutes(minutes),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? palette.onPrimary.withValues(alpha: 0.8) : palette.muted,
                  ),
                ),
              ],
            ),
            // The tafsir being read is filled, so it stands out at a glance.
            selected: isSelected,
            selectedColor: palette.primary,
            showCheckmark: false,
            side: BorderSide(color: isSelected ? palette.primary : palette.border),
            onSelected: (_) => widget.onSelected(e.source.id),
          );
        },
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.controlSurface,
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(AppPalette.radius),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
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
