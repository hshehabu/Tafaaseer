import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/core/domain/ayah_ref.dart';
import 'package:tafaseer/core/storage/preferences_provider.dart';
import 'package:tafaseer/features/notes/data/note_photos_repository.dart';
import 'package:tafaseer/features/notes/presentation/providers/note_photos_providers.dart';
import 'package:tafaseer/features/notes/presentation/providers/notes_providers.dart';

import '../helpers/test_preferences.dart';

void main() {
  test('photo names are stored per ayah; unreadable data starts empty', () async {
    final prefs = await createTestPreferences();
    final repo = NotePhotosRepository(prefs);
    await repo.save({
      const AyahRef(2, 255): ['a.jpg', 'b.jpg'],
    });
    expect(repo.load(), {
      const AyahRef(2, 255): ['a.jpg', 'b.jpg'],
    });
    await prefs.setString('note_photos.v1', '{broken');
    expect(repo.load(), isEmpty);
  });

  test('a photo-only note counts as a note; removing a photo can be undone', () async {
    final prefs = await createTestPreferences();
    await NotePhotosRepository(prefs).save({
      const AyahRef(18, 10): ['page.jpg', 'page2.jpg'],
    });
    final container = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    const kahf = AyahRef(18, 10);
    container.read(notesProvider.notifier).write(const AyahRef(1, 1), 'نص').ignore();

    expect(container.read(hasNoteProvider(kahf)), isTrue);
    expect(container.read(notedAyahsProvider), {kahf, const AyahRef(1, 1)});

    final photos = container.read(notePhotosProvider.notifier)..remove(kahf, 'page.jpg');
    expect(container.read(notePhotosOfProvider(kahf)), ['page2.jpg']);
    photos.restore(kahf, 'page.jpg', 0);
    expect(container.read(notePhotosOfProvider(kahf)), ['page.jpg', 'page2.jpg']);

    photos
      ..remove(kahf, 'page.jpg')
      ..remove(kahf, 'page2.jpg');
    expect(container.read(hasNoteProvider(kahf)), isFalse);
    expect(NotePhotosRepository(prefs).load(), isEmpty);
  });
}
