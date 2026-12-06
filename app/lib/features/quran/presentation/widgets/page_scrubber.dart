import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_bar.dart';

/// The page a held finger points at. It starts at [origin], where the finger
/// went down ([pressX]); sliding left goes forward, as the mushaf does, and the
/// screen's edges are the first and last page. It starts slowly, so nearby
/// pages are easy to hit, and a resting finger's tremble changes nothing.
int pageUnderHeldFinger({required int origin, required double pressX, required double x, required double width}) {
  const still = 10.0;
  const edge = 20.0;
  final moved = x - pressX;
  if (moved.abs() <= still) return origin;
  final forward = moved < 0;
  final room = math.max(1.0, (forward ? pressX : width - pressX) - edge - still);
  final share = math.pow(((moved.abs() - still) / room).clamp(0.0, 1.0), 1.6);
  return (origin + share * ((forward ? MushafConfig.pageCount : 1) - origin)).round();
}

/// Wakes the page slider: hold, slide without lifting, let go.
class ScrubHandle extends StatelessWidget {
  const ScrubHandle({
    super.key,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
    this.behavior = HitTestBehavior.translucent,
    this.child,
  });

  final VoidCallback onStart;

  /// Where the finger went down and where it is now, across the screen.
  final void Function(double pressX, double x) onMove;
  final VoidCallback onEnd;
  final HitTestBehavior behavior;
  final Widget? child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: behavior,
    gestures: {
      LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
        () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 300)),
        (recognizer) => recognizer
          ..onLongPressStart = ((_) => onStart())
          ..onLongPressMoveUpdate = ((d) => onMove(d.globalPosition.dx - d.offsetFromOrigin.dx, d.globalPosition.dx))
          ..onLongPressEnd = ((_) => onEnd()),
      ),
    },
    child: child,
  );
}

/// The whole mushaf as one line, first page on the right, with the surah and
/// page the reader would land on shown above it.
class PageScrubber extends StatelessWidget {
  const PageScrubber({
    super.key,
    required this.page,
    required this.origin,
    required this.surahNameOf,
    required this.juzOf,
    required this.onChanged,
    required this.onReleased,
  });

  final ValueListenable<int> page;

  /// The page being read: marked on the line, and easy to come back to.
  final int origin;
  final String Function(int page) surahNameOf;
  final int Function(int page) juzOf;
  final ValueChanged<int> onChanged;
  final VoidCallback onReleased;

  static const _last = MushafConfig.pageCount;

  void _point(double x, double width) {
    final at = (1 - x / width).clamp(0.0, 1.0);
    // Close to the page being read counts as that page.
    final originX = (1 - (origin - 1) / (_last - 1)) * width;
    onChanged((x - originX).abs() < 5 ? origin : 1 + (at * (_last - 1)).round());
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: SoftGlass(
            radius: 30,
            opacity: 0.9,
            child: ValueListenableBuilder(
              valueListenable: page,
              builder: (context, page, _) => Padding(
                padding: const EdgeInsets.fromLTRB(26, 18, 26, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      surahNameOf(page),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 22, height: 1.3, fontWeight: FontWeight.w700, color: palette.title),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.joinFacts([AppStrings.page(page), AppStrings.juz(juzOf(page))]),
                      style: TextStyle(
                        fontSize: 14.5,
                        color: palette.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      slider: true,
                      label: AppStrings.slideToPage,
                      value: AppStrings.page(page),
                      increasedValue: AppStrings.page(math.min(page + 1, _last)),
                      decreasedValue: AppStrings.page(math.max(page - 1, 1)),
                      onIncrease: () => onChanged(math.min(page + 1, _last)),
                      onDecrease: () => onChanged(math.max(page - 1, 1)),
                      onTap: onReleased,
                      child: LayoutBuilder(
                        builder: (context, box) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true,
                          dragStartBehavior: DragStartBehavior.down,
                          onTapUp: (d) {
                            _point(d.localPosition.dx, box.maxWidth);
                            onReleased();
                          },
                          onHorizontalDragStart: (d) => _point(d.localPosition.dx, box.maxWidth),
                          onHorizontalDragUpdate: (d) => _point(d.localPosition.dx, box.maxWidth),
                          onHorizontalDragEnd: (_) => onReleased(),
                          child: CustomPaint(
                            size: Size(box.maxWidth, 48),
                            painter: _LinePainter(
                              at: (page - 1) / (_last - 1),
                              origin: (origin - 1) / (_last - 1),
                              palette: palette,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.at, required this.origin, required this.palette});

  /// Shares of the mushaf, 0 to 1 from the right.
  final double at;
  final double origin;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final thumb = Offset((1 - at) * size.width, y);
    final line = Paint()
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = palette.brightness == Brightness.dark ? palette.secondaryBorder : palette.secondaryNeutral;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    final green = Paint()..color = palette.primary;
    canvas.drawLine(Offset(size.width, y), thumb, line..color = palette.primary);
    canvas.drawCircle(Offset((1 - origin) * size.width, y - 17), 2.5, green);
    canvas.drawCircle(thumb, 12, green);
    canvas.drawCircle(thumb, 4.5, Paint()..color = palette.onPrimary);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.at != at || old.origin != origin || old.palette != palette;
}
