import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/features/notes/domain/note_body.dart';

void main() {
  const m = photoMarker;

  test('an old note: its photos follow the text, in the order added', () {
    expect(parseNote('first line\nsecond', ['a.jpg', 'b.jpg']), const [
      NoteText('first line\nsecond'),
      NotePhoto('a.jpg'),
      NotePhoto('b.jpg'),
      NoteText(''),
    ]);
  });

  test('photos placed inside the text stay where they were put, and round-trip', () {
    const stored = 'before\n${m}a.jpg\nafter\n\nmore';
    final blocks = parseNote(stored, ['a.jpg']);
    expect(blocks, const [NoteText('before'), NotePhoto('a.jpg'), NoteText('after\n\nmore')]);
    expect(serializeNote(blocks), stored);
  });

  test('a marker for a removed photo is dropped; an unplaced photo goes at the end', () {
    final blocks = parseNote('x\n${m}gone.jpg\ny', ['new.jpg']);
    expect(blocks, const [NoteText('x\ny'), NotePhoto('new.jpg'), NoteText('')]);
  });

  test('photos only: nothing is stored as text (the photo list keeps their order)', () {
    expect(serializeNote(const [NotePhoto('a.jpg'), NoteText('  ')]), '');
  });

  test('tidying merges texts and drops empty ones between photos', () {
    expect(normalizeNote(const [NoteText('a'), NoteText('b'), NotePhoto('p'), NoteText(''), NotePhoto('q')]), const [
      NoteText('a\nb'),
      NotePhoto('p'),
      NotePhoto('q'),
      NoteText(''),
    ]);
  });

  test('lists and search see only the writing', () {
    expect(notePlainText('one\n${m}a.jpg\n\n\n\ntwo'), 'one\n\ntwo');
    expect(notePlainText('plain'), 'plain');
    expect(notePlainText(null), '');
  });
}
