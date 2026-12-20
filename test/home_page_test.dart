import 'package:boardgame_companion/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home lists the first player tool and opens it', (tester) async {
    await tester.pumpWidget(const BoardgameCompanionApp());

    expect(find.text('First player'), findsOneWidget);

    await tester.tap(find.text('First player'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.text('Every player puts a finger on the screen'),
      findsOneWidget,
    );
  });
}
