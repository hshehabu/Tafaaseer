import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/app/theme/app_theme.dart';
import 'package:tafaseer/core/l10n/app_strings.dart';
import 'package:tafaseer/features/quran/domain/entities/surah.dart';
import 'package:tafaseer/features/tafsir/presentation/widgets/ayah_picker.dart';

void main() {
  Future<void> open(WidgetTester tester, {required int ayahs, required int current}) async {
    final surah = Surah(
      id: 2,
      nameAr: 'البقرة',
      nameTranslit: 'Al-Baqarah',
      ayahCount: ayahs,
      revelation: Revelation.medinan,
      firstAyahId: 8,
      startPage: 2,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAyahPicker(context, surah: surah, current: current),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  // Al-Kawthar's one row, and a long surah open at its start.
  for (final ayahs in [3, 286]) {
    testWidgets('pulling the numbers of $ayahs ayahs down closes the list', (tester) async {
      await open(tester, ayahs: ayahs, current: 2);
      final number = find.text(AppStrings.n(2));
      final before = tester.getTopLeft(number).dy;
      final finger = await tester.startGesture(tester.getCenter(number));
      await finger.moveBy(const Offset(0, 30));
      await finger.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(tester.getTopLeft(number).dy, greaterThan(before + 10), reason: 'it follows the finger');
      await finger.moveBy(const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a long surah opens at the current ayah', (tester) async {
    await open(tester, ayahs: 286, current: 255);
    expect(find.text(AppStrings.n(255)).hitTestable(), findsOneWidget);
  });
}
