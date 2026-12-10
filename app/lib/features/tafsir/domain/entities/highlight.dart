import 'package:flutter/foundation.dart';

import 'tafsir_document.dart';

/// The marker pens. Stored by name; the theme gives each its shade, in this order.
enum HighlightColor { yellow, green, blue, pink, purple }

/// Words the reader marked in one paragraph of a tafsir: from [start] to [end]
/// in [TafsirParagraph.plain]. The [text] itself is kept too, so the mark finds
/// its words again if a later version of the tafsir moves them.
@immutable
class Highlight {
  const Highlight({
    required this.paragraph,
    required this.start,
    required this.text,
    this.color = HighlightColor.yellow,
  });

  final int paragraph;
  final int start;
  final String text;
  final HighlightColor color;

  int get end => start + text.length;

  static Highlight? tryParse(Object? json) => switch (json) {
    {'p': final int p, 's': final int s, 't': final String t}
        when p >= 0 && s >= 0 && t.replaceAll('_', '').isNotEmpty =>
      Highlight(
        paragraph: p,
        start: s,
        // Al-Mukhtasar once showed underscores around some words; its marks may still hold them.
        text: t.replaceAll('_', ''),
        color: HighlightColor.values.asNameMap()[json['c']] ?? HighlightColor.yellow,
      ),
    _ => null,
  };

  Map<String, Object> toJson() => {'p': paragraph, 's': start, 't': text, 'c': color.name};

  /// This mark where its words are in [paragraphs] now; null when they are gone.
  Highlight? placedIn(List<TafsirParagraph> paragraphs) {
    if (paragraph < paragraphs.length) {
      final plain = paragraphs[paragraph].plain;
      if (end <= plain.length && plain.startsWith(text, start)) return this;
    }
    for (final (i, p) in paragraphs.indexed) {
      final at = p.plain.indexOf(text);
      if (at >= 0) return Highlight(paragraph: i, start: at, text: text, color: color);
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is Highlight &&
      other.paragraph == paragraph &&
      other.start == start &&
      other.text == text &&
      other.color == color;

  @override
  int get hashCode => Object.hash(paragraph, start, text, color);
}

/// Selected words: a paragraph of the document and a range of its plain text.
typedef TextPick = ({int paragraph, int start, int end});

final _letter = RegExp(r'[\p{L}\p{M}\p{N}]', unicode: true);

/// [pick] grown to whole words, without the spaces around it; null when only spaces are left.
TextPick? _wholeWords(TextPick pick, String plain) {
  var (:paragraph, :start, :end) = pick;
  while (start < end && plain[start].trim().isEmpty) {
    start++;
  }
  while (end > start && plain[end - 1].trim().isEmpty) {
    end--;
  }
  if (start == end) return null;
  while (start > 0 && _letter.hasMatch(plain[start]) && _letter.hasMatch(plain[start - 1])) {
    start--;
  }
  while (end < plain.length && _letter.hasMatch(plain[end]) && _letter.hasMatch(plain[end - 1])) {
    end++;
  }
  return (paragraph: paragraph, start: start, end: end);
}

/// Marks [picks] with [color], or wipes them clean when it is null, as a pen
/// and an eraser would: a mark of the same colour that touches joins the new
/// one, and any other keeps only its words outside [picks].
List<Highlight> paintHighlights(
  List<Highlight> marks,
  List<TextPick> picks,
  List<TafsirParagraph> paragraphs,
  HighlightColor? color,
) {
  var all = marks;
  for (final raw in picks) {
    final plain = paragraphs[raw.paragraph].plain;
    final pick = _wholeWords(raw, plain);
    if (pick == null) continue;
    var (:paragraph, :start, :end) = pick;
    Highlight mark(int from, int to, HighlightColor color) =>
        Highlight(paragraph: paragraph, start: from, text: plain.substring(from, to), color: color);

    final next = <Highlight>[];
    for (final m in all) {
      if (m.paragraph != paragraph || m.start > pick.end || m.end < pick.start) {
        next.add(m);
      } else if (m.color == color) {
        if (m.start < start) start = m.start;
        if (m.end > end) end = m.end;
      } else {
        for (final (from, to) in [(m.start, pick.start), (pick.end, m.end)]) {
          if (from >= to) continue;
          final rest = _wholeWords((paragraph: paragraph, start: from, end: to), plain);
          if (rest != null) next.add(mark(rest.start, rest.end, m.color));
        }
      }
    }
    if (color != null) next.add(mark(start, end, color));
    all = next;
  }
  return all;
}

/// The marks that have words in [picks].
List<Highlight> highlightsIn(List<Highlight> marks, List<TextPick> picks) => [
  for (final m in marks)
    if (picks.any((p) => p.paragraph == m.paragraph && m.start < p.end && m.end > p.start)) m,
];
