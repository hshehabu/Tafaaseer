import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../config/app_config.dart';

/// Mushaf text in the KFGQPC Hafs font. Shows the string exactly as given:
/// no normalisation, no rewriting of marks (see docs/v1-scope.md).
class QuranText extends StatelessWidget {
  const QuranText(
    this.text, {
    super.key,
    required this.fontSize,
    this.color,
    this.textAlign = TextAlign.start,
    this.maxLines,
  });

  final String text;
  final double fontSize;
  final Color? color;
  final TextAlign textAlign;
  final int? maxLines;

  static TextStyle style({required double fontSize, Color? color}) => TextStyle(
    fontFamily: QuranFontConfig.family,
    fontFamilyFallback: QuranFontConfig.fallback,
    fontSize: fontSize,
    height: 2.1,
    color: color,
  );

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: textAlign,
    textDirection: TextDirection.rtl,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: style(fontSize: fontSize, color: color),
  );
}

/// An ayah on its own that looks like the mushaf page: the same ink, words as
/// close together, and letters as narrow as on an ordinary line of it.
class MushafText extends StatelessWidget {
  const MushafText(this.text, {super.key, required this.fontSize, required this.color});

  final String text;
  final double fontSize;
  final Color color;

  static const _narrow = 0.95;
  static const _gap = 0.16;

  /// Thin upright strokes get a hair more ink, which keeps them clear when narrowed.
  static List<Shadow> ink(double fontSize, Color color) => [
    for (final side in const [-1, 1]) Shadow(color: color, offset: Offset(side * fontSize * 0.007, 0)),
  ];

  /// The font's own space, per font pixel.
  static final double _space = () {
    double width(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: QuranText.style(fontSize: 100)),
        textDirection: TextDirection.rtl,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return (width('د د') - 2 * width('د')) / 100;
  }();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Laid out wider than the space there is, then drawn narrower to fill it.
    builder: (context, box) => OverflowBox(
      minWidth: box.maxWidth / _narrow,
      maxWidth: box.maxWidth / _narrow,
      fit: OverflowBoxFit.deferToChild,
      child: Transform.scale(
        scaleX: _narrow,
        child: Text(
          text,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: QuranText.style(
            fontSize: fontSize,
            color: color,
          ).copyWith(wordSpacing: (_gap / _narrow - _space) * fontSize, shadows: ink(fontSize, color)),
        ),
      ),
    ),
  );
}
