import 'package:boardgame_companion/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens the first player tool and comes back', (tester) async {
    await tester.pumpWidget(const BoardgameCompanionApp());

    await tester.tap(find.text('First player'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('Every player puts a finger on the screen'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Boardgame Companion'), findsOneWidget);
    expect(find.text('Every player puts a finger on the screen'), findsNothing);
  });

  testWidgets('opens the dice tool', (tester) async {
    await tester.pumpWidget(const BoardgameCompanionApp());
    await tester.tap(find.text('Dice'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
  });
}
