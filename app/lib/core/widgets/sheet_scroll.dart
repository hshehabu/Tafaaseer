import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/widgets.dart';

/// What a [SheetScrollController] moves: the sheet its list lives in.
abstract interface class SheetExtent {
  bool get isFull;

  /// Moves the sheet by [delta] pixels of finger movement (negative is up).
  /// Returns what is left over once the sheet reached full height.
  double dragBy(double delta);

  /// The finger let go after moving the sheet: go to a resting height.
  /// [velocity] is the list's, so positive means the finger was moving up.
  void settle(double velocity);

  /// A new touch takes over from a moving sheet.
  void hold();
}

/// Ties a list to the sheet around it. Below full height a drag always moves
/// the sheet, wherever the text is scrolled to; at full height it scrolls the
/// text, and pulling down at the top of the text lowers the sheet.
///
/// (Flutter's DraggableScrollableSheet lifts only while the text is at its
/// very top. Text reopened where the reader left off is not, so the sheet got
/// stuck at half height.)
class SheetScrollController extends ScrollController {
  SheetScrollController(this.sheet);

  final SheetExtent sheet;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      _SheetScrollPosition(
        sheet: sheet,
        // Short text still has to move the sheet.
        physics: physics.applyTo(const AlwaysScrollableScrollPhysics()),
        context: context,
        oldPosition: oldPosition,
      );
}

class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  _SheetScrollPosition({required this.sheet, required super.physics, required super.context, super.oldPosition});

  final SheetExtent sheet;

  /// The current drag last moved the sheet, so letting go settles it.
  bool _movedSheet = false;

  @override
  void applyUserOffset(double delta) {
    final lowersSheet = delta > 0 && pixels <= minScrollExtent;
    if (!sheet.isFull || lowersSheet) {
      _movedSheet = true;
      delta = sheet.dragBy(delta);
      if (delta == 0) return;
    }
    _movedSheet = !sheet.isFull;
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    if (!_movedSheet) return super.goBallistic(velocity);
    _movedSheet = false;
    sheet.settle(velocity);
    super.goBallistic(0);
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    sheet.hold();
    // Caught mid-way: it settles again when let go, even without a move.
    _movedSheet = !sheet.isFull;
    return super.drag(details, dragCancelCallback);
  }
}
