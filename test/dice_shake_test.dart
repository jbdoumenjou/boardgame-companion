import 'dart:math';

import 'package:boardgame_companion/features/dice/dice_page.dart';
import 'package:boardgame_companion/shared/arcane_tray.dart';
import 'package:boardgame_companion/features/dice/die_face.dart';
import 'package:boardgame_companion/features/dice/shake.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

TestDefaultBinaryMessenger get messenger =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

void main() {
  late List<String> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(Shake.channel, (call) async {
      calls.add(call.method);
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(Shake.channel, null));

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(DicePage(random: Random(42))));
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
    expect(calls, ['listen', 'rattle']);

    // However long the shake, the dice keep tumbling, hidden.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      await feel(tester, 'jolt');
    }
    expect(find.text('?'), findsOneWidget);
    expect(calls.where((c) => c == 'rattle'), hasLength(11));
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

    // The end of that shake rolls nothing, and nothing tumbles.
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
  });

  testWidgets('a phone without the shake channel still rolls by button', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(Shake.channel, null);
    await open(tester);
    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Roll 1'), findsOneWidget);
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
}
