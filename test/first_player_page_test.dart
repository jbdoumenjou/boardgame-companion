import 'dart:math';

import 'package:boardgame_companion/features/first_player/first_player_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> openPicker(WidgetTester tester) =>
      tester.pumpWidget(MaterialApp(home: FirstPlayerPage(random: Random(42))));

  testWidgets('picks a first player 2 seconds after the last change', (
    tester,
  ) async {
    await openPicker(tester);
    expect(
      find.text('Every player puts a finger on the screen'),
      findsOneWidget,
    );

    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    await tester.pump();
    expect(find.text('Waiting for more players…'), findsOneWidget);

    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.bySemanticsLabel('2 players, picking soon'), findsOneWidget);

    // A third player joins late: the countdown starts again.
    final c = await tester.startGesture(const Offset(200, 500), pointer: 3);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.bySemanticsLabel('First player picked'), findsNothing);

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);

    for (final g in [a, b, c]) {
      await g.up();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    expect(find.text('Touch the screen for a new round'), findsOneWidget);

    // A new touch starts a new round.
    final d = await tester.startGesture(const Offset(150, 150), pointer: 4);
    await tester.pump();
    expect(find.bySemanticsLabel('1 players'), findsOneWidget);
    await d.up();
  });

  testWidgets('a lone finger never gets picked', (tester) async {
    await openPicker(tester);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    await tester.pump(const Duration(seconds: 5));
    expect(find.bySemanticsLabel('First player picked'), findsNothing);
    await a.up();
  });

  testWidgets('lifting a finger restarts the countdown', (tester) async {
    await openPicker(tester);
    final gestures = [
      for (var i = 0; i < 3; i++)
        await tester.startGesture(Offset(100.0 + i * 100, 300), pointer: i),
    ];
    await tester.pump(const Duration(milliseconds: 1500));
    await gestures.removeLast().up();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.bySemanticsLabel('First player picked'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    for (final g in gestures) {
      await g.up();
    }
  });

  testWidgets('moving a finger does not restart the countdown', (tester) async {
    await openPicker(tester);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1500));
    await a.moveBy(const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    await a.up();
    await b.up();
  });
}
