import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/quran_text.dart';
import '../../domain/entities/quarter_start.dart';

/// A quarter: how far into its hizb it is, its first words, and where that is.
class QuarterRow extends StatelessWidget {
  const QuarterRow({super.key, required this.quarter, required this.current, required this.onTap});

  final QuarterStart quarter;

  /// The quarter being read: marked so it is easy to find.
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final ayah = quarter.ayah;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      child: Material(
        color: current ? palette.secondaryNeutral : Colors.transparent,
        borderRadius: BorderRadius.circular(AppPalette.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                _HizbMark(quarter: quarter, current: current),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Without the ۞, which every quarter would start with.
                      Text(
                        withoutAyahNumber(ayah.text).replaceFirst(RegExp(r'^۞\s*'), ''),
                        textDirection: TextDirection.rtl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: QuranText.style(fontSize: 19, color: palette.title).copyWith(height: 1.75),
                      ),
                      Text(
                        AppStrings.joinFacts([
                          '${AppStrings.surahName(ayah.surah, quarter.surahName)} ${AppStrings.n(ayah.number)}',
                          AppStrings.pageShort(ayah.page),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, height: 1.3, color: palette.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The hizb's number where it starts, then a circle filled by a quarter, a half and three quarters.
class _HizbMark extends StatelessWidget {
  const _HizbMark({required this.quarter, required this.current});

  final QuarterStart quarter;
  final bool current;

  static const _parts = ['', ' ¼', ' ½', ' ¾'];

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final start = quarter.inHizb == 0;
    return Semantics(
      label: '${AppStrings.hizb(quarter.hizb)}${_parts[quarter.inHizb]}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 36,
        child: CustomPaint(
          painter: _HizbPainter(
            part: quarter.inHizb / 4,
            back: !current
                ? palette.secondaryNeutral
                : start
                ? palette.primary
                : palette.canvas,
            fill: palette.primary.withValues(alpha: current ? 1 : 0.55),
          ),
          child: start
              ? Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      AppStrings.n(quarter.hizb),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: current ? palette.onPrimary : palette.primaryDark,
                      ),
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _HizbPainter extends CustomPainter {
  _HizbPainter({required this.part, required this.back, required this.fill});

  final double part;
  final Color back;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    // The parts are a little smaller than a hizb's number, so the hizbs stand out.
    final radius = size.width / 2 - (part == 0 ? 0 : 4);
    canvas.drawCircle(centre, radius, Paint()..color = back);
    if (part > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -math.pi / 2,
        2 * math.pi * part,
        true,
        Paint()..color = fill,
      );
    }
  }

  @override
  bool shouldRepaint(_HizbPainter old) => old.part != part || old.back != back || old.fill != fill;
}
