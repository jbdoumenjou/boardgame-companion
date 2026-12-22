import 'dart:math';

import 'package:boardgame_companion/features/dice/dice_page.dart';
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

  /// What MainActivity sends when the accelerometer feels a shake.
  Future<void> shakePhone(WidgetTester tester) async {
    await messenger.handlePlatformMessage(
      Shake.channel.name,
      Shake.channel.codec.encodeMethodCall(const MethodCall('shaken')),
      (_) {},
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the dice listen for shakes only while they are shown', (
    tester,
  ) async {
    await open(tester);
    expect(calls, ['listen']);

    await tester.pumpWidget(const SizedBox());
    expect(calls, ['listen', 'stop']);

    // Gone, a late shake does nothing.
    await shakePhone(tester);
    expect(calls, ['listen', 'stop']);
  });

  testWidgets('shaking the phone rolls the dice, with a buzz', (tester) async {
    await open(tester);
    expect(find.text('Roll 1'), findsNothing);

    await shakePhone(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(find.text('Total'.toUpperCase()), findsOneWidget);
    expect(calls, ['listen', 'buzz']);

    await shakePhone(tester);
    expect(find.text('Roll 2'), findsOneWidget);
  });

  testWidgets('a shake with every die kept does nothing', (tester) async {
    await open(tester);
    await shakePhone(tester);
    for (final die in [0, 1]) {
      await tester.tap(find.byType(DieFace).at(die));
      await tester.pump();
    }
    expect(find.text('All dice held'), findsOneWidget);

    await shakePhone(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(calls, ['listen', 'buzz']);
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
    await shakePhone(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a shake behind the help sheet does nothing', (tester) async {
    await open(tester);
    await shakePhone(tester);
    final first = find.byType(DieFace).evaluate().map((e) => e.widget).toList();

    await tester.tap(find.byTooltip('How it works'));
    await tester.pumpAndSettle();
    await shakePhone(tester);
    Navigator.of(tester.element(find.text('Roll 1'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Roll 1'), findsOneWidget);
    expect(
      find.byType(DieFace).evaluate().map((e) => (e.widget as DieFace).value),
      first.map((w) => (w as DieFace).value),
    );
    expect(calls, ['listen', 'buzz']);

    // The sheet closed, shaking rolls again.
    await shakePhone(tester);
    expect(find.text('Roll 2'), findsOneWidget);
  });
}
