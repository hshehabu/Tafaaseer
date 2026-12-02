import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/logging/app_log.dart';
import '../../../../core/storage/preferences_provider.dart';
import '../../data/note_photos_repository.dart';
import 'notes_providers.dart';

/// Photos are scaled down when taken: a page of handwriting stays readable at
/// this size, and each file is a few hundred KB instead of several MB.
const notePhotoMaxSide = 1600.0;
const notePhotoQuality = 80;

final notePhotosRepositoryProvider = Provider<NotePhotosRepository>(
  (ref) => NotePhotosRepository(ref.watch(preferencesProvider)),
);

/// The private folder holding note photos (removed with the app).
final notePhotosDirectoryProvider = FutureProvider<Directory>((ref) async {
  final docs = await getApplicationDocumentsDirectory();
  return Directory(p.join(docs.path, 'note_photos')).create(recursive: true);
});

final notePhotosProvider = NotifierProvider<NotePhotosController, Map<AyahRef, List<String>>>(NotePhotosController.new);

class NotePhotosController extends Notifier<Map<AyahRef, List<String>>> {
  final _picker = ImagePicker();

  @override
  Map<AyahRef, List<String>> build() => ref.watch(notePhotosRepositoryProvider).load();

  NotePhotosRepository get _repository => ref.read(notePhotosRepositoryProvider);

  /// Takes or picks a photo for [ayah]'s note. Returns false if none was chosen.
  Future<bool> pick(AyahRef ayah, ImageSource source) async {
    await _repository.setPendingAyah(ayah);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: notePhotoMaxSide,
        maxHeight: notePhotoMaxSide,
        imageQuality: notePhotoQuality,
        requestFullMetadata: false,
      );
      if (file == null) return false;
      await _attach(ayah, file);
      return true;
    } finally {
      await _repository.setPendingAyah(null);
    }
  }

  /// Android can close the app while the camera is open (low memory). The
  /// photo is then handed back on the next launch: attach it to the ayah that
  /// was waiting for it.
  Future<void> recoverLostPhoto() async {
    final ayah = _repository.pendingAyah;
    if (ayah == null || !Platform.isAndroid) return;
    try {
      final lost = await _picker.retrieveLostData();
      for (final file in lost.files ?? const <XFile>[]) {
        await _attach(ayah, file);
      }
    } catch (e) {
      AppLog.error('notes', 'could not recover a photo taken before the app closed', e);
    } finally {
      await _repository.setPendingAyah(null);
    }
  }

  Future<void> _attach(AyahRef ayah, XFile file) async {
    final dir = await ref.read(notePhotosDirectoryProvider.future);
    final name = '${ayah.surah}_${ayah.ayah}_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await file.saveTo(p.join(dir.path, name));
    _set({
      ...state,
      ayah: [...?state[ayah], name],
    });
  }

  /// Takes [name] off [ayah]'s note. The file stays until [discard], so the
  /// removal can be undone with [restore].
  void remove(AyahRef ayah, String name) {
    final left = [...?state[ayah]]..remove(name);
    final next = {...state};
    if (left.isEmpty) {
      next.remove(ayah);
    } else {
      next[ayah] = left;
    }
    _set(next);
  }

  void restore(AyahRef ayah, String name, int index) {
    final list = [...?state[ayah]];
    list.insert(index.clamp(0, list.length), name);
    _set({...state, ayah: list});
  }

  /// Deletes a removed photo's file for good.
  Future<void> discard(String name) async {
    final dir = await ref.read(notePhotosDirectoryProvider.future);
    final file = File(p.join(dir.path, name));
    if (await file.exists()) await file.delete();
  }

  void _set(Map<AyahRef, List<String>> next) {
    state = Map.unmodifiable(next);
    _repository.save(state).ignore();
  }
}

/// The photo file names on one ayah's note (empty if none).
final notePhotosOfProvider = Provider.family<List<String>, AyahRef>(
  (ref, ayah) => ref.watch(notePhotosProvider.select((all) => all[ayah] ?? const [])),
);

/// Whether an ayah has a note of any kind: text, photos, or both.
final hasNoteProvider = Provider.family<bool, AyahRef>(
  (ref, ayah) => ref.watch(noteProvider(ayah)) != null || ref.watch(notePhotosOfProvider(ayah)).isNotEmpty,
);

/// Every ayah with a note of any kind.
final notedAyahsProvider = Provider<Set<AyahRef>>(
  (ref) => {...ref.watch(notesProvider).keys, ...ref.watch(notePhotosProvider).keys},
);
