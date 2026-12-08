import 'package:flutter/material.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../domain/entities/quran_search.dart';

/// The mushaf text of a search hit with its matched words in [color]. When the
/// match is more than [room] words into the ayah, the text starts [before]
/// words ahead of it, so the match is always in sight.
TextSpan markedAyahText(AyahHit hit, Color color, {int room = 9, int before = 4}) {
  final tokens = hit.ayah.text.split(RegExp(r'\s+'));
  // Positions count words only: not the ayah number, nor a ۞ on its own.
  final wordOf = <int?>[];
  var count = 0;
  for (final t in tokens) {
    final letters = foldAyahText(t);
    wordOf.add(letters.isEmpty || int.tryParse(letters) != null ? null : count++);
  }
  if (count != hit.wordCount || hit.words.isEmpty) return TextSpan(text: hit.ayah.text);
  final first = wordOf.indexWhere(hit.words.contains);
  final from = first > room ? first - before : 0;
  final mark = TextStyle(color: color);
  return TextSpan(
    children: [
      if (from > 0) const TextSpan(text: '… '),
      for (var i = from; i < tokens.length; i++) ...[
        if (i > from)
          TextSpan(
            // The ayah number stays on the line of the last word.
            text: wordOf[i] == null && i == tokens.length - 1 ? ' ' : ' ',
            style: hit.words.contains(wordOf[i]) && hit.words.contains(wordOf[i - 1]) ? mark : null,
          ),
        TextSpan(text: tokens[i], style: hit.words.contains(wordOf[i]) ? mark : null),
      ],
    ],
  );
}
