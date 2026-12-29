import 'dart:async';
import 'dart:math';

import 'package:boardgame_companion/features/dice/dice_page.dart';
import 'package:boardgame_companion/shared/arcane_tray.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:boardgame_companion/features/dice/die_face.dart';
import 'package:boardgame_companion/features/dice/motion_sensor.dart';
import 'package:boardgame_companion/features/dice/shake.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

TestDefaultBinaryMessenger get messenger =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

/// A browser's motion sensor, read by hand.
class FakeSensor implements MotionSensor {
  FakeSensor({this.asks = false, List<Object> answers = const []})
    : _answers = [...answers];

  @override
  bool asks;

  /// What each [allow] gives in turn: allowed or not, an answer still to
  /// come, or an error when the browser refuses to ask, as Safari does
  /// before a tap.
  final List<Object> _answers;

  final log = <String>[];
  void Function(double x, double y, double z, int ms)? _reading;
  void Function()? _hidden;
  int _now = 0;

  /// One reading, [ms] after the last: a jolt or the phone held still.
  void read({bool jolt = false, int ms = 20}) =>
      _reading?.call(jolt ? 18 : 0, 0, 9.81, _now += ms);

  void hide() => _hidden?.call();

  @override
  Future<bool> allow() async {
    log.add('allow');
    var answer = _answers.removeAt(0);
    if (answer is Future<bool>) answer = await answer;
    if (answer is! bool) throw answer;
    if (answer) asks = false;
    return answer;
  }

  @override
  void start({
    required void Function(double x, double y, double z, int ms) reading,
    required void Function() hidden,
  }) {
    log.add('start');
    _reading = reading;
    _hidden = hidden;
  }

  @override
  void stop() {
    log.add('stop');
    _reading = null;
  }

  @override
  void tick() => log.add('tick');

  @override
  void rattle() => log.add('rattle');
}

