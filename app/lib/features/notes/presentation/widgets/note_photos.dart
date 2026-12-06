import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/logging/app_log.dart';
import '../../../../core/theme/app_palette.dart';
import '../providers/note_photos_providers.dart';
import 'note_attachment_tile.dart';

/// Takes a photo or picks one, then adds it to [ayah]'s note. The note editor
/// places it where the reader was typing.
Future<void> addNotePhoto(BuildContext context, WidgetRef ref, AyahRef ayah, ImageSource source) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await ref.read(notePhotosProvider.notifier).pick(ayah, source);
  } catch (e) {
    AppLog.error('notes', 'adding a photo failed', e);
    messenger?.showSnackBar(SnackBar(content: Text(AppStrings.photoFailed)));
  }
}

/// A photo inside a note: full width with soft corners, tap to view, ✕ to
/// remove. A long press lifts it as a small card under the finger, to drop
/// elsewhere in the note.
class NotePhotoTile extends StatelessWidget {
  const NotePhotoTile({
    super.key,
    required this.file,
    required this.onRemove,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final File file;
  final VoidCallback onRemove;
  final VoidCallback onDragStart;

  /// The finger's place on screen.
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  static const _lifted = Size(132, 99);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    // Decoded at the width it is shown, not at the photo's 1600 px.
    final pixels = (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round();
    Widget image({double? height}) => Image.file(
      file,
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      cacheWidth: pixels,
      errorBuilder: (_, _, _) => SizedBox(
        height: height ?? 120,
        child: Center(child: Icon(Icons.broken_image_outlined, color: palette.muted)),
      ),
    );
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Material(
        color: palette.secondaryNeutral,
        child: InkWell(
          onTap: () => openNotePhoto(context, file),
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 120, maxHeight: 240), child: image()),
        ),
      ),
    );
    return NoteAttachmentTile(
      liftedSize: _lifted,
      lifted: image(height: _lifted.height),
      onDragStart: onDragStart,
      onDragUpdate: onDragUpdate,
      onDragEnd: onDragEnd,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Semantics(image: true, label: AppStrings.photoInNote, child: photo),
          PositionedDirectional(
            top: 8,
            end: 8,
            child: _GlassButton(icon: Icons.close_rounded, tooltip: AppStrings.removePhoto, onTap: onRemove),
          ),
          const PositionedDirectional(
            bottom: 8,
            start: 8,
            child: IgnorePointer(child: _GlassButton(icon: Icons.open_with_rounded)),
          ),
        ],
      ),
    );
  }
}

/// A small round frosted button over a photo.
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, this.tooltip, this.onTap});

  final IconData icon;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Material(
          color: Colors.black.withValues(alpha: 0.32),
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(dimension: 32, child: Icon(icon, size: 18, color: Colors.white)),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// The photo full screen: pinch to zoom, tap ✕ or Back to close.
Future<void> openNotePhoto(BuildContext context, File file) {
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
