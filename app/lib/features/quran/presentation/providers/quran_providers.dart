import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_providers.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/storage/preferences_provider.dart';
import '../../data/datasources/quran_local_data_source.dart';
import '../../data/repositories/quran_repository_impl.dart';
import '../../data/repositories/reading_position_repository_impl.dart';
import '../../domain/entities/ayah.dart';
import '../../domain/entities/hizb_start.dart';
import '../../domain/entities/mushaf_page.dart';
import '../../domain/entities/surah.dart';
import '../../domain/repositories/quran_repository.dart';
import '../../domain/repositories/reading_position_repository.dart';
import '../../domain/usecases/search_quran.dart';

// Wiring: data source -> repository. Other features read Quran data only
// through quranRepositoryProvider and the providers below (domain types).

final quranRepositoryProvider = Provider<QuranRepository>(
  (ref) => QuranRepositoryImpl(QuranLocalDataSource(ref.watch(readyContentDatabaseProvider))),
);

final readingPositionRepositoryProvider = Provider<ReadingPositionRepository>(
  (ref) => ReadingPositionRepositoryImpl(ref.watch(preferencesProvider)),
);

final searchQuranProvider = Provider((ref) => SearchQuran(ref.watch(quranRepositoryProvider)));

final surahsProvider = FutureProvider<List<Surah>>((ref) => ref.watch(quranRepositoryProvider).getSurahs());

final hizbStartsProvider = FutureProvider<List<HizbStart>>((ref) => ref.watch(quranRepositoryProvider).getHizbStarts());

final bismillahProvider = FutureProvider<String>((ref) => ref.watch(quranRepositoryProvider).getBismillah());

/// One mushaf page (1..604). Synchronous: the repository keeps the nearby
/// pages cached, and a swipe must never show an empty frame.
final mushafPageProvider = Provider.autoDispose.family<MushafPage, int>(
  (ref, page) => ref.watch(quranRepositoryProvider).getPage(page),
);

/// One ayah by reference (bookmarks list).
final ayahByRefProvider = FutureProvider.autoDispose.family<Ayah?, AyahRef>(
  (ref, ayahRef) => ref.watch(quranRepositoryProvider).getAyah(ayahRef),
);

final lastPositionProvider = NotifierProvider<LastPositionController, AyahRef?>(LastPositionController.new);

class LastPositionController extends Notifier<AyahRef?> {
  @override
  AyahRef? build() => ref.watch(readingPositionRepositoryProvider).load();

  void update(AyahRef position) {
    if (position == state) return;
    state = position;
    ref.read(readingPositionRepositoryProvider).save(position).ignore();
  }
}
