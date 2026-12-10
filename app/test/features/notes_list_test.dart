import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/core/arabic/arabic_text.dart';
import 'package:tafaseer/core/database/database_providers.dart';
import 'package:tafaseer/core/domain/ayah_ref.dart';
import 'package:tafaseer/core/l10n/app_strings.dart';
import 'package:tafaseer/core/storage/preferences_provider.dart';
import 'package:tafaseer/core/theme/app_palette.dart';
import 'package:tafaseer/features/notes/presentation/providers/notes_providers.dart';
import 'package:tafaseer/features/notes/presentation/widgets/notes_list.dart';
import 'package:tafaseer/features/quran/domain/entities/surah.dart';
import 'package:tafaseer/features/quran/presentation/providers/quran_providers.dart';

import '../helpers/content_db_fixture.dart';
import '../helpers/test_preferences.dart';

Surah _surah(int id, String name) => Surah(
  id: id,
  nameAr: name,
  nameTranslit: '',
  revelation: Revelation.meccan,
  ayahCount: 10,
  firstAyahId: 1,
  startPage: 1,
);

void main() {
  test('a note is laid out in the direction of its first letter', () {
    expect(isRightToLeft('الحمد لله'), isTrue);
    expect(isRightToLeft('Sewochin smetawi'), isFalse);
    expect(isRightToLeft('  ١٢ - Musa'), isFalse);
    expect(isRightToLeft('ሰላም'), isFalse);
    // Quoting a word of the ayah first doesn't turn an English note around, nor the reverse.
    expect(isRightToLeft('فَأُلْقِيَ - tamru sujud endiwerdu'), isFalse);
    expect(isRightToLeft('Musa هو نبي الله موسى'), isTrue);
    expect(isRightToLeft('...'), isTrue);
  });

  test('notes summary uses Arabic number agreement', () {
    expect(AppStrings.notesSummary(1, 1), 'ملاحظة واحدة في سورة واحدة');
    expect(AppStrings.notesSummary(2, 2), 'ملاحظتان في سورتين');
    expect(AppStrings.notesSummary(5, 3), '٥ ملاحظات في ٣ سور');
    expect(AppStrings.notesSummary(12, 11), '١٢ ملاحظة في ١١ سورة');
  });

  testWidgets('notes are grouped by surah, searchable, and open on tap', (tester) async {
    final prefs = await createTestPreferences();
    final db = openFixtureDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        readyContentDatabaseProvider.overrideWithValue(db),
        surahsProvider.overrideWith((ref) async => [_surah(1, 'الفاتحة'), _surah(2, 'البقرة')]),
        ayahByRefProvider.overrideWith((ref, _) async => null),
      ],
    );
    addTearDown(container.dispose);
    container.read(notesProvider.notifier)
      ..write(const AyahRef(2, 255), 'آية الكرسي سيدة آي القرآن').ignore()
      ..write(const AyahRef(1, 2), 'الحمد ثناء بالصفات').ignore()
      ..write(const AyahRef(2, 2), 'هدى للمتقين').ignore();

    AyahRef? opened;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(extensions: const [AppPalette.light]),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: NotesList(onOpenNote: (r) => opened = r)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('٣ ملاحظات في سورتين'), findsOneWidget);
    expect(find.text('سورة الفاتحة'), findsOneWidget);
    expect(find.text('سورة البقرة'), findsOneWidget);
    // Mushaf order: al-Fatihah's note above al-Baqarah's.
    expect(tester.getTopLeft(find.text('سورة الفاتحة')).dy, lessThan(tester.getTopLeft(find.text('سورة البقرة')).dy));

    // Search ignores diacritics and alef forms.
    await tester.enterText(find.byType(TextField), 'الكرسى');
    await tester.pumpAndSettle();
    expect(find.text('سورة الفاتحة'), findsNothing);
    expect(find.text(AppStrings.ayahLabel(255)), findsOneWidget);

    await tester.tap(find.text(AppStrings.ayahLabel(255)));
    expect(opened, const AyahRef(2, 255));

    // And by the ayah itself: its place, or its own words.
    container.read(notesProvider.notifier).write(const AyahRef(1, 1), 'x').ignore();
    for (final (query, ayahs) in [
      ('2:255', [255]),
      ('البقرة ٢', [2]),
      ('page 1', [1, 2]),
      ('baqara', [2, 255]),
      ('الرحمن', [1]),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.textContaining('الآية '), findsNWidgets(ayahs.length), reason: query);
      for (final n in ayahs) {
        expect(find.text(AppStrings.ayahLabel(n)), findsOneWidget, reason: query);
      }
    }
  });
}
