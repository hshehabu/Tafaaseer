// The second test needs the real database; skipped when assets/db/tafaseer.db is absent.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/app/app.dart';
import 'package:tafaseer/app/startup/app_startup.dart';
import 'package:tafaseer/core/config/app_config.dart';
import 'package:tafaseer/core/database/content_database.dart';
import 'package:tafaseer/core/database/database_providers.dart';
import 'package:tafaseer/core/l10n/app_language.dart';
import 'package:tafaseer/core/l10n/app_strings.dart';
import 'package:tafaseer/core/l10n/surah_names_en.dart';
import 'package:tafaseer/core/storage/preferences_provider.dart';
import 'package:tafaseer/features/notes/domain/note_attachments.dart';
import 'package:tafaseer/features/settings/presentation/settings_providers.dart';

import '../helpers/test_preferences.dart';

void main() {
  tearDown(() => AppLanguage.current = AppLanguage.arabic);

  test('114 English surah names; audio names carry their length', () {
    expect(surahNamesEn, hasLength(114));
    final name = audioFileName('2_255_1', const Duration(seconds: 32), '.m4a');
    expect(name, '2_255_1_32s.m4a');
    expect(audioLength(name), const Duration(seconds: 32));
    expect(audioLength(audioFileName('x', null, '.mp3')), isNull);
    expect(isAudioAttachment(name), isTrue);
    expect(isAudioAttachment('2_255_1.jpg'), isFalse);
    expect(AppStrings.duration(const Duration(minutes: 1, seconds: 5)), '١:٠٥');
  });

  testWidgets(
    'follows the phone, switches language in place, and is shown once',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final prefs = await createTestPreferences();
      final db = ContentDatabase.open(ContentDbConfig.assetPath);
      addTearDown(db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(prefs),
            readyContentDatabaseProvider.overrideWithValue(db),
            appStartupProvider.overrideWith((ref) async {}),
          ],
          child: const TafaseerApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsOneWidget);
      expect(Directionality.of(tester.element(find.text('Get started'))), TextDirection.ltr);

      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      expect(find.text('لنبدأ'), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      expect(Directionality.of(tester.element(find.text('لنبدأ'))), TextDirection.rtl);

      Future<void> next(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await next('لنبدأ');
      await next('التالي');
      // Holding the page number and sliding right goes back through the mushaf.
      expect(find.text('٢٩٥'), findsOneWidget);
      final finger = await tester.startGesture(tester.getCenter(find.text('٢٩٥')));
      await tester.pump(const Duration(milliseconds: 400));
      await finger.moveBy(const Offset(1000, 0));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('١'), findsOneWidget);
      expect(find.text(AppStrings.slideDone), findsOneWidget);
      await next('التالي');
      expect(find.text(AppStrings.notesSample), findsOneWidget);
      await next('التالي');
      final container = ProviderScope.containerOf(tester.element(find.text('افتح المصحف')));
      // Not pumped further: the mushaf prepares pages in idle time, which the test clock never reaches.
      await tester.tap(find.text('افتح المصحف'));
      final saved = container.read(settingsProvider);
      expect((saved.language, saved.introSeen), (AppLanguage.arabic, true));
    },
    skip: !File(ContentDbConfig.assetPath).existsSync(),
  );
}
