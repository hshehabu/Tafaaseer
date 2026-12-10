import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:tafaseer/app/theme/app_theme.dart';
import 'package:tafaseer/core/domain/ayah_ref.dart';
import 'package:tafaseer/core/l10n/app_strings.dart';
import 'package:tafaseer/core/storage/preferences_provider.dart';
import 'package:tafaseer/features/notes/domain/note_body.dart';
import 'package:tafaseer/features/notes/presentation/providers/note_photos_providers.dart';
import 'package:tafaseer/features/notes/presentation/providers/notes_providers.dart';
import 'package:tafaseer/features/notes/presentation/widgets/note_photos.dart';
import 'package:tafaseer/features/tafsir/presentation/widgets/ayah_note_editor.dart';

const _ayah = AyahRef(2, 255);

void main() {
  late ProviderContainer container;

  Future<void> open(WidgetTester tester, String text, List<String> photos) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final prefs = await SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions());
    container = ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        notePhotosDirectoryProvider.overrideWith((ref) => Directory('no_such_folder')),
      ],
    );
    addTearDown(container.dispose);
    for (final (i, name) in photos.indexed) {
      container.read(notePhotosProvider.notifier).restore(_ayah, name, i);
    }
    container.read(notesProvider.notifier).write(_ayah, text).ignore();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SelectionArea(
                child: CustomScrollView(
                  slivers: [SelectionContainer.disabled(child: AyahNoteEditor(ayah: _ayah))],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String? stored() => container.read(noteProvider(_ayah));

  /// Long-presses the photo and drops it at [target].
  Future<void> dragPhoto(WidgetTester tester, Offset target) async {
    final gesture = await tester.startGesture(tester.getCenter(find.byType(NotePhotoTile).first));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(target - const Offset(0, 5));
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();
    expect(find.byKey(const ValueKey('photo_drop_line')), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('photo_drop_line')), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('a photo is dropped between two lines, and moving it away rejoins them', (tester) async {
    await open(tester, 'one\ntwo\nthree', ['a.jpg']);
    final field = tester.getRect(find.byType(TextField).first);
    // Just under the first of three lines.
    await dragPhoto(tester, Offset(field.center.dx, field.top + field.height / 3));
    expect(stored(), 'one\n${photoMarker}a.jpg\ntwo\nthree');

    // Back above everything.
    await dragPhoto(tester, tester.getTopLeft(find.byType(TextField).first) + const Offset(100, 2));
    expect(stored(), '${photoMarker}a.jpg\none\ntwo\nthree');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wrapped sentence split by a photo comes back with its space', (tester) async {
    final sentence = List.filled(40, 'word').join(' ');
    await open(tester, sentence, ['a.jpg']);
    final field = tester.getRect(find.byType(TextField).first);
    await dragPhoto(tester, field.center);
    final parts = stored()!.split('\n');
    expect(parts, hasLength(3));
    expect('${parts[0]} ${parts[2]}', sentence);
    await dragPhoto(tester, tester.getTopLeft(find.byType(TextField).first) + const Offset(100, 2));
    expect(stored(), '${photoMarker}a.jpg\n$sentence');
  });

  testWidgets('a new photo goes at the cursor', (tester) async {
    await open(tester, 'one\ntwo', []);
    await tester.showKeyboard(find.byType(TextField));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(text: 'one\ntwo', selection: TextSelection.collapsed(offset: 3)),
    );
    await tester.pump();
    container.read(notePhotosProvider.notifier).restore(_ayah, 'new.jpg', 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(stored(), 'one\n${photoMarker}new.jpg\ntwo');
  });

  testWidgets('removing a photo rejoins the text; undo puts it back in its place', (tester) async {
    const note = 'one\n${photoMarker}a.jpg\ntwo';
    await open(tester, note, ['a.jpg']);
    await tester.tap(find.byTooltip(AppStrings.removePhoto));
    await tester.pumpAndSettle();
    expect(stored(), 'one\ntwo');
    await tester.tap(find.text(AppStrings.undo));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    expect(stored(), note);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing right after typing saves; only opening a note leaves it as it was', (tester) async {
    Future<void> close() async {
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SizedBox()));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    await open(tester, 'one', ['a.jpg']);
    await close();
    expect(stored(), 'one');

    await open(tester, 'one', []);
    await tester.enterText(find.byType(TextField), 'one more');
    await close();
    expect(stored(), 'one more');
  });

  testWidgets('"Saved" shows once a change is saved; leaving the app saves at once', (tester) async {
    double shown() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(of: find.byKey(const ValueKey('note_saved')), matching: find.byType(AnimatedOpacity)),
        )
        .opacity;
    await open(tester, 'one', []);
    expect(shown(), 0);
    await tester.enterText(find.byType(TextField), 'one two');
    await tester.pump();
    expect((shown(), stored()), (0, 'one'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect((shown(), stored()), (1, 'one two'));

    await tester.enterText(find.byType(TextField), 'one two three');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(stored(), 'one two three');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });
}
