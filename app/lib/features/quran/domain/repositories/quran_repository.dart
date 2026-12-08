import '../../../../core/domain/ayah_ref.dart';
import '../entities/ayah.dart';
import '../entities/mushaf_page.dart';
import '../entities/quarter_start.dart';
import '../entities/quran_search.dart';
import '../entities/surah.dart';

abstract interface class QuranRepository {
  /// All 114 surahs in mushaf order.
  Future<List<Surah>> getSurahs();

  /// Null when [ref] does not exist (e.g. 2:300).
  Future<Ayah?> getAyah(AyahRef ref);

  /// By global id (1..6236); used to step to the next or previous ayah.
  Future<Ayah?> getAyahById(int id);

  /// The 240 quarter starts, for the juz index. Read once.
  List<QuarterStart> getQuarterStarts();

  /// The bismillah, taken from ayah 1:1 so it matches the mushaf text exactly.
  Future<String> getBismillah();

  /// One mushaf page (1..604). Synchronous on purpose: it is two indexed
  /// queries (~0.2 ms), and a page swipe must never show an empty frame
  /// while a Future resolves.
  MushafPage getPage(int number);

  /// Surah and juz at the top of every page, page 1 first: what the page
  /// slider shows. Read once; loading whole pages for it would be wasteful.
  List<({int surah, int juz})> getPageStarts();

  /// Where [ref] is in the mushaf: its id and the page it starts on.
  /// Null when [ref] does not exist. Synchronous, so the reader can open on
  /// the right page in its first frame.
  ({int ayahId, int page})? locate(AyahRef ref);

  /// Ayahs containing [query] (already folded with foldAyahText), in mushaf
  /// order: the first [limit] and the total. One pass over 6236 short texts.
  ({int total, List<AyahHit> hits}) searchAyahs(String query, {required int limit});

  /// [query] (folded the same way) in the ayah at [ref]; null when it isn't there.
  AyahHit? findInAyah(AyahRef ref, String query);
}
