import '../../../../core/domain/ayah_ref.dart';

/// Opens the mushaf at [ref]; [highlight] briefly marks the ayah (a jump or
/// a bookmark, where the reader is looking for one ayah).
typedef OpenAyah = void Function(AyahRef ref, {bool highlight});
