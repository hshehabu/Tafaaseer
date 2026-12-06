import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/fonts/quran_font_loader.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../domain/entities/surah.dart';
import '../../domain/usecases/search_quran.dart';
import '../providers/quran_providers.dart';
import 'open_ayah.dart';

/// Surah index (D2): search and the 114 surahs with
/// their names in calligraphy and the page each starts on.
class SurahList extends ConsumerStatefulWidget {
  const SurahList({super.key, required this.onOpen});

  final OpenAyah onOpen;

  @override
  ConsumerState<SurahList> createState() => _SurahListState();
}

class _SurahListState extends ConsumerState<SurahList> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';
  bool _revealedLastRead = false;

  /// Opens with the surah being read in view (a third of the way down), not
  /// always at al-Fatihah. Every row has the prototype's height, so the
  /// offset follows from the list's total length.
  void _revealLastRead(int index, int count) {
    if (_revealedLastRead) return;
    _revealedLastRead = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final rowHeight = (position.maxScrollExtent + position.viewportDimension - _bottomPadding) / count;
      final offset = rowHeight * index - position.viewportDimension / 3;
      _scroll.jumpTo(offset.clamp(0.0, position.maxScrollExtent));
    });
  }

  static const _bottomPadding = 28.0;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Matches the surah number, its name (without diacritics or alef forms), or مكية / مدنية.
  bool _matches(Surah s, String query) {
    if (query.isEmpty) return true;
    if (int.tryParse(query) case final n?) return s.id == n;
    final kind = s.revelation == Revelation.meccan ? AppStrings.meccan : AppStrings.medinan;
    final name = foldForSearch(s.nameAr);
    if (SearchQuran.matchesLatin(s, query)) return true;
    return name.contains(query) ||
        foldForSearch(kind).toLowerCase().startsWith(query) ||
        name.replaceFirst('ال', '').startsWith(query);
  }

  @override
  Widget build(BuildContext context) {
    final surahs = ref.watch(surahsProvider).value ?? const <Surah>[];
    final query = foldForSearch(_query).toLowerCase().replaceFirst(RegExp('^سوره\\s*'), '');
    final shown = surahs.where((s) => _matches(s, query)).toList(growable: false);
    final lastRead = ref.watch(lastPositionProvider)?.surah;
    final searching = query.isNotEmpty;
    if (!searching && lastRead != null && shown.length == surahs.length && surahs.isNotEmpty) {
      _revealLastRead(lastRead - 1, surahs.length);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: AppStrings.surahSearchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searching
                  ? IconButton(
                      tooltip: AppStrings.clear,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _search.clear();
                        _query = '';
                      }),
                    )
                  : null,
              isDense: true,
            ),
          ),
        ),
        if (searching && shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              AppStrings.noSurahFound,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppPalette.of(context).muted),
            ),
          ),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: _bottomPadding),
            prototypeItem: surahs.isEmpty ? null : _SurahTile(surah: surahs.first, isLastRead: false, onTap: () {}),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final surah = shown[i];
              return _SurahTile(
                surah: surah,
                isLastRead: surah.id == lastRead,
                onTap: () => widget.onOpen(AyahRef(surah.id, 1)),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SurahTile extends StatelessWidget {
  const _SurahTile({required this.surah, required this.isLastRead, required this.onTap});

  final Surah surah;
  final VoidCallback onTap;

  /// The surah of the saved reading position: marked so it is easy to find.
  final bool isLastRead;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final kind = surah.revelation == Revelation.meccan ? AppStrings.meccan : AppStrings.medinan;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      child: Material(
        color: isLastRead ? palette.secondaryNeutral : Colors.transparent,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                NumberTile(number: surah.id, selected: isLastRead),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (AppLanguage.isEnglish)
                        Text(
                          AppStrings.surahName(surah.id, surah.nameAr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            fontWeight: FontWeight.w600,
                            color: palette.title,
                          ),
                        )
                      else
                        _SurahName(surah: surah),
                      Text(
                        AppStrings.joinFacts([kind, AppStrings.ayahCount(surah.ayahCount)]),
                        style: TextStyle(fontSize: 13, color: palette.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(AppStrings.pageShort(surah.startPage), style: TextStyle(fontSize: 13, color: palette.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "سُورَةُ البقرة" in QUL's surah-name calligraphy; plain Amiri if that font is missing.
class _SurahName extends StatelessWidget {
  const _SurahName({required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final color = AppPalette.of(context).title;
    if (!QuranFonts.decorations) {
      return Text(
        surah.nameAr,
        style: TextStyle(
          fontFamily: UiFonts.classical,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 1.4,
          color: color,
        ),
      );
    }
    return Semantics(
      label: AppStrings.surahPrefix(surah.nameAr),
      excludeSemantics: true,
      // The ligature codes are Latin; laid out left to right, "سورة" lands on the right.
      child: Text(
        'surah${surah.id.toString().padLeft(3, '0')} surah-icon',
        textDirection: TextDirection.ltr,
        style: TextStyle(fontFamily: QuranFontConfig.surahNamesFamily, fontSize: 30, height: 1.25, color: color),
      ),
    );
  }
}

/// A surah or juz number in a soft square; filled green when [selected].
class NumberTile extends StatelessWidget {
  const NumberTile({super.key, required this.number, this.selected = false});

  final int number;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? Theme.of(context).colorScheme.primary : palette.secondaryNeutral,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        AppStrings.n(number),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: selected ? Theme.of(context).colorScheme.onPrimary : palette.primaryDark,
        ),
      ),
    );
  }
}
