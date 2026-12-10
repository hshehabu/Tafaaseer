import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

/// The app's logo, "the lamp": a hanging lamp, alight, on deep blue. Light on
/// the meaning, from the lamp of an-Nur 35. The blue keeps it apart from the
/// Khatmah app's green mushaf.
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

  /// Draw the blue background; [cornerRadius] is a fraction of the side,
  /// 0 for a full square (a file the system masks itself).
  final bool tile;
  final double cornerRadius;

  /// Only the blue background (the adaptive icon's back layer).
  final bool backgroundOnly;

  /// One colour for every shape (the themed icon); null for the real colours.
  final Color? mono;

  static const blue = Color(0xFF2F4858);
  static const blueDark = Color(0xFF172631);
  static const sand = Color(0xFFF0DDAF);
  static const flame = Color(0xFFC88A3D);
  static const glow = Color(0x80F3D795);

  /// 160°, light at the top: the same light as on the Khatmah icon.
  static const gradient = LinearGradient(
    begin: Alignment(-0.36, -1),
    end: Alignment(0.36, 1),
    colors: [blue, blueDark],
  );

  /// The drawing spans y 15.3 to 81.5 on its 100 × 100 grid; this moves it to the middle.
  static const shiftY = 1.6;

  /// The glow around the flame.
  static const glowCenter = Offset(50, 54);
  static const glowRadius = 38.0;

  static Path _lamp() => Path()
    ..addRRect(RRect.fromLTRBR(48.3, 15.3, 51.7, 30.7, const Radius.circular(1.7)))
    ..moveTo(41, 36)
    ..cubicTo(41, 31, 45, 28.5, 50, 28.5)
    ..cubicTo(55, 28.5, 59, 31, 59, 36)
    ..close()
    ..moveTo(37, 39)
    ..lineTo(63, 39)
    ..lineTo(69, 55)
    ..cubicTo(69, 66, 61, 74, 50, 74)
    ..cubicTo(39, 74, 31, 66, 31, 55)
    ..close()
    ..addRRect(RRect.fromLTRBR(40, 77.5, 60, 81.5, const Radius.circular(2)));

  static Path _flame() => Path()
    ..moveTo(50, 45)
    ..cubicTo(55, 51, 57.5, 54.5, 57.5, 58.5)
    ..arcToPoint(const Offset(42.5, 58.5), radius: const Radius.circular(7.5))
    ..cubicTo(42.5, 54.5, 45, 51, 50, 45)
    ..close();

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
    if (mono case final color?) {
      // In one colour the flame is an opening in the lamp.
      canvas.drawPath(Path.combine(PathOperation.difference, _lamp(), _flame()), Paint()..color = color);
    } else {
      final light = Rect.fromCircle(center: glowCenter, radius: glowRadius);
      canvas
        ..drawOval(
          light,
          Paint()..shader = RadialGradient(colors: [glow, glow.withValues(alpha: 0)]).createShader(light),
        )
        ..drawPath(_lamp(), Paint()..color = sand)
        ..drawPath(_flame(), Paint()..color = flame);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AppLogoPainter old) =>
      old.tile != tile || old.cornerRadius != cornerRadius || old.backgroundOnly != backgroundOnly || old.mono != mono;
}
