import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';

/// The tafsir sheet's frame. It behaves like a standard draggable sheet:
/// scrolling the text up first lifts the sheet to full height, then scrolls
/// the text; pulling down at the top of the text lowers it, and from half
/// height closes it. The handle drags it too. When the keyboard opens (writing
/// a note) the sheet goes to full height with its content above the keyboard,
/// and returns to its previous height when the keyboard closes.
class HandleSizedSheet extends StatefulWidget {
  const HandleSizedSheet({super.key, required this.builder, this.above});

  /// Builds the content. Its scrollable must use the given controller, which
  /// is what lets scrolling move the sheet.
  final Widget Function(BuildContext context, ScrollController scrollController) builder;

  /// Shown in the space above the sheet (the ayah being explained). It
  /// shrinks as the sheet rises and must scroll if taller than the space.
  final WidgetBuilder? above;

  @override
  State<HandleSizedSheet> createState() => _HandleSizedSheetState();
}

class _HandleSizedSheetState extends State<HandleSizedSheet> {
  /// The resting height. Landscape screens are short: at 0.55 only the header
  /// and pills would fit, so the sheet rests higher there and the ayah card
  /// keeps a slim strip above it.
  double get _half => _landscape ? 0.72 : 0.55;
  bool _landscape = false;
  static const _full = 1.0;
  static const _min = 0.25;
  static const _motion = Duration(milliseconds: 220);

  final _sheet = DraggableScrollableController();
  bool _closing = false;
  bool _keyboardOpen = false;
  double _sizeBeforeKeyboard = 0.55;

  @override
  void initState() {
    super.initState();
    _sheet.addListener(_closeAtBottom);
  }

  @override
  void dispose() {
    _sheet
      ..removeListener(_closeAtBottom)
      ..dispose();
    super.dispose();
  }

  /// Pulled all the way down: close the sheet.
  void _closeAtBottom() {
    if (_closing || !_sheet.isAttached || _sheet.size > _min + 0.01) return;
    _closing = true;
    Navigator.of(context).maybePop();
  }

  void _animateTo(double size) {
    if (_sheet.isAttached) _sheet.animateTo(size, duration: _motion, curve: Curves.easeOut);
  }

  /// The keyboard opens to full height and closes back to where the sheet was.
  void _followKeyboard(bool open) {
    if (open == _keyboardOpen) return;
    _keyboardOpen = open;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_sheet.isAttached) return;
      if (open) {
        _sizeBeforeKeyboard = _sheet.size;
        _animateTo(_full);
      } else {
        _animateTo(_sizeBeforeKeyboard);
      }
    });
  }

  /// Handle released: a flick goes where it points; otherwise the nearest stop.
  void _onHandleEnd(DragEndDetails details) {
    if (!_sheet.isAttached) return;
    final velocity = details.primaryVelocity ?? 0; // positive = downwards
    final size = _sheet.size;
    if (velocity < -300) return _animateTo(_full);
    if (velocity > 300) return size < _half + 0.02 ? _animateTo(_min) : _animateTo(_half);
    if (size < (_min + _half) / 2) return _animateTo(_min);
    _animateTo((size - _half).abs() < (size - _full).abs() ? _half : _full);
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    _followKeyboard(keyboard > 0);
    final palette = AppPalette.of(context);
    final sheetTheme = Theme.of(context).bottomSheetTheme;

    return LayoutBuilder(
      builder: (context, box) {
        _landscape = box.maxWidth > box.maxHeight;
        final sheet = DraggableScrollableSheet(
          controller: _sheet,
          initialChildSize: _half,
          minChildSize: _min,
          maxChildSize: _full,
          snap: true,
          snapSizes: [_half],
          // The sheet draws its own surface: the route around it is transparent
          // so the space above can hold the ayah preview.
          builder: (context, scrollController) => Material(
            color: sheetTheme.modalBackgroundColor,
            shape: sheetTheme.shape,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (d) {
                    if (_sheet.isAttached) {
                      _sheet.jumpTo((_sheet.size - d.delta.dy / box.maxHeight).clamp(_min, _full));
                    }
                  },
                  onVerticalDragEnd: _onHandleEnd,
                  onTap: () => _animateTo(_sheet.isAttached && _sheet.size < _full ? _full : _half),
                  child: SizedBox(
                    height: 28,
                    width: double.infinity,
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.secondaryBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: keyboard),
                    child: widget.builder(context, scrollController),
                  ),
                ),
              ],
            ),
          ),
        );

        final above = widget.above;
        final routeAnimation = ModalRoute.of(context)?.animation;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // The page around the sheet: a tap closes the sheet, as before.
            Positioned.fill(
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.of(context).maybePop()),
            ),
            if (above != null)
              // Follows the sheet's top edge every frame: shrinks (and scrolls
              // inside) as the sheet rises, fades out near full height, and
              // comes back as it lowers. No rebuild of the sheet itself.
              AnimatedBuilder(
                animation: Listenable.merge([_sheet, ?routeAnimation]),
                builder: (context, child) {
                  final size = _sheet.isAttached ? _sheet.size : _half;
                  final region = box.maxHeight * (1 - size);
                  final free = region - _aboveGap * 2;
                  // How far the sheet route has come in: 0 closed, 1 open. The route
                  // slides everything it holds by (1 - shown) of the height; the
                  // preview is moved back by the same amount so it stays still on
                  // screen and only fades, while the sheet alone slides.
                  final shown = routeAnimation == null ? 1.0 : _routeCurve.transform(routeAnimation.value);
                  final opacity = ((free - _aboveMinHeight) / _aboveFadeRange).clamp(0.0, 1.0) * shown;
                  // Still a Positioned: an unpositioned child would set the Stack's size.
                  if (opacity == 0) return const Positioned(top: 0, left: 0, child: SizedBox.shrink());
                  return Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    // Reaches under the sheet's rounded corners, so no sharp page shows there.
                    height: region + AppPalette.sheetRadius,
                    child: Transform.translate(
                      offset: Offset(0, -box.maxHeight * (1 - shown)),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            top: _aboveGap,
                            left: 12,
                            right: 12,
                            height: free,
                            child: Opacity(opacity: opacity, child: child),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                // Built once per ayah, not per frame of a drag.
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: GestureDetector(
                    // A tap on the ayah goes back to the mushaf, like a tap on the page.
                    onTap: () => Navigator.of(context).maybePop(),
                    child: above(context),
                  ),
                ),
              ),
            Positioned.fill(child: sheet),
          ],
        );
      },
    );
  }

  /// The curve the modal sheet route moves its content with (Flutter's
  /// default for modal bottom sheets, both ways, since its own drag is off).
  static const Curve _routeCurve = Easing.legacyDecelerate;

  /// Space kept between the preview and the screen top / the sheet's edge.
  static const _aboveGap = 10.0;

  /// Below this height the preview is fully hidden; it fades in over the next
  /// [_aboveFadeRange] pixels, so it never pops in or out. The range is short
  /// so a resting sheet (half height, or the landscape height) always leaves
  /// the card fully shown: only a moving sheet passes through the fade.
  static const _aboveMinHeight = 40.0;
  static const _aboveFadeRange = 24.0;
}
