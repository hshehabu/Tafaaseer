/// A note is text with photos placed inside it: a paragraph, a photo of a
/// handwritten page, more text, and so on.
///
/// It is stored as plain text (notes.v1), where a photo sits on a line of its
/// own as [photoMarker] followed by its file name. The marker never appears in
/// what the reader types, so text and photo lines can't be confused. Notes
/// written before photos moved inside the note have no marker lines; their
/// photos follow the text, in the order they were added.
library;

/// U+FFFC OBJECT REPLACEMENT CHARACTER: the standard stand-in for an embedded object.
const photoMarker = '￼';

sealed class NoteBlock {
  const NoteBlock();
}

final class NoteText extends NoteBlock {
  const NoteText(this.text);
  final String text;

  @override
  bool operator ==(Object other) => other is NoteText && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'NoteText(${text.length})';
}

final class NotePhoto extends NoteBlock {
  const NotePhoto(this.name);
  final String name;

  @override
  bool operator ==(Object other) => other is NotePhoto && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'NotePhoto($name)';
}

/// The note's blocks, in order. Only [photos] (the files that exist) appear:
/// a marker for a removed photo is dropped, and a photo with no marker goes
/// at the end. Always ends with a text block, so there is somewhere to type
/// after the last photo.
List<NoteBlock> parseNote(String? stored, List<String> photos) {
  final blocks = <NoteBlock>[];
  final placed = <String>{};
  final pending = <String>[];
  void flushText() {
    if (pending.isEmpty) return;
    blocks.add(NoteText(pending.join('\n')));
    pending.clear();
  }

  for (final line in (stored ?? '').split('\n')) {
    if (line.startsWith(photoMarker)) {
      final name = line.substring(photoMarker.length).trim();
      if (photos.contains(name) && placed.add(name)) {
        flushText();
        blocks.add(NotePhoto(name));
      }
      continue;
    }
    pending.add(line);
  }
  flushText();
  for (final name in photos) {
    if (placed.add(name)) blocks.add(NotePhoto(name));
  }
  return normalizeNote(blocks);
}

/// Tidies [blocks] after any change: neighbouring texts become one, empty
/// texts between photos go, and the note ends with a text block. [keep] is a
/// block that stays even if empty (the one being typed in).
List<NoteBlock> normalizeNote(List<NoteBlock> blocks, {NoteBlock? keep}) {
  final out = <NoteBlock>[];
  for (final b in blocks) {
    if (b is NoteText && out.isNotEmpty && out.last is NoteText) {
      final prev = out.removeLast() as NoteText;
      out.add(
        prev.text.isEmpty
            ? b
            : b.text.isEmpty
            ? prev
            : NoteText('${prev.text}\n${b.text}'),
      );
    } else {
      out.add(b);
    }
  }
  final tidy = <NoteBlock>[
    for (var i = 0; i < out.length; i++)
      if (!(out[i] is NoteText && (out[i] as NoteText).text.isEmpty && i != out.length - 1 && !identical(out[i], keep)))
        out[i],
  ];
  if (tidy.isEmpty || tidy.last is! NoteText) tidy.add(const NoteText(''));
  return tidy;
}

/// The text to store for [blocks]: empty when there is no writing at all
/// (a note of photos only keeps their order in the photo list instead).
String serializeNote(List<NoteBlock> blocks) {
  final hasWriting = blocks.any((b) => b is NoteText && b.text.trim().isNotEmpty);
  if (!hasWriting) return '';
  final lines = [
    for (final b in blocks)
      switch (b) {
        NoteText(:final text) => text,
        NotePhoto(:final name) => '$photoMarker$name',
      },
  ];
  return lines.join('\n').trimRight();
}

/// The note's writing alone, for lists and search: no photo lines.
String notePlainText(String? stored) {
  if (stored == null || !stored.contains(photoMarker)) return stored?.trim() ?? '';
  return stored
      .split('\n')
      .where((l) => !l.startsWith(photoMarker))
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
