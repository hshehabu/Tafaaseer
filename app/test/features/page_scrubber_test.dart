import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/app/theme/app_theme.dart';
import 'package:tafaseer/core/config/app_config.dart';
import 'package:tafaseer/core/database/content_database.dart';
import 'package:tafaseer/features/quran/data/datasources/quran_local_data_source.dart';
import 'package:tafaseer/features/quran/data/repositories/quran_repository_impl.dart';
import 'package:tafaseer/features/quran/presentation/widgets/page_scrubber.dart';

void main() {
  test('a held finger: still at first, fine nearby, every page within reach', () {
    int at(double x) => pageUnderHeldFinger(origin: 300, pressX: 200, x: x, width: 400);
    expect(at(206), 300);
    expect(at(185), inInclusiveRange(301, 306));
    expect(at(215), inInclusiveRange(294, 299));
    expect(at(15), 604);
    expect(at(390), 1);
  });

  test('page starts agree with the pages themselves', () {
    final db = ContentDatabase.open(ContentDbConfig.assetPath);
    addTearDown(db.close);
    final repo = QuranRepositoryImpl(QuranLocalDataSource(db));
    final starts = repo.getPageStarts();
    expect(starts, hasLength(604));
    for (var n = 1; n <= 604; n++) {
      final page = repo.getPage(n);
      expect(starts[n - 1], (surah: page.surah, juz: page.juz), reason: 'page $n');
    }
  }, skip: !File(ContentDbConfig.assetPath).existsSync());

  testWidgets('dragging the line: page 1 on the right, 604 on the left', (tester) async {
    final page = ValueNotifier(300);
    addTearDown(page.dispose);
    var released = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Align(
          alignment: Alignment.bottomCenter,
          child: PageScrubber(
            page: page,
            origin: 300,
            surahNameOf: (p) => 'surah of $p',
            juzOf: (_) => 15,
            onChanged: (p) => page.value = p,
            onReleased: () => released++,
          ),
        ),
      ),
    );
    final line = find.byWidgetPredicate((w) => w is CustomPaint && w.size.height == 48);
    final gesture = await tester.startGesture(tester.getCenter(line));
    await gesture.moveBy(const Offset(400, 0));
    await tester.pump();
    expect(find.text('surah of 1'), findsOneWidget);
    await gesture.moveBy(const Offset(-800, 0));
    await tester.pump();
    expect(find.text('surah of 604'), findsOneWidget);
    expect(released, 0);
    await gesture.up();
    expect(released, 1);
  });
}
