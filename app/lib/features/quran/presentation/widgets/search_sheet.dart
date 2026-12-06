import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/logging/app_log.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/pull_down_to_close.dart';
import '../../../../core/widgets/quran_text.dart';
import '../../domain/entities/quran_search.dart';
import '../../domain/entities/surah.dart';
import '../providers/quran_providers.dart';
import 'surah_list.dart';

/// Where a search result leads. [highlight] marks the ayah on its page; a
/// page, juz or surah just opens.
typedef SearchChoice = ({AyahRef ref, bool highlight});

/// One search for the whole Quran, in a soft sheet over the mushaf.
Future<SearchChoice?> showSearchSheet(BuildContext context) => showModalBottomSheet<SearchChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => const FractionallySizedBox(heightFactor: 0.94, child: PullDownToClose(child: QuranSearchView())),
);

/// The last search, kept while the app is open: coming back to the sheet
/// shows the same results, so several of them can be visited in turn.
final lastSearchProvider = NotifierProvider<LastSearch, String>(LastSearch.new);

class LastSearch extends Notifier<String> {
  @override
  String build() => '';

  void set(String query) => state = query;
}

class QuranSearchView extends ConsumerStatefulWidget {
  const QuranSearchView({super.key});

  @override
  ConsumerState<QuranSearchView> createState() => _QuranSearchViewState();
}

class _QuranSearchViewState extends ConsumerState<QuranSearchView> {
  late final _field = TextEditingController(text: ref.read(lastSearchProvider));
  Timer? _debounce;

  /// Null until something was searched.
  QuranSearchResult? _result;

  @override
  void initState() {
    super.initState();
    if (_field.text.isEmpty) return;
    // The old search is selected: typing replaces it.
    _field.selection = TextSelection(baseOffset: 0, extentOffset: _field.text.length);
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 140), _search);
    setState(() {}); // the clear button
  }

  Future<void> _search() async {
    final query = _field.text;
    QuranSearchResult? result;
    try {
      result = query.trim().isEmpty ? null : await ref.read(searchQuranProvider)(query);
    } catch (e) {
      AppLog.error('search', 'search failed', e);
      result = const QuranSearchResult();
    }
    if (!mounted || query != _field.text) return; // typed on meanwhile
    setState(() => _result = result);
  }

  void _use(String example) {
    _field.value = TextEditingValue(
      text: example,
      selection: TextSelection.collapsed(offset: example.length),
    );
    _search();
  }

  void _open(AyahRef target, {bool highlight = false}) {
    ref.read(lastSearchProvider.notifier).set(_field.text);
    Navigator.of(context).pop((ref: target, highlight: highlight));
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Padding(
      // The results end above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: TextField(
              controller: _field,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: AppStrings.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _field.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: AppStrings.clear,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => _use(''),
                      ),
              ),
            ),
          ),
          Expanded(
            child: result == null
                ? _Examples(onTap: _use)
                : result.isEmpty
                ? const _Nothing()
                : _Results(result: result, onOpen: _open),
          ),
        ],
      ),
    );
  }
}

/// What can be searched, as chips to tap.
class _Examples extends StatelessWidget {
  const _Examples({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
    children: [
      Text(AppStrings.searchTryTitle, style: TextStyle(fontSize: 13.5, color: AppPalette.of(context).muted)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final example in AppStrings.searchExamples)
            ActionChip(label: Text(example), onPressed: () => onTap(example)),
        ],
      ),
    ],
  );
}

