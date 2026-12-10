import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../quran/domain/entities/surah.dart';

const _columns = 6;
const _cellHeight = 52.0;

/// The numbers of [surah]'s ayahs, open at [current]. Returns the one tapped.
Future<int?> showAyahPicker(BuildContext context, {required Surah surah, required int current}) =>
    showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _AyahPicker(surah: surah, current: current),
    );

class _AyahPicker extends StatefulWidget {
  const _AyahPicker({required this.surah, required this.current});

  final Surah surah;
  final int current;

  @override
  State<_AyahPicker> createState() => _AyahPickerState();
}

class _AyahPickerState extends State<_AyahPicker> {
  bool _placed = false;

  /// Opens with the current ayah's row in the middle, where there is room.
  void _place(ScrollController scroll) {
    if (_placed) return;
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      final position = scroll.position;
      final row = (widget.current - 1) ~/ _columns * _cellHeight;
      scroll.jumpTo((row - (position.viewportDimension - _cellHeight) / 2).clamp(0, position.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final count = widget.surah.ayahCount;
    final bottom = 16 + MediaQuery.paddingOf(context).bottom;
    final height = math.min((count / _columns).ceil() * _cellHeight + bottom, MediaQuery.sizeOf(context).height * 0.5);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
          child: Text(
            AppStrings.surahPrefix(AppStrings.surahName(widget.surah.id, widget.surah.nameAr)),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.title),
          ),
        ),
        Flexible(
          child: LayoutBuilder(
            builder: (context, box) {
              final size = math.min(1.0, height / box.maxHeight);
              // Pulling down with the list at its top takes the sheet down
              // with the finger; let go past halfway and it closes.
              return DraggableScrollableSheet(
                expand: false,
                initialChildSize: size,
                maxChildSize: size,
                minChildSize: 0,
                snap: true,
                builder: (context, scroll) {
                  _place(scroll);
                  return GridView.builder(
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _columns,
                      mainAxisExtent: _cellHeight,
                    ),
                    itemCount: count,
                    itemBuilder: (context, i) => _cell(palette, i + 1),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _cell(AppPalette palette, int number) {
    final selected = number == widget.current;
    return Semantics(
      button: true,
      selected: selected,
      label: AppStrings.ayahLabel(number),
      excludeSemantics: true,
      onTap: () => Navigator.of(context).pop(number),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: selected ? palette.primary : palette.controlSurface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.of(context).pop(number),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  AppStrings.n(number),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: selected ? palette.onPrimary : palette.title,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
