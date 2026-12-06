import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../domain/entities/highlight.dart';
import '../../domain/entities/tafsir_document.dart';
import 'tafsir_text_block.dart';

/// Reading options that change how a paragraph is drawn.
@immutable
class TafsirTextOptions {
  const TafsirTextOptions({
    required this.fontSize,
    required this.lineHeight,
    required this.showTashkeel,
    required this.hideIsnad,
  });

  final double fontSize;
  final double lineHeight;
  final bool showTashkeel;
  final bool hideIsnad;
}

/// The paragraphs on screen, asked for what is selected in them. (Flutter's own
/// selected text has no line breaks, and doesn't say where it comes from.)
class TafsirSelection {
  final _paragraphs = <_TafsirParagraphViewState>{};

  List<TextPick> get picks =>
      [for (final p in _paragraphs) ?p._selected]..sort((a, b) => a.paragraph.compareTo(b.paragraph));

  /// [picks] as the reader sees them, with the reading settings applied.
  String textOf(List<TextPick> picks) => [
    for (final pick in picks)
      for (final p in _paragraphs)
        if (p.widget.index == pick.paragraph) p._textOf(pick.start, pick.end),
  ].where((t) => t.isNotEmpty).join('\n');
}

/// One paragraph of a tafsir entry, with the reader's highlights. It remembers
/// which collapsed narrator chains the reader opened.
class TafsirParagraphView extends StatefulWidget {
  const TafsirParagraphView({
    super.key,
    required this.paragraph,
    required this.options,
    this.index = 0,
    this.selection,
    this.highlights = const [],
    this.onHighlightTap,
  });

  final TafsirParagraph paragraph;
  final TafsirTextOptions options;

  /// Its place in the document.
  final int index;
  final TafsirSelection? selection;

  /// The highlights in this paragraph.
  final List<Highlight> highlights;
  final void Function(Highlight highlight, Offset position)? onHighlightTap;

  @override
  State<TafsirParagraphView> createState() => _TafsirParagraphViewState();
}

class _TafsirParagraphViewState extends State<TafsirParagraphView> {
  final _openedIsnads = <int>{};

  /// The texts this paragraph is drawn as (a poem line has two), made again with every build.
  var _blocks = <TafsirTextBlock>[];
  final _keys = <GlobalKey>[];
  final _taps = <Highlight, TapGestureRecognizer>{};

  @override
  void initState() {
    super.initState();
    widget.selection?._paragraphs.add(this);
  }

  @override
  void didUpdateWidget(TafsirParagraphView old) {
    super.didUpdateWidget(old);
    _taps.removeWhere((highlight, tap) {
      if (widget.highlights.contains(highlight)) return false;
      tap.dispose();
      return true;
    });
  }

