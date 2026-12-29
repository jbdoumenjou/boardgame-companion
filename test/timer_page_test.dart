import 'package:boardgame_companion/features/timer/alarm.dart';
import 'package:boardgame_companion/features/timer/hourglass_painter.dart';
import 'package:boardgame_companion/features/timer/timer_page.dart';
import 'package:boardgame_companion/features/timer/web_alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:boardgame_companion/shared/store.dart';

import 'helpers.dart';

/// The browser's side, as the web uses it: what it was asked, in order.
class FakeAlarm implements WebAlarm {
  final log = <String>[];

  @override
  void keepAwake(bool on) => log.add('keepAwake $on');

  @override
  void prepareRing() => log.add('prepareRing');

  @override
  Future<void> ring() async => log.add('ring');
}

void main() {
  final browser = Alarm.web;

  late List<String> calls;

  /// The screen lock calls only.
  List<String> awake() => [
    for (final c in calls)
      if (c.startsWith('keepAwake')) c,
  ];

  setUp(() {
    // Android's way, by its channel, even when the tests run in a browser.
    Alarm.web = null;
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(Alarm.channel, (call) async {
          calls.add(
            call.arguments == null
                ? call.method
                : '${call.method} ${call.arguments}',
          );
          return null;
        });
  });

  tearDown(() {
    Alarm.web = browser;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(Alarm.channel, null);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(1080, 2400),
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    // Music on, as on Android, even when the tests run in a browser.
    await tester.pumpWidget(
      localized(const TimerPage(music: true), locale: locale),
    );
  }

  /// Lets [seconds] go by; the sand starts on the frame after a tap.
  Future<void> wait(WidgetTester tester, int seconds) async {
    await tester.pump();
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('runs down, pauses, resumes and rings once', (tester) async {
    await open(tester);
    expect(find.text('1:00'), findsOneWidget);
    await tester.tap(find.text('30 s'));
    await tester.pump();
    expect(find.text('0:30'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.restart_alt),
          )
          .onPressed,
      isNull,
      reason: 'nothing to reset yet',
    );

    await tester.tap(find.text('Start'));
    await wait(tester, 10);
    expect(find.text('0:20'), findsOneWidget);
    expect(awake(), ['keepAwake true']);
    // Durations wait while the sand runs.
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1 min'))
          .onSelected,
      isNull,
    );

    await tester.tap(find.text('Pause'));
    await wait(tester, 10);
    expect(find.text('0:20'), findsOneWidget);
    expect(awake().last, 'keepAwake false');

    // The hourglass itself resumes.
    await tester.tap(find.bySemanticsLabel('Sand timer, 0:20 left'));
    expect(find.text('Pause'), findsNothing);
    await wait(tester, 21);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text("Time's up!"), findsOneWidget);
    expect(calls.where((c) => c == 'ring'), hasLength(1));
    expect(awake().last, 'keepAwake false');
    await wait(tester, 5);
    expect(calls.where((c) => c == 'ring'), hasLength(1));

    // Again starts the same duration over.
    await tester.tap(find.text('Again'));
    await wait(tester, 1);
    expect(find.text('0:29'), findsOneWidget);
    await tester.tap(find.byTooltip('Reset'));
    await tester.pump();
    expect(find.text('0:30'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(awake().last, 'keepAwake false');
  });

  testWidgets('the last seconds turn red', (tester) async {
    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 26);
    final text = tester.widget<Text>(find.text('0:04'));
    expect(text.style?.color, const Color(0xFFFF8A80));
    await tester.tap(find.text('Pause'));
    await tester.pump();
  });

  testWidgets('has readable text, and buttons easy to tap', (tester) async {
    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'ready');
    await tester.tap(find.text('Start'));
    await wait(tester, 10);
    await expectAccessible(tester, 'running');
    await wait(tester, 17);
    await expectAccessible(tester, 'last seconds');
    await wait(tester, 10);
    expect(find.text("Time's up!"), findsOneWidget);
    // The test font draws solid blocks: "Time's up!" would pass for the
    // background of the clock above it, whose colour was checked running.
    for (final guideline in [
      CustomMinimumContrastGuideline(finder: find.text("Time's up!")),
      androidTapTargetGuideline,
      labeledTapTargetGuideline,
    ]) {
      await expectLater(tester, meetsGuideline(guideline), reason: 'done');
    }
  });

  testWidgets('leaving while it runs lets the screen sleep', (tester) async {
    await open(tester);
    await tester.tap(find.text('Start'));
    await wait(tester, 1);
    await tester.pumpWidget(const SizedBox());
    expect(awake(), ['keepAwake true', 'keepAwake false']);
    expect(calls, contains('musicStop'));
  });

  testWidgets('a picked duration after the end starts fresh', (tester) async {
    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 31);
    await tester.tap(find.text('2 min'));
    await tester.pump();
    expect(find.text('2:00'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('works without the Android side, on its side, in French', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(Alarm.channel, null);
    await open(
      tester,
      size: const Size(2400, 1080),
      locale: const Locale('fr'),
    );
    final glass = tester.getRect(
      find.bySemanticsLabel('Sablier, il reste 1:00'),
    );
    expect(tester.getRect(find.text('Lancer')).left, greaterThan(glass.right));
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Lancer'));
    await wait(tester, 31);
    expect(find.text('Temps écoulé\u00A0!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without music, as on the web, no music button nor music', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(const TimerPage(music: false)));
    expect(find.byIcon(Icons.music_note), findsNothing);
    expect(find.byIcon(Icons.music_off), findsNothing);
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 31);
    expect(calls.where((c) => c.startsWith('music ')), isEmpty);
    expect(find.text("Time's up!"), findsOneWidget);
  });

  testWidgets('by default, music only off the web', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(const TimerPage()));
    expect(find.byIcon(Icons.music_note), findsNWidgets(kIsWeb ? 0 : 1));
  });

  testWidgets('a refusing phone does not stop the timer', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          Alarm.channel,
          (call) async => throw PlatformException(code: 'no'),
        );
    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 31);
    expect(find.text("Time's up!"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text still fits', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    await tester.tap(find.text('Start'));
    await wait(tester, 1);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Pause'));
    await tester.pump();
  });

  testWidgets('large text on a small phone keeps the buttons reachable', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(832, 1476), locale: const Locale('fr'));
    expect(tester.takeException(), isNull);
    // The glass keeps a usable size; the rest scrolls.
    expect(
      tester
          .getSize(
            find.byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is HourglassPainter,
            ),
          )
          .height,
      greaterThanOrEqualTo(TimerPage.minGlass - 48),
    );
    await tester.tap(find.text('Lancer'));
    await wait(tester, 1);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Reprendre'), findsOneWidget);
  });

  testWidgets('the glass starts and pauses from a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    final glass = find.semantics.byLabel('Sand timer, 1:00 left');
    tester.semantics.tap(glass);
    await wait(tester, 1);
    expect(find.text('Pause'), findsOneWidget);
    tester.semantics.tap(find.semantics.byLabel(RegExp(r'^Sand timer, ')));
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('screen readers read the end of the timer', (tester) async {
    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await wait(tester, 29);
    expect(readAloud(), isEmpty);
    final before = tester.getSemantics(find.textContaining('Tap the'));
    await wait(tester, 2);
    expect(readAloud(), ["Time's up!"]);
    // The same text on the same node would stay silent in a browser.
    final end = tester.getSemantics(find.text("Time's up!"));
    expect(end.id, isNot(before.id));

    await tester.tap(find.text('Again'));
    await tester.pump();
    expect(readAloud(), isEmpty);
  });

  testWidgets('hiding the app pauses the sand; coming back waits for a tap', (
    tester,
  ) async {
    Future<void> go(List<AppLifecycleState> states) async {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
    }

    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 5);
    expect(find.text('0:25'), findsOneWidget);

    // A passing system dialog only makes the app inactive: the sand runs.
    await go([AppLifecycleState.inactive]);
    await go([AppLifecycleState.resumed]);
    await wait(tester, 1);
    expect(find.text('0:24'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    calls.clear();
    await go([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    expect(find.text('Resume'), findsOneWidget);
    expect(calls, contains('musicStop'));
    expect(awake(), ['keepAwake false']);

    // Back later: the sand waits where it was.
    await go([
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await wait(tester, 3);
    expect(find.text('0:24'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await wait(tester, 2);
    expect(find.text('0:22'), findsOneWidget);
  });

  testWidgets('hiding the app leaves a stopped timer as it is', (tester) async {
    await open(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(find.text('Start'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('music speeds up as the sand runs, then the phone rings', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 15);
    final tempos = [
      for (final c in calls)
        if (c.startsWith('music ')) double.parse(c.split(' ').last),
    ];
    expect(tempos.first, 100);
    expect(tempos.last, closeTo(140, 3));
    // Once a second, not every frame.
    expect(tempos.length, lessThan(20));

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(calls.last, isIn(['musicStop', 'keepAwake false']));
    expect(calls, contains('musicStop'));
    calls.clear();
    await tester.tap(find.text('Resume'));
    await wait(tester, 16);
    // The music stops before the ring.
    expect(calls.indexOf('musicStop'), lessThan(calls.indexOf('ring')));
    expect(calls.where((c) => c.startsWith('music ')), isNotEmpty);
  });

  testWidgets('comes back with the duration last chosen', (tester) async {
    final store = MemoryStore();
    Future<void> visit() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(localized(const TimerPage(), store: store));
    }

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await visit();
    expect(find.text('1:00'), findsOneWidget);
    await tester.tap(find.text('3 min'));
    await tester.pump();

    await visit();
    expect(find.text('3:00'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '3 min'))
          .selected,
      isTrue,
    );

    // Unreadable, or no longer offered: the usual minute.
    for (final seconds in ['soon', '45']) {
      await store.write(TimerPage.secondsKey, seconds);
      await visit();
      expect(find.text('1:00'), findsOneWidget, reason: seconds);
    }
  });

  testWidgets('the music can be turned off, and stays off', (tester) async {
    final store = MemoryStore();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localized(const TimerPage(music: true), store: store),
    );
    await tester.tap(find.text('Start'));
    await wait(tester, 1);
    await tester.tap(find.byTooltip('Turn the music off'));
    await tester.pump();
    expect(calls.last, 'musicStop');
    expect(find.byIcon(Icons.music_off), findsOneWidget);
    expect(store.read(TimerPage.musicKey), 'off');
    calls.clear();
    await wait(tester, 3);
    expect(calls.where((c) => c.startsWith('music')), isEmpty);
    await tester.tap(find.byTooltip('Turn the music on'));
    await tester.pump();
    expect(calls.last, startsWith('music '));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    await tester.tap(find.byTooltip('Turn the music off'));
    await tester.pump();

    // Remembered: a new visit starts silent, and the end still rings.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      localized(const TimerPage(music: true), store: store),
    );
    calls.clear();
    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 31);
    expect(calls.where((c) => c.startsWith('music ')), isEmpty);
    expect(calls, contains('ring'));
  });

  testWidgets('the snail phone rings with the sound, then picks up', (
    tester,
  ) async {
    await open(tester);
    HourglassPainter glass() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is HourglassPainter,
                  ),
                )
                .painter!
            as HourglassPainter;

    await tester.tap(find.text('30 s'));
    await tester.tap(find.text('Start'));
    await wait(tester, 10);
    expect(glass().ringing, isNull);
    await wait(tester, 20);
    await tester.pump(const Duration(milliseconds: 400));
    final first = HourglassPainter.rings.first;
    expect(glass().ringing, inInclusiveRange(first.$1, first.$2));
    await tester.pump(const Duration(seconds: 3));
    expect(glass().ringing, greaterThan(HourglassPainter.pickUp));

    // A new turn hangs up.
    await tester.tap(find.text('Again'));
    await tester.pump();
    expect(glass().ringing, isNull);
    await tester.tap(find.text('Pause'));
    await tester.pump();
  });

  group('with animations removed', () {
    HourglassPainter glass(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<HourglassPainter>()
        .single;

    testWidgets('the end is lit at once, without a pulse', (tester) async {
      removeAnimations(tester);
      final felt = vibrations(tester);
      await open(tester);
      expect(glass(tester).still, isTrue);
      await tester.tap(find.text('30 s'));
      await tester.tap(find.text('Start'));
      await wait(tester, 29);
      expect(calls, isNot(contains('ring')));
      felt.clear();

      await wait(tester, 1);
      expect(readAloud(), ["Time's up!"]);
      expect(calls.where((c) => c == 'ring'), hasLength(1));
      expect(felt, ['heavyImpact']);
      expect(glass(tester).flash, greaterThan(0));
      expect(glass(tester).ringing, greaterThan(HourglassPainter.pickUp));
      final lit = drawn<HourglassPainter>(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(drawn<HourglassPainter>(tester), lit);
      }
    });

    for (final on in [true, false]) {
      testWidgets('turned ${on ? 'on' : 'off'} as it rings', (tester) async {
        removeAnimations(tester, on: !on);
        final felt = vibrations(tester);
        await open(tester);
        await tester.tap(find.text('30 s'));
        await tester.tap(find.text('Start'));
        await wait(tester, 30);
        await tester.pump(const Duration(milliseconds: 400));
        felt.clear();
        removeAnimations(tester, on: on);
        await tester.pump();
        // Settled at once, or already.
        for (var i = 0; i < 16; i++) {
          expect(glass(tester).flash, 0.3);
          expect(glass(tester).ringing, greaterThan(HourglassPainter.pickUp));
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(calls.where((c) => c == 'ring'), hasLength(1));
        expect(felt, isEmpty);
        await tester.tap(find.text('Again'));
        await wait(tester, 1);
        expect(find.text('0:29'), findsOneWidget);
        await tester.tap(find.text('Pause'));
        await tester.pump();
      });
    }
  });

  group('on the web', () {
    late FakeAlarm alarm;

    setUp(() => Alarm.web = alarm = FakeAlarm());

    Future<void> openWeb(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(localized(const TimerPage(music: false)));
      await tester.tap(find.text('30 s'));
    }

    testWidgets('the browser keeps the screen on, then rings', (tester) async {
      await openWeb(tester);
      await tester.tap(find.text('Start'));
      await wait(tester, 10);
      expect(alarm.log, ['keepAwake true', 'prepareRing']);
      await tester.tap(find.text('Pause'));
      await tester.pump();
      expect(alarm.log.last, 'keepAwake false');

      await tester.tap(find.text('Resume'));
      await wait(tester, 21);
      expect(find.text("Time's up!"), findsOneWidget);
      expect(alarm.log, [
        'keepAwake true',
        'prepareRing',
        'keepAwake false',
        'keepAwake true',
        'prepareRing',
        'keepAwake false',
        'ring',
      ]);
      expect(awake(), isEmpty, reason: 'nothing through the channel');
      expect(calls, isNot(contains('ring')));
    });

    testWidgets('leaving while it runs lets the screen sleep', (tester) async {
      await openWeb(tester);
      await tester.tap(find.text('Start'));
      await wait(tester, 1);
      await tester.pumpWidget(const SizedBox());
      expect(alarm.log, ['keepAwake true', 'prepareRing', 'keepAwake false']);
    });
  });
}
