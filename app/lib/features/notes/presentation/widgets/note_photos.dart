import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/logging/app_log.dart';
import '../../../../core/theme/app_palette.dart';
import '../providers/note_photos_providers.dart';

/// The photos on one ayah's note as small pills (a thumbnail, "صورة ١" and an
/// ✕), plus a button to add one. A photo never takes the note's space: it
/// opens full screen when tapped.
class NotePhotoStrip extends ConsumerWidget {
  const NotePhotoStrip({super.key, required this.ayah});

  final AyahRef ayah;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final photos = ref.read(notePhotosProvider.notifier);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text(AppStrings.takePhoto),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text(AppStrings.fromGallery),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      await photos.pick(ayah, source);
    } catch (e) {
      AppLog.error('notes', 'adding a photo failed', e);
      messenger?.showSnackBar(const SnackBar(content: Text(AppStrings.photoFailed)));
    }
  }

  void _remove(BuildContext context, WidgetRef ref, String name, int index) {
    final photos = ref.read(notePhotosProvider.notifier)..remove(ayah, name);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      photos.discard(name).ignore();
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(AppStrings.photoRemoved),
          action: SnackBarAction(label: AppStrings.undo, onPressed: () => photos.restore(ayah, name, index)),
        ),
      ).closed.then((reason) {
        // The file goes only once the chance to undo has passed.
        if (reason != SnackBarClosedReason.action) photos.discard(name).ignore();
      });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(notePhotosOfProvider(ayah));
    final dir = ref.watch(notePhotosDirectoryProvider).value;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (dir != null)
          for (var i = 0; i < names.length; i++)
            _PhotoPill(
              key: ValueKey(names[i]),
              file: File(p.join(dir.path, names[i])),
              label: AppStrings.photoLabel(toArabicDigits(i + 1)),
              onOpen: () => _openViewer(context, File(p.join(dir.path, names[i]))),
              onRemove: () => _remove(context, ref, names[i], i),
            ),
        ActionChip(
          avatar: const Icon(Icons.add_a_photo_outlined, size: 18),
          label: const Text(AppStrings.addPhoto),
          onPressed: () => _add(context, ref),
        ),
      ],
    );
  }
}

class _PhotoPill extends StatelessWidget {
  const _PhotoPill({super.key, required this.file, required this.label, required this.onOpen, required this.onRemove});

  final File file;
  final String label;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    // Decoded at pill size: a 1600 px photo costs about 10 MB of memory at full
    // size, its thumbnail a few KB.
    final thumbPixels = (28 * MediaQuery.devicePixelRatioOf(context)).round();
    return Material(
      color: palette.controlSurface,
      shape: StadiumBorder(side: BorderSide(color: palette.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 0, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: Image.file(
                  file,
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                  cacheWidth: thumbPixels,
                  errorBuilder: (_, _, _) => SizedBox.square(
                    dimension: 28,
                    child: Icon(Icons.broken_image_outlined, size: 18, color: palette.muted),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontSize: 14, color: palette.title)),
              IconButton(
                tooltip: AppStrings.removePhoto,
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                icon: Icon(Icons.close, color: palette.muted),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The photo full screen: pinch to zoom, tap ✕ or Back to close.
Future<void> _openViewer(BuildContext context, File file) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (context, _, _) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: Image.file(
                    file,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  );
}
