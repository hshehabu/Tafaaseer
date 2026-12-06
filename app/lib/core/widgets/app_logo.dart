import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

/// The app's logo, "mushaf and rosette": two soft white pages on the app's
/// green, with the end-of-ayah rosette above them in sand. A sibling of the
/// Khatmah app's soft mushaf (which has a bookmark where this has the rosette).
///
/// Drawn rather than loaded, so it is sharp at any size and adds nothing to
/// the app. The launcher icons are generated from the same shapes
/// (tool/app_icon/generate_app_icon_test.dart), so app and icon always match.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppStrings.appName,
    image: true,
    child: CustomPaint(size: Size.square(size), painter: const AppLogoPainter()),
  );
}

class AppLogoPainter extends CustomPainter {
  const AppLogoPainter({this.tile = true, this.cornerRadius = 0.24, this.backgroundOnly = false, this.mono});

  /// Draw the green background; [cornerRadius] is a fraction of the side,
  /// 0 for a full square (a file the system masks itself).
  final bool tile;
  final double cornerRadius;

  /// Only the green background (the adaptive icon's back layer).
  final bool backgroundOnly;

  /// One colour for every shape (the themed icon); null for the real colours.
  final Color? mono;

  static const green = Color(0xFF5B8171);
  static const greenDark = Color(0xFF2E4B3E);
  static const sand = Color(0xFFE9DDBE);

  /// 160°, light at the top: the same tile as the Khatmah icon.
  static const gradient = LinearGradient(
    begin: Alignment(-0.36, -1),
    end: Alignment(0.36, 1),
    colors: [green, greenDark],
  );

  /// The drawing spans y 16.8 to 75 on its 100 × 100 grid; this moves it to the middle.
  static const shiftY = 4.1;

  /// The pages and the rosette on a 100 × 100 grid, before [shiftY].
  /// (path, colour, opacity). Shared with the icon generator.
  static List<(Path, Color, double)> shapes() => [
    (
      Path()
        ..moveTo(50, 44)
        ..cubicTo(42, 39, 31, 39, 24, 42)
        ..lineTo(24, 73)
        ..cubicTo(31, 70, 42, 70, 50, 75)
        ..close(),
      Colors.white,
      1,
    ),
    (
      Path()
        ..moveTo(50, 44)
        ..cubicTo(58, 39, 69, 39, 76, 42)
        ..lineTo(76, 73)
        ..cubicTo(69, 70, 58, 70, 50, 75)
        ..close(),
      Colors.white,
      0.82,
    ),
    (rosette(50, 26, 6.5), sand, 1),
  ];

  /// An eight-pointed star of two rounded squares, half a side [s], at (cx, cy).
  static Path rosette(double cx, double cy, double s) {
    final square = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 2 * s, height: 2 * s),
      Radius.circular(s * 0.22),
    );
    final turned = Path()..addRRect(square);
    final m = Matrix4.rotationZ(math.pi / 4).storage;
    return Path.combine(PathOperation.union, Path()..addRRect(square), turned.transform(m)).shift(Offset(cx, cy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (tile || backgroundOnly) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(size.shortestSide * cornerRadius)),
        Paint()..shader = gradient.createShader(rect),
      );
    }
    if (backgroundOnly) return;
    canvas
      ..save()
      ..scale(size.width / 100, size.height / 100)
      ..translate(0, shiftY);
    for (final (path, color, opacity) in shapes()) {
      canvas.drawPath(
        path,
        Paint()
          ..isAntiAlias = true
          ..color = (mono ?? color).withValues(alpha: opacity),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AppLogoPainter old) =>
      old.tile != tile || old.cornerRadius != cornerRadius || old.backgroundOnly != backgroundOnly || old.mono != mono;
}
