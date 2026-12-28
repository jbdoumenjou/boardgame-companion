import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:boardgame_companion/features/score/games.dart';
import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:boardgame_companion/features/score/score_page.dart';
import 'package:boardgame_companion/features/score/stays_awake.dart';
import 'package:boardgame_companion/features/timer/alarm.dart';
import 'package:boardgame_companion/features/timer/web_alarm.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// The screen lock, as the browser or the phone is asked for it.
class FakeAlarm implements WebAlarm {
  final log = <bool>[];

  @override
  void keepAwake(bool on) => log.add(on);

  @override
  void prepareRing() => fail('no sound in a quest');

  @override
  Future<void> ring() async => fail('no sound in a quest');
}

void main() {
  final browser = Alarm.web;
  late FakeAlarm alarm;

  setUp(() => Alarm.web = alarm = FakeAlarm());
  tearDown(() => Alarm.web = browser);

  ScoreGame quest([KnownGame? known]) => ScoreGame(
    players: [
      Player(name: 'Arya', cat: 0),
      Player(name: 'Tom', cat: 1),
    ],
    known: known,
    rounds: known?.rounds,
  );

  Future<void> open(WidgetTester tester, [ScoreGame? game]) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localized(
        const ScorePage(),
        store: MemoryStore({
          if (game != null) ScorePage.gameKey: game.toJson(),
        }),
      ),
    );
    await tester.pumpAndSettle();
  }

  const nearly = Duration(minutes: 9);

  testWidgets('the screen stays on from the first point to the victory', (
    tester,
  ) async {
    await open(tester);
    expect(alarm.log, isEmpty, reason: 'no quest yet');

    await tester.enterText(
      find.widgetWithText(TextField, 'Player name'),
      'Tom',
    );
    await tester.pump();
    await tester.tap(find.text('Begin the quest'));
    await tester.pumpAndSettle();
    expect(alarm.log, [true]);
    await tester.tap(find.text('+5'));
    await tester.pumpAndSettle();
    expect(alarm.log, [true], reason: 'asked once');

    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    expect(alarm.log, [true, false]);

    await tester.tap(find.text('Resume the quest'));
    await tester.pumpAndSettle();
    expect(alarm.log, [true, false, true]);
  });

  testWidgets('leaving the quest lets the screen sleep', (tester) async {
    await open(tester, quest());
    await tester.pumpWidget(const SizedBox());
    expect(alarm.log, [true, false]);
    await tester.pump(StaysAwake.patience);
    expect(alarm.log, [true, false]);
  });

  testWidgets('it stays on for a game counted by categories', (tester) async {
    await open(tester, quest(KnownGame.sevenWonders));
    expect(alarm.log, [true]);
  });

  testWidgets('after 10 minutes unused, it sleeps until the next touch', (
    tester,
  ) async {
    await open(tester, quest());
    await tester.pump(nearly);
    await tester.tapAt(const Offset(200, 5));
    await tester.pump(nearly);
    expect(alarm.log, [true], reason: 'any touch counts');

    await tester.pump(const Duration(minutes: 1));
    expect(alarm.log, [true, false]);
    await tester.pump(StaysAwake.patience);
    expect(alarm.log, [true, false], reason: 'asked once');

    await tester.tapAt(const Offset(200, 5));
    expect(alarm.log, [true, false, true]);
  });

  testWidgets('touches on a sheet above the quest count too', (tester) async {
    await open(tester, quest());
    await tester.tap(find.byTooltip('Score sheet'));
    await tester.pumpAndSettle();
    await tester.pump(nearly);
    await tester.tap(find.text('Arya').last);
    await tester.pump(nearly);
    expect(alarm.log, [true]);
  });

  testWidgets('so do points given with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, quest());
    await tester.pump(nearly);
    final five = find.semantics
        .byAction(SemanticsAction.tap)
        .evaluate()
        .firstWhere((node) => node.label == '+5');
    tester.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: five.id,
      ),
    );
    await tester.pump();
    await tester.pump(nearly);
    expect(alarm.log, [true]);
    expect(find.bySemanticsLabel(RegExp('Arya, 5 points')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('hidden, it lets go of the screen, and asks again once back', (
    tester,
  ) async {
    await open(tester, quest());
    void become(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    addTearDown(tester.binding.resetInternalState);

    become([AppLifecycleState.inactive]);
    expect(alarm.log, [true], reason: 'a passing dialog changes nothing');
    become([AppLifecycleState.hidden]);
    expect(alarm.log, [true, false]);
    become([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(alarm.log, [true, false, true]);
  });

  testWidgets('a new layout is no touch', (tester) async {
    await open(tester, quest());
    await tester.pump(StaysAwake.patience);
    tester.view.physicalSize = const Size(1100, 2400);
    await tester.pumpAndSettle();
    expect(alarm.log, [true, false]);
  });

  testWidgets('a new layout while hidden changes nothing', (tester) async {
    await open(tester, quest());
    void become(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    addTearDown(tester.binding.resetInternalState);

    become(AppLifecycleState.inactive);
    become(AppLifecycleState.hidden);
    tester.view.physicalSize = const Size(1000, 2200);
    await tester.pump();
    expect(alarm.log, [true, false]);

    become(AppLifecycleState.inactive);
    become(AppLifecycleState.resumed);
    await tester.pump();
    expect(alarm.log, [true, false, true], reason: 'asked once');
  });

  testWidgets('on Android, it goes through the phone', (tester) async {
    Alarm.web = null;
    final calls = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Alarm.channel, (call) async {
      calls.add((call.method, call.arguments));
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(Alarm.channel, null));
    await open(tester, quest());
    await tester.pumpWidget(const SizedBox());
    expect(calls, [('keepAwake', true), ('keepAwake', false)]);
  });
}
