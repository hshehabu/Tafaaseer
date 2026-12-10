import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// A soft segmented choice: the selected option is a raised segment in a pale track.
class SoftChoice<T> extends StatelessWidget {
  const SoftChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.trackColor,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  /// The track, when the default would match the surface it sits on. The
  /// selected option is then filled with the accent, so it still stands out.
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor ?? palette.controlSurface,
        borderRadius: BorderRadius.circular(AppPalette.controlRadius + 2),
      ),
      child: Row(
        // The same sides in both languages.
        textDirection: TextDirection.rtl,
        children: [
          for (final (value, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value != selected
                          ? Colors.transparent
                          : trackColor != null
                          ? palette.primary
                          : palette.brightness == Brightness.dark
                          ? palette.secondaryNeutral
                          : palette.canvas,
                      borderRadius: BorderRadius.circular(AppPalette.controlRadius),
                      boxShadow: [
                        if (value == selected)
                          const BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: value != selected
                            ? palette.muted
                            : trackColor != null
                            ? palette.onPrimary
                            : palette.primaryDark,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
