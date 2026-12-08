import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../domain/entities/quarter_start.dart';
import '../providers/quran_providers.dart';
import 'open_ayah.dart';
import 'quarter_row.dart';

/// The 240 quarters under their 30 juz (D3), each with the ayah it starts
/// with, since that is how readers know a quarter. It opens at the quarter
/// being read; the strip of juz numbers on top jumps to any juz.
class JuzList extends ConsumerStatefulWidget {
  const JuzList({super.key, required this.onOpen});

  final OpenAyah onOpen;

  @override
  ConsumerState<JuzList> createState() => _JuzListState();
}

class _JuzListState extends ConsumerState<JuzList> {
  late final List<QuarterStart> _quarters = ref.read(quranRepositoryProvider).getQuarterStarts();
  late final int _juzCount = _quarters.length ~/ 8;
  late final int _current = _quarterOf(ref.read(lastPositionProvider));
  late final _juz = ValueNotifier(_current < 0 ? 1 : _quarters[_current].juz);
  ScrollController? _list;
  late double _rowHeight;
  late double _titleHeight;

  /// The quarter being read; -1 when nothing was read yet.
  int _quarterOf(AyahRef? at) => at == null
      ? -1
      : _quarters.lastIndexWhere((q) {
          final start = q.ayah.ref;
          return start.surah < at.surah || start.surah == at.surah && start.ayah <= at.ayah;
        });

  double get _juzHeight => _titleHeight + 8 * _rowHeight;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Every row has the same height, so any juz can be jumped to at once.
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(100) / 100);
    _rowHeight = 18 + 56 * scale;
    _titleHeight = 20 + 22 * scale;
    if (_list != null) return;
    final row = _current < 0 ? 0 : _current % 8;
    // The quarter being read, with the one before it still in view.
    final offset = row == 0 ? 0.0 : _titleHeight + (row - 1) * _rowHeight;
    _list = ScrollController(initialScrollOffset: (_juz.value - 1) * _juzHeight + offset)..addListener(_followScroll);
  }

  void _followScroll() {
    final position = _list!.position;
    _juz.value = position.extentAfter < 1
        ? _juzCount
        : ((position.pixels + _rowHeight) ~/ _juzHeight).clamp(0, _juzCount - 1) + 1;
  }

  @override
  void dispose() {
    _list?.dispose();
    _juz.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    // A title and its eight quarters for each juz.
    final count = _juzCount * 9;
    return Column(
      children: [
        _JuzStrip(
          count: _juzCount,
          selected: _juz,
          onSelected: (juz) => _list!.jumpTo(math.min((juz - 1) * _juzHeight, _list!.position.maxScrollExtent)),
        ),
        Expanded(
          child: ListView.builder(
            controller: _list,
            padding: const EdgeInsets.only(bottom: 28),
            itemCount: count,
            itemExtentBuilder: (i, _) => i >= count
                ? null
                : i % 9 == 0
                ? _titleHeight
                : _rowHeight,
            itemBuilder: (context, i) {
              if (i % 9 == 0) {
                return Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(22, 0, 22, 4),
                  child: Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: Text(
                      AppStrings.juz(i ~/ 9 + 1),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.primaryDark),
                    ),
                  ),
                );
              }
              final index = i - i ~/ 9 - 1;
              final quarter = _quarters[index];
              return QuarterRow(
                quarter: quarter,
                current: index == _current,
                onTap: () => widget.onOpen(quarter.ayah.ref, highlight: true),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The juz numbers, 1 to 30; the one in view is filled, and stays in sight.
class _JuzStrip extends StatefulWidget {
  const _JuzStrip({required this.count, required this.selected, required this.onSelected});

  final int count;
  final ValueNotifier<int> selected;
  final ValueChanged<int> onSelected;

  @override
  State<_JuzStrip> createState() => _JuzStripState();
}

class _JuzStripState extends State<_JuzStrip> {
  static const _width = 44.0;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.selected.addListener(_reveal);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(jump: true));
  }

  void _reveal({bool jump = false}) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final middle = (widget.selected.value - 0.5) * _width + 14 - position.viewportDimension / 2;
    final offset = middle.clamp(0.0, position.maxScrollExtent);
    if (jump) {
      _scroll.jumpTo(offset);
    } else {
      _scroll.animateTo(offset, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    widget.selected.removeListener(_reveal);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SizedBox(
      height: 52,
      child: ValueListenableBuilder(
        valueListenable: widget.selected,
        builder: (context, selected, _) => ListView.builder(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemExtent: _width,
          itemCount: widget.count,
          itemBuilder: (context, i) {
            final on = i + 1 == selected;
            void select() => widget.onSelected(i + 1);
            return Semantics(
              button: true,
              selected: on,
              label: AppStrings.juz(i + 1),
              onTap: select,
              excludeSemantics: true,
              child: InkResponse(
                onTap: select,
                radius: 22,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.primary.withValues(alpha: on ? 1 : 0),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        AppStrings.n(i + 1),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                          color: on ? palette.onPrimary : palette.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
