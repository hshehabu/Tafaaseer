import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import '../../../../core/database/content_database.dart';

/// The only place that knows the SQL for tafsir tables.
class TafsirLocalDataSource {
  TafsirLocalDataSource(this._db);

  final ContentDatabase _db;
  final _dictionaries = <int, Uint8List?>{};

  static const _sourceColumns = '''
    t.id AS t_id, t.slug, t.name_ar, t.short_name_ar, t.author_ar, t.died_hijri, t.sort_order, t.is_default''';

  ResultSet sources() => _db.select('SELECT $_sourceColumns FROM tafsirs t ORDER BY t.sort_order');

  /// One row per tafsir for the ayah. Uses the (ayah_id, tafsir_id) primary
  /// key: an index seek, about 0.1 ms with every join.
  ResultSet entriesForAyah(int ayahId) => _db.select(
    '''
    SELECT e.id, e.words, e.words_without_isnad, $_sourceColumns,
           f.surah AS first_surah, f.ayah AS first_ayah, l.surah AS last_surah, l.ayah AS last_ayah
    FROM tafsir_ayahs ta
    JOIN tafsir_entries e ON e.id = ta.entry_id
    JOIN tafsirs t ON t.id = ta.tafsir_id
    JOIN ayahs f ON f.id = e.first_ayah_id
    JOIN ayahs l ON l.id = e.last_ayah_id
    WHERE ta.ayah_id = ?
    ORDER BY t.sort_order
  ''',
    [ayahId],
  );

  /// The compressed body of one entry and its tafsir's zlib dictionary, or
  /// null if the id is unknown.
  ({Uint8List body, Uint8List? dictionary})? body(int entryId) {
    final row = _db.select('SELECT tafsir_id, body FROM tafsir_entries WHERE id = ?', [entryId]).firstOrNull;
    if (row == null) return null;
    return (body: row['body'] as Uint8List, dictionary: _dictionary(row['tafsir_id'] as int));
  }

  /// 32 KB per tafsir, read once.
  Uint8List? _dictionary(int tafsirId) => _dictionaries.putIfAbsent(
    tafsirId,
    () =>
        _db.select('SELECT dictionary FROM tafsir_dictionaries WHERE tafsir_id = ?', [
              tafsirId,
            ]).firstOrNull?['dictionary']
            as Uint8List?,
  );
}
