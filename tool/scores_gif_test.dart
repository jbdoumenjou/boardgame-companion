// Records the score keeper for the README: frames and their delays go to
// build/scores_gif/, then `make scores-gif` joins them into
// docs/images/scores.gif with ImageMagick. It lives outside test/ so that CI
// does not run it.
import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:boardgame_companion/features/score/score_page.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'gif_recorder.dart';

void main() {
  testWidgets('record the score keeper', (tester) async {
    final heroes = Heroes()
      ..remember('Olivia', 3)
      ..remember('Saori', 1)
      ..remember('Arya', 0);
    final gif = GifRecorder(tester, 'build/scores_gif');
    await gif.start(
      const ScorePage(),
      store: MemoryStore({ScorePage.heroesKey: heroes.toJson()}),
    );
    await tester.pump();
    await gif.shot(120);

    // Three heroes of past quests, and a new one.
    for (final name in ['Arya', 'Saori', 'Olivia']) {
      await tester.tap(find.widgetWithText(ActionChip, name));
      await tester.pumpAndSettle();
      await gif.shot(60);
    }
    final field = find.widgetWithText(TextField, 'Player name');
    await tester.enterText(field, 'Tom');
    await tester.pumpAndSettle();
    await gif.shot(80);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await gif.shot(80);

    // Tom sits between Arya and Saori.
    final handles = find.descendant(
      of: find.byType(PopupMenuButton<int>),
      matching: find.byIcon(Icons.drag_handle),
    );
    final up =
        tester.getCenter(handles.at(1)) - tester.getCenter(handles.at(3));
    final drag = await tester.startGesture(tester.getCenter(handles.at(3)));
    for (var i = 0; i < 8; i++) {
      await drag.moveBy(up / 8);
      await gif.film(const Duration(milliseconds: 100));
    }
    await drag.up();
    await tester.pumpAndSettle();
    await gif.shot(100);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await gif.shot(80);
    await tester.enterText(
      find.widgetWithText(TextField, 'Number of rounds (optional)'),
      '3',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await gif.shot(100);
    await tester.ensureVisible(find.text('Begin the quest'));
    await tester.pump();
    await tester.tap(find.text('Begin the quest'));
    await tester.pumpAndSettle();
    await gif.shot(100);

    Future<void> tap(String name, int step) async {
      final tip = switch (step) {
        1 => 'One point more for $name',
        -1 => 'One point less for $name',
        > 0 => '$step points more for $name',
        _ => '${-step} points less for $name',
      };
      await tester.tap(find.byTooltip(tip));
      await gif.film(const Duration(milliseconds: 600), step: 200);
    }

    Future<void> nextRound() async {
      await tester.tap(find.text('Next round'));
      // Rows slide to their new rank.
      await gif.film(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await gif.shot(150);
    }

    // Round 1, round the table: nobody moves until it ends.
    await tap('Arya', 1);
    await tap('Tom', 5);
    await tap('Saori', 10);
    await tap('Saori', 5);
    await tap('Olivia', 1);
    await gif.shot(100);
    await nextRound();

    // Round 2.
    await tap('Saori', -1);
    await tap('Arya', 10);
    await tap('Arya', 10);
    await tap('Tom', 1);
    await gif.shot(100);
    await nextRound();

    // The score sheet.
    await tester.tap(find.byTooltip('Score sheet'));
    await tester.pumpAndSettle();
    await gif.shot(200);
    // Closed by a tap above it.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // The last round, then the victory.
    await tap('Olivia', 5);
    await tap('Arya', 5);
    await tester.tap(find.text('End the quest'));
    await tester.pumpAndSettle();
    await gif.shot(300);
    await gif.finish();
  });
}
