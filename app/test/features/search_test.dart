// Against the real database: skipped when assets/db/tafaseer.db is absent.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/app/theme/app_theme.dart';
import 'package:tafaseer/core/config/app_config.dart';
import 'package:tafaseer/core/database/content_database.dart';
import 'package:tafaseer/core/database/database_providers.dart';
import 'package:tafaseer/core/domain/ayah_ref.dart';
import 'package:tafaseer/core/l10n/app_strings.dart';
import 'package:tafaseer/features/quran/data/datasources/quran_local_data_source.dart';
import 'package:tafaseer/features/quran/data/repositories/quran_repository_impl.dart';
import 'package:tafaseer/features/quran/domain/entities/quran_search.dart';
import 'package:tafaseer/features/quran/domain/usecases/search_quran.dart';
import 'package:tafaseer/features/quran/presentation/widgets/search_sheet.dart';

void main() {
  final file = File(ContentDbConfig.assetPath);
  final skip = file.existsSync() ? false : 'no ${ContentDbConfig.assetPath}; run the pipeline';
  late ContentDatabase db;
  late SearchQuran search;
  setUpAll(() {
    if (!file.existsSync()) return;
    db = ContentDatabase.open(file.path);
    search = SearchQuran(QuranRepositoryImpl(QuranLocalDataSource(db)));
  });
  tearDownAll(() {
    if (file.existsSync()) db.close();
  });

  Future<List<AyahRef>> ayahs(String q) async => [for (final h in (await search(q)).ayahs) h.ayah.ref];
  Future<List<int>> surahs(String q) async => [for (final s in (await search(q)).surahs) s.id];
  Future<List<(PlaceKind, AyahRef)>> places(String q) async => [
    for (final p in (await search(q)).places) (p.kind, p.ref),
  ];

  test('words are found in modern, Uthmani and diacritised spelling', () async {
    for (final q in ['الصراط المستقيم', 'الصرط المستقيم', 'ٱلصِّرَٰطَ ٱلۡمُسۡتَقِيمَ']) {
      expect(await ayahs(q), contains(const AyahRef(1, 6)), reason: q);
    }
    expect(await ayahs('فغو'), [const AyahRef(20, 121)]);
    expect(await ayahs('يا أيها المزمل'), [const AyahRef(73, 1)]);
    expect(await ayahs('ياأيها المزمل'), [const AyahRef(73, 1)]);
    final hit = (await search('الحي القيوم')).ayahs.first;
    expect(hit.ayah.ref, const AyahRef(2, 255));
    expect(hit.words, {5, 6});
    expect((await search('من')).ayahs, hasLength(SearchQuran.ayahLimit));
  }, skip: skip);

  test('surahs by name, Arabic or Latin', () async {
    expect((await surahs('الكهف')).first, 18);
    expect((await surahs('سورة ق')).first, 50);
    for (final (q, id) in [('kahf', 18), ('Al Baqara', 2), ('yaseen', 36), ('surah mulk', 67), ('rahman', 55)]) {
      expect((await surahs(q)).firstOrNull, id, reason: q);
    }
  }, skip: skip);

  test('results start with the first letter', () async {
    expect((await search('م')).ayahs, isNotEmpty);
    expect((await surahs('م')), containsAll([5, 19, 47, 67]));
    expect((await surahs('ص')).first, 38);
    // The "ال" of most names doesn't count as their first letter.
    expect((await surahs('ا')), allOf(contains(3), isNot(contains(2))));
    expect((await surahs('عمران')), [3]);
    expect((await surahs('k')), containsAll([18, 108]));
    expect((await surahs('h')), containsAll([11, 15, 22]));
    for (final q in ['al', 'al-', 'al-k']) {
      expect(await surahs(q), contains(18), reason: q);
    }
    expect(await places('2:'), isNotEmpty);
  }, skip: skip);

  test('places by number', () async {
    const kursi = (PlaceKind.ayah, AyahRef(2, 255));
    for (final q in ['2:255', '٢:٢٥٥', '2 255', 'البقرة ٢٥٥', 'baqarah 255', 'سورة البقرة آية ٢٥٥']) {
      expect((await places(q)).first, kursi, reason: q);
    }
    expect(await places('2:300'), isEmpty);
    expect(await places('صفحة ٢'), [(PlaceKind.page, const AyahRef(2, 1))]);
    expect(await places('Juz 30'), [(PlaceKind.juz, const AyahRef(78, 1))]);
    expect([for (final (kind, _) in await places('18')) kind], [PlaceKind.page, PlaceKind.juz, PlaceKind.hizb]);
    expect((await places('99999999999999999999')), isEmpty);
  }, skip: skip);

  testWidgets('the sheet shows results as you type and returns the chosen ayah', (tester) async {
    SearchChoice? choice;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [readyContentDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) =>
                TextButton(onPressed: () async => choice = await showSearchSheet(context), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'فغوى');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text(AppStrings.searchAyahs(1)), findsOneWidget);
    await tester.tap(find.textContaining('١٢١').first);
    await tester.pumpAndSettle();
    expect(choice, (ref: const AyahRef(20, 121), highlight: true));
  }, skip: skip != false);
}
