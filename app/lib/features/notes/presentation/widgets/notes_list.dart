import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/quran_text.dart';
import '../../../quran/domain/entities/quran_search.dart';
import '../../../quran/domain/entities/surah.dart';
import '../../../quran/presentation/providers/quran_providers.dart';
import '../../../quran/presentation/widgets/marked_ayah_text.dart';
import '../../domain/note_attachments.dart';
import '../../domain/note_body.dart';
import '../providers/note_photos_providers.dart';
import '../providers/notes_providers.dart';

/// Every ayah the reader wrote a note on, grouped by surah in mushaf order,
/// with a search over the note text and the ayahs themselves: their words,
/// surah, number, page or juz, as in the mushaf search. Tapping a note opens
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
    // Only the writing: photos inside a note are stored as marker lines.
    final notes = {for (final ayah in ref.watch(notedAyahsProvider)) ayah: notePlainText(texts[ayah])};
    final surahs = ref.watch(surahsProvider).value ?? const <Surah>[];
    final palette = AppPalette.of(context);

    if (notes.isEmpty) return const _EmptyNotes();

    final query = foldForSearch(_query.trim());
    final hits = <AyahRef, AyahHit>{};
    final search = query.isEmpty ? null : ref.read(searchQuranProvider).matcher(_query, surahs);
    bool matches(AyahRef ayah, String text) {
      if (search == null) return true;
      final found = search(ayah);
      if (found.hit case final hit?) hits[ayah] = hit;
      return found.matches || foldForSearch(text).toLowerCase().contains(query.toLowerCase());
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
                          name: surah <= surahs.length ? AppStrings.surahName(surah, surahs[surah - 1].nameAr) : '',
                          count: items.length,
                        ),
                      ),
                      SliverList.builder(
                        itemCount: items.length,
                        itemBuilder: (context, i) => _NoteCard(
                          ayah: items[i].key,
                          note: items[i].value,
                          photos: photos[items[i].key] ?? const [],
                          query: query,
                          hit: hits[items[i].key],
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
            child: Text(AppStrings.n(count), style: TextStyle(fontSize: 12.5, color: palette.muted)),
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
    required this.photos,
    required this.query,
    required this.hit,
    required this.onTap,
  });

  final AyahRef ayah;
  final String note;
  final List<String> photos;
  final String query;

  /// The searched words, when they are in the ayah itself.
  final AyahHit? hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final ayahText = ref.watch(ayahByRefProvider(ayah)).value?.text;
    final rtl = isRightToLeft(note);
    final audio = photos.where(isAudioAttachment).toList();
    final pictures = [
      for (final name in photos)
        if (!isAudioAttachment(name)) name,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Material(
        color: palette.controlSurface,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                      decoration: BoxDecoration(
                        color: palette.secondaryNeutral,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        AppStrings.ayahLabel(ayah.ayah),
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.primaryDark),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: hit != null
                          ? Text.rich(
                              markedAyahText(hit!, palette.primary, room: 2, before: 1),
                              textDirection: TextDirection.rtl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: QuranText.style(fontSize: 16, color: palette.muted),
                            )
                          : ayahText == null
                          ? const SizedBox(height: 24)
                          : QuranText(ayahText, fontSize: 16, maxLines: 1, color: palette.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                if (note.isNotEmpty)
                  // Full width, so a short English note starts at the left like a long one.
                  SizedBox(
                    width: double.infinity,
                    child: Text.rich(
                      // No empty lines in the preview: they use up its four lines.
                      _highlighted(note.replaceAll(RegExp(r'\n\s*\n'), '\n'), query, palette),
                      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: UiFonts.note(rtl: rtl, fontSize: 16, color: palette.title),
                    ),
                  ),
                if (pictures.isNotEmpty) ...[const SizedBox(height: 10), _PhotoThumbs(names: pictures)],
                if (audio.isNotEmpty) ...[const SizedBox(height: 10), _AudioLine(names: audio)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "2 recordings, 1:05": how much audio the note has.
class _AudioLine extends StatelessWidget {
  const _AudioLine({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final total = names.fold(Duration.zero, (sum, name) => sum + (audioLength(name) ?? Duration.zero));
    return Row(
      children: [
        Icon(Icons.graphic_eq_rounded, size: 18, color: palette.primary),
        const SizedBox(width: 6),
        Text(
          AppStrings.joinFacts([
            AppStrings.audioCount(names.length),
            if (total > Duration.zero) AppStrings.duration(total),
          ]),
          style: TextStyle(fontSize: 13, color: palette.muted),
        ),
      ],
    );
  }
}

/// Small square previews of a note's photos; past four, a "+n" tile.
class _PhotoThumbs extends ConsumerWidget {
  const _PhotoThumbs({required this.names});

  final List<String> names;

  static const _size = 56.0;
  static const _max = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final dir = ref.watch(notePhotosDirectoryProvider).value;
    final pixels = (_size * MediaQuery.devicePixelRatioOf(context)).round();
    final shown = names.take(_max).toList();
    final more = names.length - shown.length;
    Widget tile(Widget child) => ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: _size,
        child: ColoredBox(color: palette.secondaryNeutral, child: child),
      ),
    );
    return Semantics(
      label: AppStrings.photoCount(names.length),
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            tile(
              dir == null
                  ? const SizedBox.shrink()
                  : Image.file(
                      File(p.join(dir.path, shown[i])),
                      fit: BoxFit.cover,
                      cacheWidth: pixels,
                      errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, size: 18, color: palette.muted),
                    ),
            ),
          ],
          if (more > 0) ...[
            const SizedBox(width: 6),
            tile(
              Center(
                child: Text(
                  '+${AppStrings.n(more)}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.primaryDark),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// [text] with every place it matches [query] (ignoring diacritics and alef
/// forms, like the search) marked with the highlight colour.
TextSpan _highlighted(String text, String query, AppPalette palette) {
  if (query.isEmpty) return TextSpan(text: text);
  query = query.toLowerCase();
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
  final hay = folded.toString().toLowerCase();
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
