import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/surah_names_en.dart';
import '../entities/quran_search.dart';
import '../entities/surah.dart';
import '../repositories/quran_repository.dart';

/// One search box for the whole Quran: words of an ayah (with or without
/// diacritics, in modern or Uthmani spelling), surah names in Arabic or
/// English, "2:255", "الكهف ١٠", and page, juz and hizb numbers.
class SearchQuran {
  const SearchQuran(this._repository);

  final QuranRepository _repository;

  /// Ayahs listed at most; a common word appears in thousands.
  static const ayahLimit = 100;

  static final _number = RegExp(r'^\d+$');
  static final _pair = RegExp(r'^(\d+)\s*[:/\-,.،\s]\s*(\d+)$');
  static final _named = RegExp(r'^(.*?)\s*(\d+)$');
  static final _arabicLetter = RegExp('[ء-ي]');

  static const _pageWords = {'صفحه', 'الصفحه', 'ص', 'page', 'p', 'pg'};
  static const _juzWords = {'جز', 'الجز', 'juz', 'part', 'para'};
  static const _hizbWords = {'حزب', 'الحزب', 'hizb'};

  Future<QuranSearchResult> call(String input) async {
    final query = foldAyahText(input).toLowerCase();
    if (query.isEmpty) return const QuranSearchResult();
    final surahs = await _repository.getSurahs();

    if (_pair.firstMatch(query) case final m?) {
      return QuranSearchResult(places: _ayah(int.parse(m[1]!), int.parse(m[2]!)));
    }
    if (_number.hasMatch(query)) {
      final n = int.tryParse(query) ?? 0;
      return QuranSearchResult(
        places: [..._page(n), ...await _juz(n), ...await _hizb(n)],
        surahs: [
          for (final s in surahs)
            if (s.id == n) s,
        ],
      );
    }
    if (_named.firstMatch(query) case final m?) {
      final word = m[1]!.replaceAll(RegExp(r'[\s.:،,]+$'), '');
      final n = int.tryParse(m[2]!) ?? 0;
      return QuranSearchResult(
        places: [
          if (_pageWords.contains(word)) ..._page(n),
          if (_juzWords.contains(word)) ...await _juz(n),
          if (_hizbWords.contains(word)) ...await _hizb(n),
          // "الكهف ١٠", "سورة الكهف آية ١٠", "kahf 10"
          for (final s in _byName(surahs, word.replaceFirst(RegExp(r'\s*(الايه|ايه|ayah|aya|verse)$'), '')))
            ..._ayah(s.id, n),
        ],
      );
    }

    final hits = _arabicLetter.allMatches(query).length >= 2
        ? _repository.searchAyahs(query, limit: ayahLimit)
        : (total: 0, hits: const <AyahHit>[]);
    return QuranSearchResult(surahs: _byName(surahs, query), ayahs: hits.hits, ayahTotal: hits.total);
  }

  List<SearchPlace> _ayah(int surah, int ayah) {
    final ref = AyahRef(surah, ayah);
    return _repository.locate(ref) == null ? const [] : [(kind: PlaceKind.ayah, number: ayah, ref: ref)];
  }

  List<SearchPlace> _page(int n) => n < 1 || n > MushafConfig.pageCount
      ? const []
      : [(kind: PlaceKind.page, number: n, ref: _repository.getPage(n).firstAyah)];

  Future<List<SearchPlace>> _juz(int n) async {
    final start = (await _repository.getHizbStarts()).where((h) => h.juz == n).firstOrNull;
    return [if (start != null) (kind: PlaceKind.juz, number: n, ref: start.ref)];
  }

  Future<List<SearchPlace>> _hizb(int n) async {
    final start = (await _repository.getHizbStarts()).where((h) => h.hizb == n).firstOrNull;
    return [if (start != null) (kind: PlaceKind.hizb, number: n, ref: start.ref)];
  }

  /// Exact names first ("ق", "النور"), then names that start with or contain the query.
  static List<Surah> _byName(List<Surah> surahs, String query) {
    final arabic = query.replaceFirst(RegExp(r'^سوره\s*'), '');
    final latin = latinKey(query.replaceFirst(RegExp(r'^(surah|surat|sura)\s+'), ''));
    final ranked = <(int, Surah)>[];
    for (final s in surahs) {
      final name = foldAyahText(s.nameAr);
      final bare = name.startsWith('ال') ? name.substring(2) : name;
      final keys = {if (s.id <= surahNamesEn.length) latinKey(surahNamesEn[s.id - 1]), latinKey(s.nameTranslit)};
      final rank = arabic.isNotEmpty && (name == arabic || bare == arabic) || latin.isNotEmpty && keys.contains(latin)
          ? 0
          : arabic.length >= 2 && (name.startsWith(arabic) || bare.startsWith(arabic)) ||
                latin.length >= 2 && keys.any((k) => k.startsWith(latin))
          ? 1
          : latin.length >= 3 && keys.any((k) => k.contains(latin))
          ? 2
          : null;
      if (rank != null) ranked.add((rank, s));
    }
    ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2.id - b.$2.id);
    return [for (final (_, s) in ranked) s];
  }

  /// Whether [query] (lower case) is the start of [s]'s name in Latin letters.
  static bool matchesLatin(Surah s, String query) {
    final key = latinKey(query);
    return key.length >= 2 &&
        (latinKey(surahNamesEn[s.id - 1]).startsWith(key) || latinKey(s.nameTranslit).startsWith(key));
  }

  /// A forgiving key for Latin spellings: "Al-Baqarah", "baqara" and
  /// "Al Baqara" are one, and so are "Yaseen" and "Ya-Sin".
  static String latinKey(String name) => name
      .toLowerCase()
      .replaceFirst(RegExp(r'^(adh|ash|al|an|ar|as|at|az|ad)[\s\-]+'), '')
      .replaceAll(RegExp('[^a-z]'), '')
      .replaceAll(RegExp('e+|i+'), 'i')
      .replaceAll(RegExp('oo|ou|u+|o'), 'u')
      .replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!)
      .replaceFirst(RegExp(r'h$'), '');
}

/// The words of [searchText] (`modern|uthmani`, see the pipeline's search.py)
/// that [query] matched, and how many words there are.
({Set<int> words, int wordCount}) matchedWords(String searchText, String query) {
  for (final side in searchText.split('|')) {
    // "يا/ايها" is one mushaf word that may be typed as one word or two.
    for (final joint in const [' ', '']) {
      final text = StringBuffer();
      final wordAt = <int>[];
      var word = 0;
      for (var i = 0; i < side.length; i++) {
        final c = side[i];
        final out = c == '/' ? joint : c;
        if (c == ' ') word++;
        if (out.isEmpty) continue;
        text.write(out);
        wordAt.add(word);
      }
      final hay = text.toString();
      final words = <int>{};
      for (var at = hay.indexOf(query); at >= 0; at = hay.indexOf(query, at + 1)) {
        for (var k = at; k < at + query.length; k++) {
          if (hay[k] != ' ') words.add(wordAt[k]);
        }
      }
      if (words.isNotEmpty) return (words: words, wordCount: word + 1);
    }
  }
  return (words: const {}, wordCount: 0);
}
