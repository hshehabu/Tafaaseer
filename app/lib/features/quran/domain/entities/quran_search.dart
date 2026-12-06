import '../../../../core/domain/ayah_ref.dart';
import 'ayah.dart';
import 'surah.dart';

/// What kind of place a search points to.
enum PlaceKind { ayah, page, juz, hizb }

/// A place the query names by number: "2:255", "الكهف ١٠", "page 300", "جزء ٣٠".
typedef SearchPlace = ({PlaceKind kind, int number, AyahRef ref});

/// An ayah containing the searched words. [words] are the positions of the
/// matched words in the ayah (counting only words, not marks or numbers), out of [wordCount].
typedef AyahHit = ({Ayah ayah, Set<int> words, int wordCount});

/// Everything a query found: places, surahs by name, and ayahs by their words.
class QuranSearchResult {
  const QuranSearchResult({this.places = const [], this.surahs = const [], this.ayahs = const [], this.ayahTotal = 0});

  final List<SearchPlace> places;
  final List<Surah> surahs;

  /// The first matches in mushaf order; [ayahTotal] counts them all.
  final List<AyahHit> ayahs;
  final int ayahTotal;

  bool get isEmpty => places.isEmpty && surahs.isEmpty && ayahs.isEmpty;
}
