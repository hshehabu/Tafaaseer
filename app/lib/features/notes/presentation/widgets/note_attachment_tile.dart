import 'package:flutter/material.dart';

import '../../../../core/l10n/app_strings.dart';

/// Anything placed inside a note (a photo, audio). A long press lifts
/// [lifted], a small card, under the finger to drop elsewhere in the note.
class NoteAttachmentTile extends StatelessWidget {
  const NoteAttachmentTile({
    super.key,
    required this.lifted,
    required this.liftedSize,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.child,
  });

  final Widget lifted;
  final Size liftedSize;
  final VoidCallback onDragStart;

  /// The finger's place on screen.
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: LongPressDraggable<Object>(
      // Sooner than the tafsir sheet's own long press (text selection), so the attachment wins.
      delay: const Duration(milliseconds: 350),
      dragAnchorStrategy: (_, _, _) => Offset(liftedSize.width / 2, liftedSize.height + 16),
      onDragStarted: onDragStart,
      onDragUpdate: (d) => onDragUpdate(d.globalPosition),
      onDragEnd: (_) => onDragEnd(),
      feedback: Material(
        elevation: 10,
        shadowColor: Colors.black45,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: SizedBox.fromSize(size: liftedSize, child: lifted),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: child),
      child: Semantics(container: true, hint: AppStrings.dragHint, child: child),
    ),
  );
}
