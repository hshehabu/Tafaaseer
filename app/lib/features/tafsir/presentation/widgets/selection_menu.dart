import 'package:flutter/material.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_bar.dart';
import '../../domain/entities/highlight.dart';

/// What can be done with selected or highlighted words: a small pane of glass
/// just above them (below when there is no room). "Highlight" turns it into the
/// marker colours, in the same place; a tapped highlight opens on them.
class SelectionMenu extends StatefulWidget {
  const SelectionMenu({
    super.key,
    required this.above,
    required this.below,
    required this.highlighted,
    required this.color,
    required this.onHighlight,
    required this.onNote,
    required this.onCopy,
    this.colorsOnly = false,
  });

  /// Where the words start and end on the screen.
  final Offset above;
  final Offset below;

  /// Some of the words are highlighted already: that can be removed.
  final bool highlighted;

  /// The one colour they are highlighted in.
  final HighlightColor? color;

  /// The colour chosen, or null to remove the highlight.
  final ValueChanged<HighlightColor?> onHighlight;
  final VoidCallback onNote;
  final VoidCallback onCopy;

  /// A highlight was tapped: only its colour, or removing it.
  final bool colorsOnly;

  @override
  State<SelectionMenu> createState() => _SelectionMenuState();
}

class _SelectionMenuState extends State<SelectionMenu> {
  late bool _choosing = widget.colorsOnly;

  @override
  Widget build(BuildContext context) {
    final corner = Offset(12, MediaQuery.paddingOf(context).top + 8);
    return Padding(
      padding: EdgeInsets.fromLTRB(corner.dx, corner.dy, corner.dx, 8),
      child: CustomSingleChildLayout(
        delegate: TextSelectionToolbarLayoutDelegate(
          anchorAbove: widget.above - corner - const Offset(0, 10),
          anchorBelow: widget.below - corner + const Offset(0, 26),
        ),
        child: TweenAnimationBuilder(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          builder: (context, shown, child) => Opacity(
            opacity: shown,
            child: Transform.scale(scale: 0.94 + 0.06 * shown, child: child),
          ),
          child: SoftGlass(
            radius: 30,
            opacity: 0.92,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // One size for both, so the glass stays still while its content changes.
              child: SizedBox(
                width: 264,
                height: 56,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: const Interval(0.3, 1, curve: Curves.easeOut),
                  switchOutCurve: const Interval(0.5, 1, curve: Curves.easeIn),
                  child: _choosing ? _buildColors(context) : _buildActions(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Both rows keep the same sides in both languages, as in the sheet's bar.

  Widget _buildActions() => Row(
    key: const ValueKey('actions'),
    textDirection: TextDirection.rtl,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      SoftBarButton(
        icon: Icons.border_color_outlined,
        label: AppStrings.highlight,
        onTap: () => setState(() => _choosing = true),
      ),
      SoftBarButton(icon: Icons.note_add_outlined, label: AppStrings.addToNotes, onTap: widget.onNote),
      SoftBarButton(icon: Icons.content_copy_outlined, label: AppStrings.copy, onTap: widget.onCopy),
    ],
  );

  Widget _buildColors(BuildContext context) {
    final palette = AppPalette.of(context);
    Widget choice(String label, VoidCallback onTap, Widget child, {bool selected = false}) => Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox(height: 56, child: Center(child: child)),
        ),
      ),
    );
    return Row(
      key: const ValueKey('colors'),
      textDirection: TextDirection.rtl,
      children: [
        for (final color in HighlightColor.values)
          choice(
            AppStrings.markerColor(color.index),
            () => widget.onHighlight(color),
            selected: color == widget.color,
            // The dots grow in one after another.
            TweenAnimationBuilder(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 260 + 35 * color.index),
              curve: const Interval(0.2, 1, curve: Curves.easeOutBack),
              builder: (context, scale, dot) => Transform.scale(scale: scale, child: dot),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.markers[color.index],
                  border: Border.all(
                    color: color == widget.color ? palette.primary : palette.title.withValues(alpha: 0.14),
                    width: color == widget.color ? 2 : 1,
                  ),
                ),
                child: color == widget.color ? Icon(Icons.check_rounded, size: 16, color: palette.primary) : null,
              ),
            ),
          ),
        if (widget.highlighted)
          choice(
            AppStrings.removeHighlight,
            () => widget.onHighlight(null),
            Icon(Icons.format_color_reset_outlined, size: 22, color: palette.muted),
          ),
      ],
    );
  }
}
