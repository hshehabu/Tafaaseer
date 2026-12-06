import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/logging/app_log.dart';
import '../../../../core/storage/preferences_provider.dart';
import '../../domain/entities/highlight.dart';
import '../../domain/entities/tafsir_entry.dart';

/// Every highlight, by tafsir and the first ayah of its commentary
/// ("muyassar/2:255"), which stay the same when the tafsir database is rebuilt.
final highlightsProvider = NotifierProvider<HighlightsController, Map<String, List<Highlight>>>(
  HighlightsController.new,
);

String highlightsKey(TafsirEntry entry) => '${entry.source.slug}/${entry.first.key}';

/// Stored as one JSON object under `highlights.v1`, like the notes.
class HighlightsController extends Notifier<Map<String, List<Highlight>>> {
  static const _key = 'highlights.v1';

  @override
  Map<String, List<Highlight>> build() {
    final stored = ref.watch(preferencesProvider).getString(_key);
    if (stored == null) return const {};
    try {
      final map = jsonDecode(stored) as Map<String, dynamic>;
      return {
        for (final MapEntry(:key, :value) in map.entries)
          if (value is List) key: [for (final h in value) ?Highlight.tryParse(h)],
      };
    } on FormatException catch (e) {
      AppLog.error('highlights', 'highlights could not be read; starting empty', e);
      return const {};
    }
  }

  void write(TafsirEntry entry, List<Highlight> highlights) {
    final next = {...state};
    if (highlights.isEmpty) {
      next.remove(highlightsKey(entry));
    } else {
      next[highlightsKey(entry)] = List.unmodifiable(highlights);
    }
    state = Map.unmodifiable(next);
    ref.read(preferencesProvider).setString(_key, jsonEncode(state)).ignore();
  }
}
