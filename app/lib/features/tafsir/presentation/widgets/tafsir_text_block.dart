import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;

import '../../../../core/arabic/arabic_text.dart';

/// A run of shown text and where it is in the paragraph's plain text.
class TextPiece {
  TextPiece(this.at, this.text, {required this.strip, required this.quran}) : sign = false, marksWith = null;

  /// One shown character that is not in the plain text: a Quran bracket, or
  /// the place of a button. A bracket is highlighted with the letter [marksWith].
  TextPiece.sign(this.at, {this.marksWith}) : sign = true, text = '', strip = false, quran = false;

  final int at;
  final String text;

  /// Shown without its tashkeel.
  final bool strip;
  final bool quran;
  final bool sign;
  final int? marksWith;

  /// Its place in the shown text.
  late final int _shownAt;
  late final int _shownLength = sign ? 1 : _shownOffset(text.length);

  int _shownOffset(int offset) => strip ? stripTashkeel(text.substring(0, offset)).length : offset;

  /// The other way round; tashkeel goes with the letter before it.
  int _plainOffset(int shown) {
    if (!strip) return shown;
    var seen = 0;
    for (var i = 0; i < text.length; i++) {
      if (stripTashkeel(text[i]).isEmpty) continue;
      if (seen++ == shown) return i;
    }
    return text.length;
  }

  String _part(int start, int end) =>
      text.substring((start - at).clamp(0, text.length), (end - at).clamp(0, text.length));
}

/// One text of a tafsir paragraph as it is on the screen. It translates
/// between the characters shown and the paragraph's plain text, which differ
/// when tashkeel or narrator chains are hidden.
class TafsirTextBlock {
  TafsirTextBlock(this.key);

  /// On the widget around the text.
  final GlobalKey key;
  final _pieces = <TextPiece>[];
  int _length = 0;

  void add(TextPiece piece) {
    piece._shownAt = _length;
    _pieces.add(piece);
    _length += piece._shownLength;
  }

  RenderParagraph? get _paragraph {
    RenderParagraph? found;
    void find(RenderObject node) {
      if (found != null) return;
      if (node is RenderParagraph) {
        found = node;
      } else {
        node.visitChildren(find);
      }
    }

    final root = key.currentContext?.findRenderObject();
    if (root != null) find(root);
    return found;
  }

  /// What is selected here, in the plain text.
  ({int start, int end})? get selected {
    // The exact source: SelectionListener miscounts right-to-left text around inline buttons.
    // ignore: invalid_use_of_visible_for_testing_member
    final ranges = (_paragraph?.selections ?? const []).where((s) => !s.isCollapsed);
    return ranges.isEmpty ? null : (start: _toPlain(ranges.first.start), end: _toPlain(ranges.last.end));
  }

  int _toPlain(int shown) {
    for (final p in _pieces) {
      if (shown <= p._shownAt) return p.at;
      if (shown < p._shownAt + p._shownLength) return p.at + p._plainOffset(shown - p._shownAt);
    }
    return _pieces.isEmpty ? 0 : _pieces.last.at + _pieces.last.text.length;
  }

  /// Where [start]..[end] of the plain text is in the shown text.
  TextRange? shownRange(int start, int end) {
    int? first;
    var last = 0;
    for (final p in _pieces) {
      final int from;
      final int to;
      if (p.sign) {
        final letter = p.marksWith;
        if (letter == null || letter < start || letter >= end) continue;
        (from, to) = (0, 1);
      } else {
        if (end <= p.at || start >= p.at + p.text.length) continue;
        from = p._shownOffset((start - p.at).clamp(0, p.text.length));
        to = p._shownOffset((end - p.at).clamp(0, p.text.length));
      }
      first ??= p._shownAt + from;
      last = p._shownAt + to;
    }
    return first == null ? null : TextRange(start: first, end: last);
  }

  /// [start]..[end] of the plain text as the reader sees it. Part of a Quran
  /// quote keeps the quote's brackets.
  String textOf(int start, int end) {
    final buffer = StringBuffer();
    for (final p in _pieces) {
      final part = p._part(start, end);
      if (part.isEmpty) continue;
      buffer.write(
        p.quran
            ? '﴿${part.trim()}﴾'
            : p.strip
            ? stripTashkeel(part)
            : part,
      );
    }
    return buffer.toString().trim();
  }
}

/// The highlights behind a text: one soft rounded stroke per line, like a marker pen.
class MarkerPainter extends CustomPainter {
  MarkerPainter({required this.block, required this.strokes, required this.fontSize});

  final TafsirTextBlock block;
  final List<(TextRange, Color)> strokes;
  final double fontSize;

  @override
  void paint(Canvas canvas, Size size) {
    final paragraph = block._paragraph;
    if (paragraph == null) return;
    for (final (range, color) in strokes) {
      final paint = Paint()..color = color;
      final lines = <Rect>[];
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
      )) {
        final rect = box.toRect();
        if (lines.isNotEmpty && (lines.last.center.dy - rect.center.dy).abs() < fontSize * 0.7) {
          lines.last = lines.last.expandToInclude(rect);
        } else {
          lines.add(rect);
        }
      }
      for (final line in lines) {
        final stroke = Rect.fromCenter(center: line.center, width: line.width + 6, height: fontSize * 1.6);
        canvas.drawRRect(RRect.fromRectAndRadius(stroke, const Radius.circular(7)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(MarkerPainter old) => true;
}