void main() {
  late List<String> calls;
  // Android's way, by its channel, even when the tests run in a browser.
  final browser = Shake.web;
  tearDown(() => Shake.web = browser);

  setUp(() {
    Shake.web = null;
    calls = [];
    messenger.setMockMethodCallHandler(Shake.channel, (call) async {
      calls.add(
        call.arguments == null
            ? call.method
            : '${call.method} ${call.arguments}',
      );
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(Shake.channel, null));

  Future<void> open(WidgetTester tester, {Store? store}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localized(DicePage(random: Random(42)), store: store),
    );
    // The phone answers "listen": now the page knows it can be shaken.
    await tester.pump();
  }

  /// What MainActivity sends: "jolt" during a shake, "still" after it.
  Future<void> feel(WidgetTester tester, String motion) async {
    await messenger.handlePlatformMessage(
      Shake.channel.name,
      Shake.channel.codec.encodeMethodCall(MethodCall(motion)),
      (_) {},
    );
    await tester.pump();
  }

  /// A whole shake: a few jolts, then the phone held still.
  Future<void> shake(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await feel(tester, 'jolt');
      await tester.pump(const Duration(milliseconds: 200));
    }
    await feel(tester, 'still');
    await tester.pump(const Duration(seconds: 1));
  }

  ButtonStyleButton rollButton(WidgetTester tester) =>
      tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.byIcon(Icons.casino),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );

  testWidgets('the dice listen for shakes only while they are shown', (
    tester,
  ) async {
    await open(tester);
    expect(calls, ['listen']);

    await tester.pumpWidget(const SizedBox());
    expect(calls, ['listen', 'stop']);

    // Gone, a late shake does nothing.
    await shake(tester);
    expect(calls, ['listen', 'stop']);
  });

  testWidgets('the dice rattle while the phone shakes and land when it stops', (
    tester,
  ) async {
    await open(tester);
    await feel(tester, 'jolt');
    expect(find.text('Roll 1'), findsOneWidget);
    expect(calls, ['listen', 'rattle true']);

    // However long the shake, the dice keep tumbling, hidden.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      await feel(tester, 'jolt');
    }
    expect(find.text('?'), findsOneWidget);
    expect(calls.where((c) => c == 'rattle true'), hasLength(11));
    expect(rollButton(tester).onPressed, isNull, reason: 'one roll at a time');

    await feel(tester, 'still');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('?'), findsNothing);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(rollButton(tester).onPressed, isNotNull);

    // Once landed, being still again changes nothing.
    await feel(tester, 'still');
    expect(find.text('Roll 1'), findsOneWidget);
  });

  testWidgets('each shake is one roll', (tester) async {
    await open(tester);
    await shake(tester);
    await shake(tester);
    expect(find.text('Roll 2'), findsOneWidget);
  });

  testWidgets('a shake with every die kept does nothing', (tester) async {
    await open(tester);
    await shake(tester);
    for (final die in [0, 1]) {
      await tester.tap(find.byType(DieFace).at(die));
      await tester.pump();
    }
    expect(find.text('All dice held'), findsOneWidget);
    calls.clear();

    await shake(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('changing the dice mid-shake empties the cup', (tester) async {
    await open(tester);
    await feel(tester, 'jolt');
    await tester.tap(find.byTooltip('More dice'));
    await tester.pump();
    expect(find.text('3 dice'), findsOneWidget);
    expect(rollButton(tester).onPressed, isNotNull);

    // The rest of that shake rolls nothing, and nothing tumbles.
    await tester.pump(const Duration(milliseconds: 150));
    await feel(tester, 'jolt');
    expect(calls.where((c) => c.startsWith('rattle')), hasLength(1));
    await feel(tester, 'still');
    await tester.pump(const Duration(milliseconds: 300));
    final tray = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ArcaneTrayPainter,
      ),
    );
    expect((tray.painter! as ArcaneTrayPainter).glow, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Roll 1'), findsNothing);
    expect(find.text('3 dice'), findsOneWidget);

    // The next shake rolls as usual.
    await shake(tester);
    expect(find.text('Roll 1'), findsOneWidget);
  });

  testWidgets('a screen reader hears no value while the dice tumble', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await shake(tester);
    // Keep the first die: it stays known through the next shake.
    final kept = find.bySemanticsLabel(RegExp(r'^Die 1: \d+'));
    final label = tester.getSemantics(kept).label;
    await tester.tap(find.byType(DieFace).first);
    await tester.pump();

    await feel(tester, 'jolt');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel('$label, kept'), findsOneWidget);
    expect(find.bySemanticsLabel('Die 2: rolling'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Die 2: \d')), findsNothing);

    await feel(tester, 'still');
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel(RegExp(r'^Die 2: \d+')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a phone without the shake channel still rolls by button', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(Shake.channel, null);
    await open(tester);
    // Nothing talks of shaking, as on the web.
    expect(find.byIcon(Icons.vibration), findsNothing);
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
    expect(find.byTooltip('Turn the sound off'), findsNothing);
    await tester.tap(find.byTooltip('How it works'));
    await tester.pumpAndSettle();
    expect(find.textContaining('shake the phone'), findsNothing);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Roll 1'), findsOneWidget);
    expect(find.byIcon(Icons.vibration), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refusing phone still rolls on a shake', (tester) async {
    messenger.setMockMethodCallHandler(Shake.channel, (call) async {
      throw PlatformException(code: call.method);
    });
    await open(tester);
    await shake(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sound button silences the dice, and is remembered', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store: store);
    await tester.tap(find.byTooltip('Turn the sound off'));
    await tester.pump();
    expect(find.byIcon(Icons.volume_off), findsOneWidget);
    expect(store.read(DicePage.soundKey), 'off');

    await feel(tester, 'jolt');
    expect(calls.last, 'rattle false', reason: 'the tick is still felt');

    // Back later: still silent, until turned on again.
    await tester.pumpWidget(const SizedBox());
    await open(tester, store: store);
    expect(find.byIcon(Icons.volume_off), findsOneWidget);
    await tester.tap(find.byTooltip('Turn the sound on'));
    await tester.pump();
    expect(store.read(DicePage.soundKey), 'on');
    await shake(tester);
    expect(calls.where((c) => c.startsWith('rattle')).last, 'rattle true');
  });

  group('the hint to shake', () {
    double angle(WidgetTester tester) => tester
        .widget<Transform>(
          find.byWidgetPredicate(
            (w) =>
                w is Transform &&
                w.child is Icon &&
                (w.child! as Icon).icon == Icons.vibration,
          ),
        )
        .transform
        .getRotation()
        .entry(1, 0);

    testWidgets('a phone wiggles on the empty tray, then rests', (
      tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(angle(tester).abs(), greaterThan(0.05));
      await tester.pumpAndSettle();
      expect(angle(tester), closeTo(0, 1e-9));

      // Gone once the dice are on the tray; back, wiggling, for a new turn.
      final invite = find.textContaining('Choose your dice');
      await shake(tester);
      await tester.pumpAndSettle();
      expect(invite, findsNothing);
      await tester.tap(find.byTooltip('Reset'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(invite, findsOneWidget);
      expect(angle(tester).abs(), greaterThan(0.05));
      await tester.pumpAndSettle();
    });

    testWidgets('landed dice invite a shake to roll again', (tester) async {
      await open(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.casino));
      await tester.pump();
      // Not while the dice tumble.
      expect(find.text('Shake the phone to roll again'), findsNothing);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Shake the phone to roll again'), findsOneWidget);
      expect(angle(tester).abs(), greaterThan(0.05), reason: 'it wiggles');
      await tester.pumpAndSettle();
      expect(angle(tester), closeTo(0, 1e-9));

      // With every die kept, there is nothing to shake for.
      for (final die in [0, 1]) {
        await tester.tap(find.byType(DieFace).at(die));
        await tester.pump();
      }
      expect(find.text('Shake the phone to roll again'), findsNothing);
    });

    testWidgets('the phone stays still when animations are off', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await open(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(angle(tester), closeTo(0, 1e-9));
      await tester.pumpAndSettle();
    });

    testWidgets('the help explains shaking', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('How it works'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Or shake the phone like a dice cup: the dice rattle, and land '
          'when you stop.',
        ),
        findsOneWidget,
      );
    });
  });

  group('with animations removed', () {
    /// The faces in sight on the table.
    List<int> faces(WidgetTester tester) => [
      // Not the one that explains a critical, below them.
      for (final e in find.byType(DieFace).evaluate().take(2))
        (e.widget as DieFace).value,
    ];

    testWidgets('the dice wait out of sight in the cup, then land', (
      tester,
    ) async {
      removeAnimations(tester);
      final felt = vibrations(tester);
      await open(tester);
      await shake(tester);
      final kept = faces(tester).first;
      await tester.tap(find.byType(DieFace).first);
      await tester.pump();
      calls.clear();
      felt.clear();

      await feel(tester, 'jolt');
      expect(felt, ['mediumImpact']);
      final tray = drawn<ArcaneTrayPainter>(tester);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 90));
        await feel(tester, 'jolt');
        expect(faces(tester), [kept], reason: 'on the table, as kept');
        expect(drawn<ArcaneTrayPainter>(tester), tray);
        expect(find.text('?'), findsOneWidget);
        expect(readAloud(), ['Rolling']);
        expect(rollButton(tester).onPressed, isNull);
      }
      expect(calls, List.filled(6, 'rattle true'));

      await feel(tester, 'still');
      await tester.pump(const Duration(milliseconds: 100));
      final landed = faces(tester);
      expect(landed, hasLength(2));
      final total = landed.first + landed.last;
      expect(find.text('?'), findsNothing);
      expect(readAloud(), ['Total $total']);
      expect(find.text('Roll 2'), findsOneWidget);
      expect(felt, hasLength(2));
      expect(rollButton(tester).onPressed, isNotNull);
      await tester.pumpAndSettle();
    });

    for (final on in [true, false]) {
      testWidgets('turned ${on ? 'on' : 'off'} during a shake', (tester) async {
        removeAnimations(tester, on: !on);
        await open(tester);
        await feel(tester, 'jolt');
        await tester.pump(const Duration(milliseconds: 200));
        removeAnimations(tester, on: on);
        await tester.pump();
        final tray = drawn<ArcaneTrayPainter>(tester);
        for (var i = 0; i < 3; i++) {
          // Out of sight either way: turned off, until the next shake.
          expect(faces(tester), isEmpty);
          expect(drawn<ArcaneTrayPainter>(tester), tray);
          expect(find.text('?'), findsOneWidget);
          expect(rollButton(tester).onPressed, isNull);
          await tester.pump(const Duration(milliseconds: 90));
          await feel(tester, 'jolt');
        }
        await feel(tester, 'still');
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('?'), findsNothing);
        expect(faces(tester), hasLength(2));
        await shake(tester);
        expect(find.text('Roll 2'), findsOneWidget);
      });
    }
  });

  for (final (moment, ms) in [('as they roll', 100), ('as they land', 950)]) {
    testWidgets('animations removed $moment: the dice land at once, and once', (
      tester,
    ) async {
      final felt = vibrations(tester);
      await open(tester);
      await tester.tap(find.byIcon(Icons.casino));
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      List<DieFace> dice() => [
        for (final e in find.byType(DieFace).evaluate()) e.widget as DieFace,
      ];
      removeAnimations(tester);
      await tester.pump();
      expect(find.text('?'), findsNothing);
      expect(dice(), hasLength(3), reason: 'two dice, and what gold means');
      expect(dice().map((die) => die.burst), everyElement(0));
      expect(dice().map((die) => die.angle), everyElement(0));
      final phone = tester.widget<Transform>(
        find
            .ancestor(
              of: find.byIcon(Icons.vibration),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(phone.transform.storage[1], closeTo(0, 1e-9));
      await tester.pump(const Duration(seconds: 1));
      expect(felt, ['mediumImpact', 'heavyImpact']);
    });
  }

  testWidgets('a shake behind the help sheet does nothing', (tester) async {
    await open(tester);
    await shake(tester);
    List<int> values() => [
      for (final e in find.byType(DieFace).evaluate())
        (e.widget as DieFace).value,
    ];
    final first = values();
    calls.clear();

    await tester.tap(find.byTooltip('How it works'));
    await tester.pumpAndSettle();
    await shake(tester);
    Navigator.of(tester.element(find.text('Roll 1'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Roll 1'), findsOneWidget);
    expect(values(), first);
    expect(calls, isEmpty);

    // The sheet closed, shaking rolls again.
    await shake(tester);
    expect(find.text('Roll 2'), findsOneWidget);
  });

  group('on the web', () {
    /// A shake as the browser feels it: jolts 200 ms apart, then still.
    Future<void> webShake(WidgetTester tester, FakeSensor sensor) async {
      for (var i = 0; i < 3; i++) {
        sensor
          ..read(jolt: true, ms: 180)
          ..read();
        await tester.pump(const Duration(milliseconds: 200));
      }
      sensor.read(ms: 500);
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('a computer gives no reading: nothing talks of shaking', (
      tester,
    ) async {
      final sensor = FakeSensor();
      Shake.web = sensor;
      await open(tester);
      expect(sensor.log, ['start']);
      expect(calls, isEmpty, reason: "no Android channel on the web");
      expect(find.byIcon(Icons.vibration), findsNothing);
      expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
      expect(find.byTooltip('Turn the sound off'), findsNothing);
    });

    testWidgets('a phone shakes the dice, with a tick and a rattle', (
      tester,
    ) async {
      final sensor = FakeSensor();
      Shake.web = sensor;
      await open(tester);
      sensor.read();
      await tester.pump();
      expect(
        find.text('Choose your dice, then tap Roll or shake the phone'),
        findsOneWidget,
      );
      expect(find.byTooltip('Turn the sound off'), findsOneWidget);

      await webShake(tester, sensor);
      expect(find.text('Roll 1'), findsOneWidget);
      expect(sensor.log.skip(1).take(2), ['tick', 'rattle']);

      // Sound off: the tick only.
      await tester.tap(find.byTooltip('Turn the sound off'));
      await tester.pump();
      sensor.log.clear();
      await webShake(tester, sensor);
      expect(find.text('Roll 2'), findsOneWidget);
      expect(sensor.log, everyElement('tick'));

      await tester.pumpWidget(const SizedBox());
      expect(sensor.log.last, 'stop');
    });

    testWidgets('hidden mid-shake, the dice land', (tester) async {
      final sensor = FakeSensor();
      Shake.web = sensor;
      await open(tester);
      sensor
        ..read(jolt: true)
        ..read()
        ..read(jolt: true, ms: 180);
      await tester.pump(const Duration(seconds: 1));
      expect(rollButton(tester).enabled, isFalse, reason: 'in the cup');

      sensor.hide();
      await tester.pump(const Duration(seconds: 1));
      expect(rollButton(tester).enabled, isTrue);
      expect(find.text('Roll 1'), findsOneWidget);

      // Back, a new shake starts afresh: one jolt is not a shake.
      sensor.read(jolt: true, ms: 5000);
      await tester.pump(const Duration(seconds: 1));
      expect(rollButton(tester).enabled, isTrue);
      expect(find.text('Roll 1'), findsOneWidget);
    });

    testWidgets('Chrome allows at once: no button to tap', (tester) async {
      final sensor = FakeSensor(asks: true, answers: [true]);
      Shake.web = sensor;
      await open(tester);
      expect(sensor.log, ['allow', 'start']);
      sensor.read();
      await tester.pump();
      expect(find.text('Roll by shaking the phone'), findsNothing);
      expect(
        find.text('Choose your dice, then tap Roll or shake the phone'),
        findsOneWidget,
      );
    });

    testWidgets('an iPhone asks first, from a tap', (tester) async {
      final sensor = FakeSensor(
        asks: true,
        answers: [StateError('not from a tap'), true],
      );
      Shake.web = sensor;
      await open(tester);
      expect(sensor.log, ['allow'], reason: 'tried, refused before a tap');
      expect(find.byIcon(Icons.vibration), findsOneWidget);

      await tester.tap(find.text('Roll by shaking the phone'));
      await tester.pump();
      expect(sensor.log, ['allow', 'allow', 'start']);
      sensor.read();
      await tester.pump();
      expect(find.text('Roll by shaking the phone'), findsNothing);
      expect(
        find.text('Choose your dice, then tap Roll or shake the phone'),
        findsOneWidget,
      );
      await webShake(tester, sensor);
      expect(find.text('Roll 1'), findsOneWidget);
    });

    testWidgets('allowed after leaving the dice, the sensor stays off', (
      tester,
    ) async {
      final grant = Completer<bool>();
      final sensor = FakeSensor(
        asks: true,
        answers: [StateError('not from a tap'), grant.future],
      );
      Shake.web = sensor;
      await open(tester);
      await tester.tap(find.text('Roll by shaking the phone'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      grant.complete(true);
      await tester.pump();
      expect(sensor.log, ['allow', 'allow', 'stop']);
    });

    testWidgets('allowed at once but after leaving, the sensor stays off', (
      tester,
    ) async {
      final grant = Completer<bool>();
      final sensor = FakeSensor(asks: true, answers: [grant.future]);
      Shake.web = sensor;
      await open(tester);
      await tester.pumpWidget(const SizedBox());
      grant.complete(true);
      await tester.pump();
      expect(sensor.log, ['allow', 'stop']);
    });

    testWidgets('allowed after the dice were left and opened again, the '
        'new page keeps its own sensor', (tester) async {
      final grant = Completer<bool>();
      final sensor = FakeSensor(
        asks: true,
        answers: [StateError('not from a tap'), grant.future, true],
      );
      Shake.web = sensor;
      await open(tester);
      await tester.tap(find.text('Roll by shaking the phone'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      expect(sensor.log, ['allow', 'allow', 'stop', 'allow', 'start']);
      sensor.read();
      await tester.pump();

      grant.complete(true);
      await tester.pump();
      expect(sensor.log.last, 'start', reason: 'the late grant starts nothing');
      await webShake(tester, sensor);
      expect(find.text('Roll 1'), findsOneWidget);
    });

    testWidgets('after a roll, the iPhone can still be asked', (tester) async {
      Shake.web = FakeSensor(asks: true, answers: [false]);
      await open(tester);
      await tester.tap(find.byIcon(Icons.casino));
      await tester.pump();
      expect(find.text('Roll by shaking the phone'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Roll by shaking the phone'), findsOneWidget);
    });

    for (final (why, sensor) in [
      ('refused', () => FakeSensor(asks: true, answers: [false, false])),
      (
        'cannot ask',
        () =>
            FakeSensor(asks: true, answers: [StateError('a'), StateError('b')]),
      ),
    ]) {
      testWidgets('an iPhone that $why rolls by button only', (tester) async {
        final refusing = sensor();
        Shake.web = refusing;
        await open(tester);
        await tester.tap(find.text('Roll by shaking the phone'));
        await tester.pump();
        expect(refusing.log, ['allow', 'allow']);
        expect(find.text('Roll by shaking the phone'), findsNothing);
        expect(find.byIcon(Icons.vibration), findsNothing);
        expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
      });
    }
  });
}
