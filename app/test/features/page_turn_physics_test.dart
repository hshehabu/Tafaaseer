import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/features/quran/presentation/widgets/page_turn_physics.dart';

void main() {
  late PageController controller;

  Future<void> open(WidgetTester tester) async {
    controller = PageController(initialPage: 5);
    addTearDown(controller.dispose);
    final turn = PageTurn();
    await tester.pumpWidget(
      MaterialApp(
        home: PageView.builder(
          controller: controller,
          pageSnapping: false,
          physics: PageTurnPhysics(turn),
          itemCount: 10,
          itemBuilder: (_, i) => Center(child: Text('$i')),
        ),
      ),
    );
  }

  /// Slides slowly through [stops] (distances from the start), rests, lets go.
  Future<void> slide(WidgetTester tester, List<double> stops) async {
    final finger = await tester.startGesture(const Offset(400, 300));
    var at = 0.0;
    for (final stop in stops) {
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset((stop - at) / 10, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      at = stop;
    }
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
  }

  testWidgets('a short slow slide turns the page either way; pulling back or a tremble stays', (tester) async {
    await open(tester);
    await slide(tester, [-45]);
    await tester.pumpAndSettle();
    expect(controller.page, 6);
    await slide(tester, [45]);
    await tester.pumpAndSettle();
    expect(controller.page, 5);
    await slide(tester, [-200, -120]);
    await tester.pumpAndSettle();
    expect(controller.page, 5);
    await slide(tester, [-8]);
    await tester.pumpAndSettle();
    expect(controller.page, 5);
  });

  testWidgets('a slide made while the page is settling counts; a touch alone does not', (tester) async {
    await open(tester);
    await slide(tester, [-45]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.fling(find.byType(PageView), const Offset(-80, 0), 600);
    await tester.pumpAndSettle();
    expect(controller.page, 7);

    await slide(tester, [-45]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();
    expect(controller.page, 8);
  });

  testWidgets('never more than the first and last page', (tester) async {
    await open(tester);
    controller.jumpToPage(9);
    await tester.pump();
    await slide(tester, [-90]);
    await tester.pumpAndSettle();
    expect(controller.page, 9);
    controller.jumpToPage(0);
    await tester.pump();
    await slide(tester, [90]);
    await tester.pumpAndSettle();
    expect(controller.page, 0);
  });
}
