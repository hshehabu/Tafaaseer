import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/app/theme/app_theme.dart';
import 'package:tafaseer/core/domain/ayah_ref.dart';
import 'package:tafaseer/core/storage/preferences_provider.dart';
import 'package:tafaseer/features/tafsir/domain/entities/highlight.dart';
import 'package:tafaseer/features/tafsir/domain/entities/tafsir_document.dart';
import 'package:tafaseer/features/tafsir/domain/entities/tafsir_entry.dart';
import 'package:tafaseer/features/tafsir/domain/entities/tafsir_source.dart';
import 'package:tafaseer/features/tafsir/presentation/providers/highlights_providers.dart';
import 'package:tafaseer/features/tafsir/presentation/widgets/tafsir_paragraph_view.dart';

import '../helpers/test_preferences.dart';

Offset centerOf(WidgetTester tester, String words) {
  final match = find.textRange.ofSubstring(words).evaluate().single;
  final paragraph = match.renderObject;
  final box = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: match.textRange.start, extentOffset: match.textRange.end),
  );
  return paragraph.localToGlobal(box.first.toRect().center);
}

void main() {
  const paragraph = TafsirParagraph(ParagraphKind.paragraph, [
    TafsirSpan(SpanKind.isnad, 'حدثنا بشر، '),
    TafsirSpan(SpanKind.text, 'عَنْ قَتَادَةَ في قوله: '),
    TafsirSpan(SpanKind.note, 'حاشية'),
    TafsirSpan(SpanKind.quran, 'مَعَ الْعُسْرِ يُسْرًا'),
    TafsirSpan(SpanKind.text, ' قال: كذا.'),
  ]);
  final plain = paragraph.plain;

  test('a highlight grows to whole words, joins its neighbour and finds moved words', () {
    final at = plain.indexOf('قَتَادَةَ');
    final one = paintHighlights(
      const [],
      [(paragraph: 0, start: at + 2, end: at + 4)],
      const [paragraph],
      HighlightColor.blue,
    );
    expect(one.single.text, 'قَتَادَةَ');

    final joined = paintHighlights(
      one,
      [(paragraph: 0, start: at - 5, end: at + 1)],
      const [paragraph],
      HighlightColor.blue,
    );
    expect(joined.single.text, 'عَنْ قَتَادَةَ');

    expect(highlightsIn(joined, [(paragraph: 0, start: at, end: at + 3)]), joined);
    expect(highlightsIn(joined, [(paragraph: 0, start: joined.single.end, end: plain.length)]), isEmpty);

    // Another colour over part of a mark takes only those words; the eraser wipes them.
    final word = [(paragraph: 0, start: at, end: at + 3)];
    final two = paintHighlights(joined, word, const [paragraph], HighlightColor.pink);
    expect(
      [for (final h in two) (h.text, h.color)],
      [('عَنْ', HighlightColor.blue), ('قَتَادَةَ', HighlightColor.pink)],
    );
    expect(paintHighlights(two, word, const [paragraph], null).single.text, 'عَنْ');
    // Saved before there were colours.
    expect(Highlight.tryParse({'p': 0, 's': 0, 't': 'x'})!.color, HighlightColor.yellow);

    const before = TafsirParagraph(ParagraphKind.heading, [TafsirSpan(SpanKind.text, 'عنوان')]);
    expect(joined.single.placedIn(const [before, paragraph])!.paragraph, 1);
    expect(joined.single.placedIn(const [before]), isNull);
    expect(Highlight.tryParse(joined.single.toJson()), joined.single);
  });

  test('marks made on ayahs that now share one commentary are kept', () async {
    final prefs = await createTestPreferences();
    await prefs.setString(
      'highlights.v1',
      '{"tabari/2:19":[{"p":0,"s":0,"t":"_one_"}],"tabari/2:20":[{"p":0,"s":4,"t":"two"}]}',
    );
    final container = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    const entry = TafsirEntry(
      id: 1,
      source: TafsirSource(
        id: 7,
        slug: 'tabari',
        name: '',
        shortName: '',
        author: '',
        diedHijri: 310,
        sortOrder: 7,
        isDefault: false,
      ),
      first: AyahRef(2, 19),
      last: AyahRef(2, 20),
      words: 1,
      wordsWithoutIsnad: 1,
    );
    final marks = highlightsOf(container.read(highlightsProvider), entry);
    expect([for (final h in marks) h.text], ['one', 'two']);

    container.read(highlightsProvider.notifier).write(entry, marks);
    expect(container.read(highlightsProvider).keys, ['tabari/2:19']);
    expect(highlightsOf(container.read(highlightsProvider), entry), marks);
  });

  for (final plainReading in [false, true]) {
    testWidgets('the selected words are found in the text (tashkeel and isnad hidden: $plainReading)', (tester) async {
      final selection = TafsirSelection();
      final area = GlobalKey<SelectionAreaState>();
      Highlight? tapped;
      final start = plain.indexOf('قَتَادَةَ');
      final highlight = Highlight(paragraph: 0, start: start, text: 'قَتَادَةَ');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(
              child: SelectionArea(
                key: area,
                contextMenuBuilder: (_, _) => const SizedBox.shrink(),
                child: TafsirParagraphView(
                  paragraph: paragraph,
                  selection: selection,
                  highlights: [highlight],
                  onHighlightTap: (h, _) => tapped = h,
                  options: TafsirTextOptions(
                    fontSize: 18,
                    lineHeight: 1.8,
                    showTashkeel: !plainReading,
                    hideIsnad: plainReading,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(selection.picks, isEmpty);
      area.currentState!.selectableRegion.selectAll();
      await tester.pump();
      // A hidden isnad at the edge is not part of the selection.
      expect(selection.picks, [(paragraph: 0, start: plainReading ? 11 : 0, end: plain.length)]);
      expect(
        selection.textOf(selection.picks),
        plainReading
            ? 'عن قتادة في قوله: ﴿مَعَ الْعُسْرِ يُسْرًا﴾ قال: كذا.'
            : 'حدثنا بشر، عَنْ قَتَادَةَ في قوله: ﴿مَعَ الْعُسْرِ يُسْرًا﴾ قال: كذا.',
      );
      area.currentState!.selectableRegion.clearSelection();
      await tester.pump();

      // A long press picks one word, also after the inline footnote button.
      for (final (shown, word) in [(plainReading ? 'قتادة' : 'قَتَادَةَ', 'قَتَادَةَ'), ('الْعُسْرِ', 'الْعُسْرِ')]) {
        await tester.longPressAt(centerOf(tester, shown));
        await tester.pump();
        final pick = selection.picks.single;
        expect(plain.substring(pick.start, pick.end), word);
      }
      area.currentState!.selectableRegion.clearSelection();
      await tester.pump();

      await tester.tapOnText(find.textRange.ofSubstring(plainReading ? 'قتادة' : 'قَتَادَةَ'));
      await tester.pump(const Duration(seconds: 1));
      expect(tapped, highlight);
    });
  }
}