class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 20),
      children: [
        Icon(Icons.search_off_rounded, size: 40, color: palette.muted),
        const SizedBox(height: 12),
        Text(
          AppStrings.searchNothing,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.title),
        ),
        const SizedBox(height: 6),
        Text(
          AppStrings.searchNothingHint,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.5, color: palette.muted),
        ),
      ],
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.result, required this.onOpen});

  final QuranSearchResult result;
  final void Function(AyahRef target, {bool highlight}) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surahs = ref.watch(surahsProvider).value ?? const <Surah>[];
    String nameOf(int id) => id <= surahs.length ? AppStrings.surahName(id, surahs[id - 1].nameAr) : '';
    final r = result;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (r.places.isNotEmpty) ...[
          _Title(AppStrings.searchPlaces),
          SliverList.builder(
            itemCount: r.places.length,
            itemBuilder: (context, i) {
              final place = r.places[i];
              final at = '${nameOf(place.ref.surah)} ${AppStrings.n(place.ref.ayah)}';
              final page = AppStrings.pageShort(ref.read(quranRepositoryProvider).locate(place.ref)?.page ?? 1);
              final (icon, title, detail) = switch (place.kind) {
                PlaceKind.ayah => (
                  Icons.place_outlined,
                  AppStrings.joinFacts([nameOf(place.ref.surah), AppStrings.ayahLabel(place.number)]),
                  page,
                ),
                PlaceKind.page => (Icons.description_outlined, AppStrings.page(place.number), at),
                PlaceKind.juz => (Icons.auto_stories_outlined, AppStrings.juz(place.number), at),
                PlaceKind.hizb => (Icons.bookmark_border_rounded, AppStrings.hizb(place.number), at),
              };
              return _Row(
                leading: _RoundIcon(icon),
                title: title,
                trailing: detail,
                onTap: () => onOpen(place.ref, highlight: place.kind == PlaceKind.ayah),
              );
            },
          ),
        ],
        if (r.surahs.isNotEmpty) ...[
          _Title(AppStrings.searchSurahs),
          SliverList.builder(
            itemCount: r.surahs.length,
            itemBuilder: (context, i) {
              final s = r.surahs[i];
              return _Row(
                leading: NumberTile(number: s.id),
                title: AppStrings.surahPrefix(AppStrings.surahName(s.id, s.nameAr)),
                trailing: AppStrings.pageShort(s.startPage),
                onTap: () => onOpen(AyahRef(s.id, 1)),
              );
            },
          ),
        ],
        if (r.ayahs.isNotEmpty) ...[
          _Title(AppStrings.searchAyahs(r.ayahTotal)),
          SliverList.builder(
            itemCount: r.ayahs.length,
            itemBuilder: (context, i) {
              final ayah = r.ayahs[i].ayah;
              return _AyahCard(
                hit: r.ayahs[i],
                surahName: nameOf(ayah.surah),
                onTap: () => onOpen(ayah.ref, highlight: true),
              );
            },
          ),
          if (r.ayahTotal > r.ayahs.length)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                child: Text(
                  AppStrings.searchFirst(r.ayahs.length),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppPalette.of(context).muted),
                ),
              ),
            ),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
      child: Text(
        text,
        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.of(context).muted),
      ),
    ),
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: palette.secondaryNeutral, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, size: 19, color: palette.primaryDark),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, required this.trailing, required this.onTap});

  final Widget leading;
  final String title;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppPalette.cardRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.title),
                  ),
                ),
                const SizedBox(width: 8),
                Text(trailing, style: TextStyle(fontSize: 13, color: palette.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A matching ayah: where it is, and its text with the matched words marked.
class _AyahCard extends StatelessWidget {
  const _AyahCard({required this.hit, required this.surahName, required this.onTap});

  final AyahHit hit;
  final String surahName;
  final VoidCallback onTap;

  /// The mushaf text, starting a few words before the match when that is far
  /// into a long ayah, so the match is always on the card.
  TextSpan _text(AppPalette palette) {
    final tokens = hit.ayah.text.split(RegExp(r'\s+'));
    // Positions count words only: not the ayah number, nor a ۞ on its own.
    final wordOf = <int?>[];
    var count = 0;
    for (final t in tokens) {
      final letters = foldAyahText(t);
      wordOf.add(letters.isEmpty || int.tryParse(letters) != null ? null : count++);
    }
    if (count != hit.wordCount || hit.words.isEmpty) return TextSpan(text: hit.ayah.text);
    final first = wordOf.indexWhere(hit.words.contains);
    final from = first > 9 ? first - 4 : 0;
    final mark = TextStyle(color: palette.primary);
    return TextSpan(
      children: [
        if (from > 0) const TextSpan(text: '… '),
        for (var i = from; i < tokens.length; i++) ...[
          if (i > from)
            TextSpan(
              // The ayah number stays on the line of the last word.
              text: wordOf[i] == null && i == tokens.length - 1 ? '\u00A0' : ' ',
              style: hit.words.contains(wordOf[i]) && hit.words.contains(wordOf[i - 1]) ? mark : null,
            ),
          TextSpan(text: tokens[i], style: hit.words.contains(wordOf[i]) ? mark : null),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: palette.controlSurface,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 11, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.joinFacts([surahName, AppStrings.ayahLabel(hit.ayah.number)]),
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: palette.primaryDark),
                      ),
                    ),
                    Text(AppStrings.pageShort(hit.ayah.page), style: TextStyle(fontSize: 12.5, color: palette.muted)),
                  ],
                ),
                Text.rich(
                  _text(palette),
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: QuranText.style(fontSize: 19, color: palette.title).copyWith(height: 1.9),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