  @override
  void dispose() {
    widget.selection?._paragraphs.remove(this);
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  TextPick? get _selected {
    final parts = [for (final b in _blocks) ?b.selected];
    if (parts.isEmpty || parts.last.end <= parts.first.start) return null;
    return (paragraph: widget.index, start: parts.first.start, end: parts.last.end);
  }

  String _textOf(int start, int end) =>
      [for (final b in _blocks) b.textOf(start, end)].where((t) => t.isNotEmpty).join('\n');

  TafsirTextBlock _newBlock() {
    if (_keys.length == _blocks.length) _keys.add(GlobalKey());
    final block = TafsirTextBlock(_keys[_blocks.length]);
    _blocks.add(block);
    return block;
  }

  /// [text], which starts at [at] in the paragraph's plain text, cut where
  /// highlights begin and end so that each can be tapped.
  List<TextSpan> _cut(TafsirTextBlock block, int at, String text, {TextStyle? style, bool quran = false}) {
    // Quran quotes always keep their diacritics.
    final strip = !quran && !widget.options.showTashkeel;
    block.add(TextPiece(at, text, strip: strip, quran: quran));
    final end = at + text.length;
    final cuts = {
      at,
      end,
      for (final h in widget.highlights) ...[
        if (h.start > at && h.start < end) h.start,
        if (h.end > at && h.end < end) h.end,
      ],
    }.toList()..sort();
    return [
      for (var i = 0; i + 1 < cuts.length; i++)
        TextSpan(
          text: strip
              ? stripTashkeel(text.substring(cuts[i] - at, cuts[i + 1] - at))
              : text.substring(cuts[i] - at, cuts[i + 1] - at),
          style: style,
          recognizer: _tapAt(cuts[i]),
        ),
    ];
  }

  GestureRecognizer? _tapAt(int at) {
    for (final h in widget.highlights) {
      if (h.start <= at && at < h.end) {
        return _taps.putIfAbsent(
          h,
          () => TapGestureRecognizer()..onTapUp = (d) => widget.onHighlightTap?.call(h, d.globalPosition),
        );
      }
    }
    return null;
  }

  Widget _buildText(TafsirTextBlock block, List<InlineSpan> spans, TextStyle style, {TextAlign? textAlign}) =>
      CustomPaint(
        key: block.key,
        painter: widget.highlights.isEmpty
            ? null
            : MarkerPainter(
                block: block,
                strokes: [
                  for (final h in widget.highlights)
                    if (block.shownRange(h.start, h.end) case final range?)
                      (range, AppPalette.of(context).markers[h.color.index]),
                ],
                fontSize: MediaQuery.textScalerOf(context).scale(style.fontSize!),
              ),
        child: Text.rich(
          TextSpan(children: spans),
          style: style,
          textAlign: textAlign,
        ),
      );

  Widget _buildSpans(TextStyle base, TextStyle style) {
    final block = _newBlock();
    return _buildText(block, _spans(block, base), style, textAlign: TextAlign.start);
  }

  Widget _buildPlain(int at, String text, TextStyle style, {TextAlign? textAlign}) {
    final block = _newBlock();
    return _buildText(block, _cut(block, at, text), style, textAlign: textAlign);
  }

  List<Widget> _buildHemistichs(TextStyle style) {
    final lines = <Widget>[];
    var at = 0;
    for (final half in widget.paragraph.hemistichs) {
      lines.add(_buildPlain(at, half, style, textAlign: TextAlign.center));
      at += half.length + 1; // the line break between them in the plain text
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final o = widget.options;
    final base = theme.textTheme.bodyLarge!.copyWith(
      fontFamily: UiFonts.reading,
      fontWeight: UiFonts.readingWeight,
      fontSize: o.fontSize,
      height: o.lineHeight,
      // The darkest text colour: tafsir is long reading and needs full contrast.
      color: AppPalette.of(context).title,
    );
    final p = widget.paragraph;
    _blocks = [];

    return switch (p.kind) {
      ParagraphKind.divider => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Divider(indent: 64, endIndent: 64, color: colors.outlineVariant),
      ),
      ParagraphKind.heading => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: _buildSpans(
          base,
          base.copyWith(
            fontFamily: UiFonts.classical,
            fontWeight: FontWeight.w700,
            fontSize: o.fontSize * 1.1,
            color: colors.primary,
          ),
        ),
      ),
      ParagraphKind.poem => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: _buildHemistichs(base.copyWith(fontStyle: FontStyle.italic))),
      ),
      ParagraphKind.editorNote => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppPalette.controlRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectionContainer.disabled(
              child: Text(AppStrings.editorNote, style: theme.textTheme.labelMedium?.copyWith(color: colors.primary)),
            ),
            const SizedBox(height: 4),
            _buildPlain(0, p.plain, base.copyWith(fontSize: o.fontSize * 0.9, color: colors.onSurfaceVariant)),
          ],
        ),
      ),
      ParagraphKind.paragraph => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: _buildSpans(base, base),
      ),
    };
  }

  List<InlineSpan> _spans(TafsirTextBlock block, TextStyle base) {
    final colors = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];
    var at = 0;
    for (var i = 0; i < widget.paragraph.spans.length; i++) {
      final s = widget.paragraph.spans[i];
      switch (s.kind) {
        case SpanKind.text:
          spans.addAll(_cut(block, at, s.text));
        case SpanKind.quran:
          // Quran quotes keep their diacritics and are set apart by colour and ﴿ ﴾.
          // The brackets come from the KFGQPC Hafs font, which draws them as in
          // the mushaf (Noto Naskh draws them like "·{").
          const bracket = TextStyle(
            fontFamily: QuranFontConfig.family,
            fontFamilyFallback: QuranFontConfig.fallback,
            fontWeight: FontWeight.w400,
          );
          block.add(TextPiece.sign(at, marksWith: at));
          final words = _cut(block, at, s.text, quran: true);
          block.add(TextPiece.sign(at + s.text.length, marksWith: at + s.text.length - 1));
          spans.add(
            TextSpan(
              style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
              children: [
                const TextSpan(text: '﴿', style: bracket),
                ...words,
                const TextSpan(text: '﴾', style: bracket),
              ],
            ),
          );
        case SpanKind.reference:
          spans.addAll(
            _cut(
              block,
              at,
              s.text,
              style: TextStyle(fontSize: base.fontSize! * 0.8, color: colors.onSurfaceVariant),
            ),
          );
        case SpanKind.isnad:
          if (widget.options.hideIsnad && !_openedIsnads.contains(i)) {
            block.add(TextPiece.sign(at));
            spans.add(
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                // A button, not words of the tafsir: never part of a selection.
                child: SelectionContainer.disabled(
                  child: _InlineChip(label: AppStrings.isnad, onTap: () => setState(() => _openedIsnads.add(i))),
                ),
              ),
            );
          } else {
            spans.addAll(_cut(block, at, s.text, style: TextStyle(color: colors.onSurfaceVariant)));
          }
        case SpanKind.note:
          block.add(TextPiece.sign(at));
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.top,
              child: _NoteMarker(note: widget.options.showTashkeel ? s.text : stripTashkeel(s.text)),
            ),
          );
      }
      if (s.kind != SpanKind.note) at += s.text.length;
    }
    return spans;
  }
}

class _InlineChip extends StatelessWidget {
  const _InlineChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            border: Border.all(color: colors.outline),
            borderRadius: BorderRadius.circular(AppPalette.radius),
          ),
          child: Text(
            '$label …',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.onSecondaryContainer),
          ),
        ),
      ),
    );
  }
}

/// A small superscript marker; tapping it shows the editor's footnote (C2).
class _NoteMarker extends StatelessWidget {
  const _NoteMarker({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: AppStrings.footnote,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(AppStrings.footnote),
            content: SingleChildScrollView(child: Text(note, textDirection: TextDirection.rtl)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Icon(Icons.info_outline, size: 14, color: colors.tertiary),
        ),
      ),
    );
  }
}
