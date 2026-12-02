import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/quran_text.dart';
import '../../../quran/domain/entities/surah.dart';
import '../../../quran/presentation/providers/quran_providers.dart';
import '../providers/note_photos_providers.dart';
import '../providers/notes_providers.dart';

/// Every ayah the reader wrote a note on, grouped by surah in mushaf order,
/// with a search over the note text and the surah names. Tapping a note opens
/// that ayah with the note in front, so nobody has to page through ayahs to
/// find what they wrote.
class NotesList extends ConsumerStatefulWidget {
  const NotesList({super.key, required this.onOpenNote});

  /// Opens [ref] in the mushaf with its note showing.
  final ValueChanged<AyahRef> onOpenNote;

  @override
  ConsumerState<NotesList> createState() => _NotesListState();
}

class _NotesListState extends ConsumerState<NotesList> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = ref.watch(notesProvider);
    final photos = ref.watch(notePhotosProvider);
    // A note may be text, photos of a written page, or both.
    final notes = {for (final ayah in ref.watch(notedAyahsProvider)) ayah: texts[ayah] ?? ''};
    final surahs = ref.watch(surahsProvider).value ?? const <Surah>[];
    final palette = AppPalette.of(context);

    if (notes.isEmpty) return const _EmptyNotes();

    final query = foldForSearch(_query.trim());
    bool matches(AyahRef ref, String text) {
      if (query.isEmpty) return true;
      if (foldForSearch(text).contains(query)) return true;
      if (ref.surah <= surahs.length && foldForSearch(surahs[ref.surah - 1].nameAr).contains(query)) return true;
      return int.tryParse(query) == ref.surah;
    }

    // Mushaf order, grouped by surah.
    final shown = notes.entries.where((e) => matches(e.key, e.value)).toList()
      ..sort((a, b) => a.key.surah != b.key.surah ? a.key.surah - b.key.surah : a.key.ayah - b.key.ayah);
    final groups = <int, List<MapEntry<AyahRef, String>>>{};
    for (final e in shown) {
      (groups[e.key.surah] ??= []).add(e);
    }
    final totalSurahs = notes.keys.map((r) => r.surah).toSet().length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: AppStrings.notesSearchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: AppStrings.clear,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _search.clear();
                        _query = '';
                      }),
                    ),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              AppStrings.notesSummary(notes.length, totalSurahs),
              style: TextStyle(fontSize: 13, color: palette.muted),
            ),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    AppStrings.noNoteFound,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.muted),
                  ),
                )
              : CustomScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    for (final MapEntry(key: surah, value: items) in groups.entries) ...[
                      SliverToBoxAdapter(
                        child: _SurahHeader(
                          name: surah <= surahs.length ? surahs[surah - 1].nameAr : '',
                          count: items.length,
                        ),
                      ),
                      SliverList.builder(
                        itemCount: items.length,
                        itemBuilder: (context, i) => _NoteCard(
                          ayah: items[i].key,
                          note: items[i].value,
                          photoCount: photos[items[i].key]?.length ?? 0,
                          query: query,
                          onTap: () => widget.onOpenNote(items[i].key),
                        ),
                      ),
                    ],
                    const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.name, required this.count});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Row(
        children: [
          Text(
            AppStrings.surahPrefix(name),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.title),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(color: palette.secondaryNeutral, borderRadius: BorderRadius.circular(10)),
            child: Text(toArabicDigits(count), style: TextStyle(fontSize: 12.5, color: palette.muted)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Divider(color: palette.secondaryNeutral, height: 1)),
        ],
      ),
    );
  }
}

/// One note: the ayah number, the start of the ayah (to recognise it at a
/// glance) and the note itself, with the searched words marked.
class _NoteCard extends ConsumerWidget {
  const _NoteCard({
    required this.ayah,
    required this.note,
    required this.photoCount,
    required this.query,
    required this.onTap,
  });

  final AyahRef ayah;
  final String note;
  final int photoCount;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final ayahText = ref.watch(ayahByRefProvider(ayah)).value?.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      // The rounded outline is the card's shape (clipped); the accent strip on
      // the start edge is a plain border inside it. A rounded box can't have
      // sides of different colours.
      child: Material(
        color: palette.controlSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppPalette.radius),
          side: BorderSide(color: palette.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: BorderDirectional(start: BorderSide(color: palette.primary, width: 3)),
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      AppStrings.ayahLabel(toArabicDigits(ayah.ayah)),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ayahText == null
                          ? const SizedBox(height: 24)
                          : QuranText(ayahText, fontSize: 16, maxLines: 1, color: palette.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                if (note.isNotEmpty)
                  Text.rich(
                    _highlighted(note, query, palette),
                    textDirection: isRightToLeft(note) ? TextDirection.rtl : TextDirection.ltr,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: UiFonts.reading,
                      fontWeight: UiFonts.readingWeight,
                      fontSize: 16,
                      height: 1.7,
                      color: palette.title,
                    ),
                  ),
                if (photoCount > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.photo_outlined, size: 16, color: palette.muted),
                      const SizedBox(width: 4),
                      Text(AppStrings.photoCount(photoCount), style: TextStyle(fontSize: 13, color: palette.muted)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [text] with every place it matches [query] (ignoring diacritics and alef
/// forms, like the search) marked with the highlight colour.
TextSpan _highlighted(String text, String query, AppPalette palette) {
  if (query.isEmpty) return TextSpan(text: text);
  // Fold character by character so positions in the folded text map back.
  final folded = StringBuffer();
  final origin = <int>[];
  for (var i = 0; i < text.length; i++) {
    final f = foldForSearch(text[i]);
    for (var k = 0; k < f.length; k++) {
      folded.write(f[k]);
      origin.add(i);
    }
  }
  final hay = folded.toString();
  final spans = <InlineSpan>[];
  var cursor = 0;
  var from = 0;
  while (true) {
    final at = hay.indexOf(query, from);
    if (at < 0) break;
    final start = origin[at];
    final endFolded = at + query.length - 1;
    var end = origin[endFolded] + 1;
    // Keep any diacritics that follow the last matched letter inside the mark.
    while (end < text.length && foldForSearch(text[end]).isEmpty) {
      end++;
    }
    if (start > cursor) spans.add(TextSpan(text: text.substring(cursor, start)));
    spans.add(
      TextSpan(
        text: text.substring(start, end),
        style: TextStyle(backgroundColor: palette.mushafHighlight, fontWeight: FontWeight.w700),
      ),
    );
    cursor = end;
    from = at + query.length;
  }
  if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
  return TextSpan(children: spans);
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_note, size: 48, color: palette.primary),
            const SizedBox(height: 12),
            Text(
              AppStrings.noNotesTitle,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.title),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.noNotesBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.6, color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
