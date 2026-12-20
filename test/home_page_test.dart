import 'package:boardgame_companion/app.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home lists the first player tool and opens it', (tester) async {
    await tester.pumpWidget(const BoardgameCompanionApp());

    expect(find.text('First player'), findsOneWidget);

    await tester.tap(find.text('First player'));
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.textContaining('Coming soon'), findsOneWidget);
  });
}
