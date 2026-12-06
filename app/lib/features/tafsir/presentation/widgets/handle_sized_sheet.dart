import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/sheet_scroll.dart';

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

class _HandleSizedSheetState extends State<HandleSizedSheet>
    with SingleTickerProviderStateMixin
    implements SheetExtent {
  /// The resting height. Landscape screens are short: at 0.55 only the header
  /// and pills would fit, so the sheet rests higher there and the ayah card
  /// keeps a slim strip above it.
  double get _half => _landscape ? 0.72 : 0.55;
  bool _landscape = false;
  static const _full = 1.0;
  static const _min = 0.25;
  static const _motion = Duration(milliseconds: 220);

  /// The sheet's height as a share of the space it has.
  late final AnimationController _size = AnimationController(vsync: this, value: 0.55)..addListener(_closeAtBottom);
  late final _scroll = SheetScrollController(this);
  double _available = 1;
  bool _closing = false;
  bool _keyboardOpen = false;
  double _sizeBeforeKeyboard = 0.55;
  bool _placed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = MediaQuery.sizeOf(context);
    final landscape = screen.width > screen.height;
    if (_placed && landscape == _landscape) return;
    // Opening, or the phone turned: rest at this orientation's height, unless it is at full height.
    final resting = !_placed || (_size.value - _half).abs() < 0.02;
    _landscape = landscape;
    _placed = true;
    if (resting) _size.value = _half;
  }

  @override
  void dispose() {
    _size.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  bool get isFull => _size.value >= _full;

  @override
  double dragBy(double delta) {
    final target = _size.value - delta / _available;
    _size.value = target.clamp(_min, _full);
    return target > _full ? (_full - target) * _available : 0;
  }

  @override
  void settle(double velocity) => _settle(-velocity);

  @override
  void hold() {
    if (!_closing) _size.stop();
  }

  /// Pulled all the way down: close the sheet.
  void _closeAtBottom() {
    if (_closing || _size.value > _min + 0.01) return;
    _closing = true;
    Navigator.of(context).maybePop();
  }

  void _animateTo(double size) => _size.animateTo(size, duration: _motion, curve: Curves.easeOut);

  /// The keyboard opens to full height and closes back to where the sheet was.
  void _followKeyboard(bool open) {
    if (open == _keyboardOpen) return;
    _keyboardOpen = open;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (open) {
        _sizeBeforeKeyboard = _size.value;
        _animateTo(_full);
      } else {
        _animateTo(_sizeBeforeKeyboard);
      }
    });
  }

  /// Let go: a flick goes where it points; otherwise the nearest stop.
  /// [velocity] is the finger's, positive downwards.
  void _settle(double velocity) {
    final size = _size.value;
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
        _available = box.maxHeight;
        // The sheet draws its own surface: the route around it is transparent
        // so the space above can hold the ayah preview.
        final surface = Material(
          color: sheetTheme.modalBackgroundColor,
          shape: sheetTheme.shape,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (_) => hold(),
                onVerticalDragUpdate: (d) => dragBy(d.delta.dy),
                onVerticalDragEnd: (d) => _settle(d.primaryVelocity ?? 0),
                onTap: () => _animateTo(isFull ? _half : _full),
                child: SizedBox(
                  height: 28,
                  width: double.infinity,
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: palette.secondaryBorder, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: keyboard),
                  child: widget.builder(context, _scroll),
                ),
              ),
            ],
          ),
        );
        // Only the height changes while dragging; the content is not rebuilt.
        final sheet = AnimatedBuilder(
          animation: _size,
          builder: (context, child) => Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(height: box.maxHeight * _size.value, width: double.infinity, child: child),
          ),
          child: surface,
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
                animation: Listenable.merge([_size, ?routeAnimation]),
                builder: (context, child) {
                  final size = _size.value;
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
