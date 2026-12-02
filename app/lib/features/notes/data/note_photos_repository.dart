import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/domain/ayah_ref.dart';
import '../../../core/logging/app_log.dart';

/// Which photo files belong to which ayah's note, stored as one JSON object,
/// {"2:255": ["2_255_1733140000000.jpg", ...]}, under `note_photos.v1`.
/// The files themselves live in the app's private documents folder
/// (see notePhotosDirectoryProvider), so only file names are stored here.
class NotePhotosRepository {
  const NotePhotosRepository(this._prefs);

  final SharedPreferencesWithCache _prefs;
  static const _key = 'note_photos.v1';

  /// The ayah whose note was waiting for the camera. Android may close the
  /// app while the camera is open; the photo is then recovered on the next
  /// launch and attached here.
  static const _pendingKey = 'note_photos.pending_ayah';

  Map<AyahRef, List<String>> load() {
    final stored = _prefs.getString(_key);
    if (stored == null) return const {};
    try {
      final map = jsonDecode(stored) as Map<String, dynamic>;
      return {
        for (final MapEntry(:key, :value) in map.entries)
          if (AyahRef.tryParse(key) case final ref? when value is List && value.isNotEmpty)
            ref: List.unmodifiable(value.whereType<String>()),
      };
    } on FormatException catch (e) {
      AppLog.error('notes', 'note photos could not be read; starting empty', e);
      return const {};
    }
  }

  Future<void> save(Map<AyahRef, List<String>> photos) =>
      _prefs.setString(_key, jsonEncode({for (final MapEntry(:key, :value) in photos.entries) key.key: value}));

  AyahRef? get pendingAyah => AyahRef.tryParse(_prefs.getString(_pendingKey) ?? '');

  Future<void> setPendingAyah(AyahRef? ayah) =>
      ayah == null ? _prefs.remove(_pendingKey) : _prefs.setString(_pendingKey, ayah.key);
}
