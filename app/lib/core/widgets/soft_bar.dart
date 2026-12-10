import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// A light pane of glass: what is behind shows through, blurred, under a thin
/// veil of the page's own colour. The floating bars are made of it, as in the
/// Khatmah app.
class SoftGlass extends StatelessWidget {
  const SoftGlass({super.key, required this.radius, required this.child, this.opacity = 0.72});

  final double radius;
  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = palette.brightness == Brightness.dark;
    final corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: (dark ? palette.secondaryNeutral : palette.canvas).withValues(alpha: opacity),
              borderRadius: corners,
              border: Border.all(color: palette.border.withValues(alpha: 0.45)),
            ),
            // Its own Material, so a button's ripple shows on the glass.
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

/// A soft floating capsule of actions at the bottom of the screen or a sheet,
/// under the thumb. The first button is on the right in every language, so
/// nothing changes place when the language does.
class SoftBar extends StatelessWidget {
  const SoftBar({super.key, required this.children, this.compact = false});

  /// [SoftBarButton]s.
  final List<Widget> children;

  /// Smaller, and more see-through: over text being read, as in the tafsir sheet.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Center(
        heightFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: SoftGlass(
            radius: compact ? 26 : 32,
            opacity: compact ? 0.5 : 0.72,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 2 : 3),
              child: _Compact(
                compact: compact,
                child: Row(textDirection: TextDirection.rtl, mainAxisSize: MainAxisSize.min, children: children),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tells the buttons inside a [SoftBar] whether it is the compact one.
class _Compact extends InheritedWidget {
  const _Compact({required this.compact, required super.child});

  final bool compact;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Compact>()?.compact ?? false;

  @override
  bool updateShouldNotify(_Compact old) => old.compact != compact;
}

/// An icon with one short word under it.
class SoftBarButton extends StatelessWidget {
  const SoftBarButton({super.key, required this.icon, required this.label, required this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Drawn in the app's green: there is something here (the ayah has a note).
  final bool active;

  /// The most room it takes; on a narrow phone the buttons share what there is.
  static const _width = 86.0;
  static const _compactWidth = 62.0;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final compact = _Compact.of(context);
    final color = onTap == null
        ? palette.muted.withValues(alpha: 0.45)
        : active
        ? palette.primary
        : palette.muted;
    return Flexible(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: SizedBox(
            width: compact ? _compactWidth : _width,
            height: compact ? 46 : 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: compact ? 18 : 22, color: color),
                SizedBox(height: compact ? 3 : 4),
                // Shrinks rather than cuts off, at any system font size.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: compact ? 10.5 : 12,
                        fontWeight: FontWeight.w500,
                        color: color,
                        height: 1.15,
                      ),
                    ),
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
