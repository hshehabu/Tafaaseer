import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/core/theme/app_palette.dart';
import 'package:tafaseer/features/tafsir/presentation/widgets/handle_sized_sheet.dart';

void main() {
  Future<void> openSheet(WidgetTester tester, {required String previewText}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  enableDrag: false,
                  builder: (_) => HandleSizedSheet(
                    above: (context) => SingleChildScrollView(child: Text(previewText)),
                    builder: (context, controller) => ListView.builder(
                      controller: controller,
                      itemCount: 80,
                      itemBuilder: (_, i) => SizedBox(height: 40, child: Text('line $i')),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  double previewOpacity(WidgetTester tester) =>
      tester.widget<Opacity>(find.ancestor(of: find.text('PREVIEW'), matching: find.byType(Opacity)).first).opacity;

  testWidgets('the ayah shows above the sheet, hides at full height and comes back', (tester) async {
    await openSheet(tester, previewText: 'PREVIEW');

    expect(find.text('PREVIEW'), findsOneWidget);
    expect(previewOpacity(tester), 1);
    // Above the sheet, not under it.
    expect(tester.getBottomLeft(find.text('PREVIEW')).dy, lessThan(tester.getTopLeft(find.text('line 0')).dy));

    // Pulling the text up lifts the sheet to full height: the preview (and its
    // frosted backdrop) is gone, costing nothing.
    await tester.drag(find.text('line 2'), const Offset(0, -220));
    await tester.pumpAndSettle();
    expect(find.text('PREVIEW'), findsNothing);

    // Back to the top of the text, then down to half height: the preview returns.
    await tester.drag(find.byType(ListView), const Offset(0, 100));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 170));
    await tester.pumpAndSettle();
    expect(previewOpacity(tester), greaterThan(0.9));
  });

  testWidgets('closing: the sheet slides down while the ayah stays still and fades', (tester) async {
    await openSheet(tester, previewText: 'PREVIEW');
    final before = tester.getTopLeft(find.text('PREVIEW')).dy;
    final sheetBefore = tester.getTopLeft(find.text('line 0')).dy;

    await tester.tap(find.text('PREVIEW'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // Mid-close: the sheet has moved down, the ayah has not.
    expect(tester.getTopLeft(find.text('line 0')).dy, greaterThan(sheetBefore + 20));
    expect(tester.getTopLeft(find.text('PREVIEW')).dy, moreOrLessEquals(before, epsilon: 0.5));
    expect(previewOpacity(tester), lessThan(1));

    await tester.pumpAndSettle();
    expect(find.text('PREVIEW'), findsNothing);
  });

  testWidgets('a long ayah scrolls inside the space above the sheet; a tap closes', (tester) async {
    await openSheet(tester, previewText: List.filled(400, 'PREVIEW').join(' '));
    final preview = find.byType(SingleChildScrollView);
    final sheetTop = tester.getTopLeft(find.text('line 0')).dy;
    // The long text is cut to the free space, never drawn under the sheet.
    expect(tester.getBottomLeft(preview).dy, lessThanOrEqualTo(sheetTop));
    expect(tester.getTopLeft(preview).dy, greaterThanOrEqualTo(0));

    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(find.text('line 0'), findsNothing);
  });

  testWidgets('text reopened part-way down still lifts the sheet, then scrolls', (tester) async {
    await openSheet(tester, previewText: 'PREVIEW');
    final list = find.byType(ListView);
    final position = tester
        .state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)))
        .position;
    position.jumpTo(200); // where the reader left off
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(list).dy;

    await tester.drag(list, const Offset(0, -80));
    await tester.pump();
    expect(tester.getTopLeft(list).dy, lessThan(top - 40));
    expect(position.pixels, 200, reason: 'the sheet moves, not the text');
    await tester.fling(list, const Offset(0, -150), 1500);
    await tester.pumpAndSettle();
    expect(find.text('PREVIEW'), findsNothing, reason: 'full height');

    final before = position.pixels;
    await tester.drag(list, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(before));
  });
}
