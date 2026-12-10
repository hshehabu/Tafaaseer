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
  static final _trailingMarks = RegExp(r'[\s.:،,]+$');
  static final _ayahWord = RegExp(r'\s*(الايه|ايه|ayah|aya|verse)$');
  static final _arabicLetter = RegExp('[ء-ي]');

  /// "2:" on the way to "2:255" is still a 2.
  static String _fold(String input) =>
      foldAyahText(input).toLowerCase().replaceFirst(RegExp(r'(?<=\d)[\s:/\-,.،]+$'), '');

  static const _pageWords = {'صفحه', 'الصفحه', 'ص', 'page', 'p', 'pg'};
  static const _juzWords = {'جز', 'الجز', 'juz', 'part', 'para'};
  static const _hizbWords = {'حزب', 'الحزب', 'hizb'};

  Future<QuranSearchResult> call(String input) async {
    final query = _fold(input);
    if (query.isEmpty) return const QuranSearchResult();
    final surahs = await _repository.getSurahs();

    if (_pair.firstMatch(query) case final m?) {
      return QuranSearchResult(places: _ayah(int.parse(m[1]!), int.parse(m[2]!)));
    }
    if (_number.hasMatch(query)) {
      final n = int.tryParse(query) ?? 0;
      return QuranSearchResult(
        places: [..._page(n), ..._juz(n), ..._hizb(n)],
        surahs: [
          for (final s in surahs)
            if (s.id == n) s,
        ],
      );
    }
    if (_named.firstMatch(query) case final m?) {
      final word = m[1]!.replaceAll(_trailingMarks, '');
      final n = int.tryParse(m[2]!) ?? 0;
      return QuranSearchResult(
        places: [
          if (_pageWords.contains(word)) ..._page(n),
          if (_juzWords.contains(word)) ..._juz(n),
          if (_hizbWords.contains(word)) ..._hizb(n),
          // "الكهف ١٠", "سورة الكهف آية ١٠", "kahf 10"
          for (final s in _byName(surahs, word.replaceFirst(_ayahWord, ''))) ..._ayah(s.id, n),
        ],
      );
    }

    final hits = _arabicLetter.hasMatch(query)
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

  List<SearchPlace> _juz(int n) {
    final start = _repository.getQuarterStarts().where((q) => q.juz == n).firstOrNull;
    return [if (start != null) (kind: PlaceKind.juz, number: n, ref: start.ayah.ref)];
  }

  List<SearchPlace> _hizb(int n) {
    final start = _repository.getQuarterStarts().where((q) => q.hizb == n).firstOrNull;
    return [if (start != null) (kind: PlaceKind.hizb, number: n, ref: start.ayah.ref)];
  }

  /// The same search over ayahs the reader already has (their notes): tells
  /// whether an ayah matches [input], and which of its words do. A number
  /// alone is a surah, an ayah or a page.
  ({bool matches, AyahHit? hit}) Function(AyahRef ref) matcher(String input, List<Surah> surahs) {
    final query = _fold(input);
    ({bool matches, AyahHit? hit}) Function(AyahRef) where(bool Function(AyahRef ref) test) =>
        (ref) => (matches: test(ref), hit: null);
    bool onPage(AyahRef ref, int n) => _repository.locate(ref)?.page == n;

    if (query.isEmpty) return where((_) => false);
    if (_pair.firstMatch(query) case final m?) {
      final wanted = AyahRef(int.parse(m[1]!), int.parse(m[2]!));
      return where((ref) => ref == wanted);
    }
    if (int.tryParse(query) case final n?) return where((ref) => ref.surah == n || ref.ayah == n || onPage(ref, n));
    if (_named.firstMatch(query) case final m?) {
      final word = m[1]!.replaceAll(_trailingMarks, '');
      final n = int.tryParse(m[2]!) ?? 0;
      if (_pageWords.contains(word)) return where((ref) => onPage(ref, n));
      final juz = _juzWords.contains(word);
      if (juz || _hizbWords.contains(word)) {
        final quarters = _repository.getQuarterStarts();
        return where((ref) {
          final id = _repository.locate(ref)?.ayahId;
          if (id == null) return false;
          final quarter = quarters.lastWhere((q) => q.ayah.id <= id);
          return (juz ? quarter.juz : quarter.hizb) == n;
        });
      }
      // "الكهف ١٠", or "آية ١٠" in any surah.
      final name = word.replaceFirst(_ayahWord, '');
      final named = {for (final s in _byName(surahs, name)) s.id};
      return where((ref) => ref.ayah == n && (name.isEmpty || named.contains(ref.surah)));
    }
    final named = {for (final s in _byName(surahs, query)) s.id};
    final words = _arabicLetter.hasMatch(query);
    return (ref) {
      final hit = words ? _repository.findInAyah(ref, query) : null;
      return (matches: hit != null || named.contains(ref.surah), hit: hit);
    };
  }

  /// Exact names first ("ق", "النور"), then names that start with or contain
  /// the query. One letter is the start of the name after its "ال" or "Al-",
  /// which most names would match.
  static List<Surah> _byName(List<Surah> surahs, String query) {
    final arabic = query.replaceFirst(RegExp(r'^سوره\s*'), '');
    final latinQuery = query.replaceFirst(RegExp(r'^(surah|surat|sura)\s+'), '');
    final latin = latinKey(latinQuery);
    final ranked = <(int, Surah)>[];
    for (final s in surahs) {
      final name = foldAyahText(s.nameAr);
      // "آل عمران" is a word and a name, not an article: found by either.
      final family = name.startsWith('ال ');
      final bare = name.startsWith('ال') ? name.substring(2).trimLeft() : name;
      final keys = {if (s.id <= surahNamesEn.length) latinKey(surahNamesEn[s.id - 1]), latinKey(s.nameTranslit)};
      final rank = arabic.isNotEmpty && (name == arabic || bare == arabic) || latin.isNotEmpty && keys.contains(latin)
          ? 0
          : arabic.isNotEmpty && bare.startsWith(arabic) ||
                (arabic.length >= 2 || family) && arabic.isNotEmpty && name.startsWith(arabic) ||
                matchesLatin(s, latinQuery)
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
    if (s.id > surahNamesEn.length) return false;
    final name = surahNamesEn[s.id - 1];
    final key = latinKey(query);
    if (key.isNotEmpty && (latinKey(name).startsWith(key) || latinKey(s.nameTranslit).startsWith(key))) return true;
    // "al" or "al-", on the way to "al-kahf".
    final letters = query.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    return letters.length >= 2 && name.toLowerCase().replaceAll(RegExp('[^a-z]'), '').startsWith(letters);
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
      .replaceFirst(RegExp(r'(?<=.)h$'), '');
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
