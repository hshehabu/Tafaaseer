import 'package:sqlite3/sqlite3.dart';

import '../../../../core/database/content_database.dart';

/// The only place that knows the SQL for Quran tables. Returns raw rows;
/// mapping to entities happens in the models.
class QuranLocalDataSource {
  const QuranLocalDataSource(this._db);

  final ContentDatabase _db;

  static const _ayahColumns = 'id, surah, ayah, text, juz, hizb, page, sajda';

  ResultSet surahs() => _db.select('''
    SELECT s.id, s.name_ar, s.name_translit, s.revelation, s.ayah_count, s.first_ayah_id, a.page AS start_page
    FROM surahs s JOIN ayahs a ON a.id = s.first_ayah_id
    ORDER BY s.id
  ''');

  Row? ayah(int surah, int ayah) =>
      _db.select('SELECT $_ayahColumns FROM ayahs WHERE surah = ? AND ayah = ?', [surah, ayah]).firstOrNull;

  Row? ayahById(int id) => _db.select('SELECT $_ayahColumns FROM ayahs WHERE id = ?', [id]).firstOrNull;

  Row? ayahWithSearchText(int id) =>
      _db.select('SELECT $_ayahColumns, text_search FROM ayahs WHERE id = ?', [id]).firstOrNull;

  /// Ids of the ayahs whose text contains [folded], in mushaf order. A slash
  /// joins what the mushaf writes as one word ("يا/ايها"): either way of typing it matches.
  List<int> searchAyahIds(String folded) => [
    for (final row in _db.select(
      "SELECT id FROM ayahs WHERE instr(replace(text_search, '/', ' '), ?1) "
      "OR instr(replace(text_search, '/', ''), ?1) ORDER BY id",
      [folded],
    ))
      row['id'] as int,
  ];

  /// First ayah of every quarter (240 rows).
  ResultSet quarterStarts() => _db.select('''
    SELECT a.id, a.surah, a.ayah, a.text, a.juz, a.hizb, a.rub, a.page, a.sajda, s.name_ar
    FROM ayahs a JOIN surahs s ON s.id = a.surah
    WHERE a.id IN (SELECT min(id) FROM ayahs GROUP BY rub)
    ORDER BY a.id
  ''');

  /// Surah and juz of the first ayah of every page (604 rows). No ayah of the
  /// Madani mushaf runs over to the next page.
  ResultSet pageStarts() =>
      _db.select('SELECT surah, juz FROM ayahs WHERE id IN (SELECT min(id) FROM ayahs GROUP BY page) ORDER BY page');

  /// The lines of one mushaf page, top to bottom.
  ResultSet mushafLines(int page) => _db.select(
    'SELECT line, kind, surah, first_word, last_word FROM mushaf_lines WHERE page = ? ORDER BY line',
    [page],
  );

  /// Words by id range (one page's words are consecutive).
  ResultSet mushafWords(int firstId, int lastId) => _db.select(
    'SELECT id, ayah_id, is_end, text FROM mushaf_words WHERE id BETWEEN ? AND ? ORDER BY id',
    [firstId, lastId],
  );
}
