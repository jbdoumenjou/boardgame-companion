import 'package:boardgame_companion/shared/update.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(Update.channel, null));

  test("asks GitHub for this app's latest release", () {
    expect(Update.api.host, 'api.github.com');
    expect(
      Update.api.path,
      '/repos/jbdoumenjou/boardgame-companion/releases/latest',
    );
    expect(Update.page, endsWith('/boardgame-companion/releases/latest'));
  });

  test('compares versions part by part', () {
    expect(newer('0.5.0', '0.4.0'), isTrue);
    expect(newer('0.10.0', '0.9.0'), isTrue, reason: 'numbers, not text');
    expect(newer('1.0.0', '0.99.9'), isTrue);
    expect(newer('0.4.1', '0.4'), isTrue);
    expect(newer('0.4.0', '0.4.0'), isFalse);
    expect(newer('0.4.0+9', '0.4.0'), isFalse, reason: 'build ignored');
    expect(newer('0.3.9', '0.4.0'), isFalse);
    expect(newer('0.4', '0.4.0'), isFalse);
  });

  test('a malformed version is never newer', () {
    expect(newer('1.bad.tag', '0.4.0'), isFalse);
    expect(newer('1..0', '0.4.0'), isFalse);
    expect(newer('', '0.4.0'), isFalse);
    expect(newer('0.5.0', 'debug'), isFalse);
    expect(isVersion('0.5.0'), isTrue);
    expect(isVersion('0.5.0+7'), isTrue);
    expect(isVersion('0.5'), isTrue);
    expect(isVersion('1.bad.tag'), isFalse);
    expect(isVersion('0.5.0-beta'), isFalse);
  });

  group('check', () {
    Future<VersionStatus?> check(String? installed, String? latest) => Update(
      installed: () async => installed,
      latest: () async => latest,
    ).check();

    test('names a newer release', () async {
      final status = (await check('0.4.0', '0.5.0'))!;
      expect(status.installed, '0.4.0');
      expect(status.newer, '0.5.0');
      expect(status.checked, isTrue);
    });

    test('is up to date when the release is the same, or older', () async {
      for (final latest in ['0.4.0', '0.3.9']) {
        final status = (await check('0.4.0', latest))!;
        expect(status.newer, isNull);
        expect(status.checked, isTrue);
      }
    });

    test('makes no claim without an answer it can compare', () async {
      for (final (installed, latest) in [
        ('0.4.0', null),
        ('0.4.0', '1.bad.tag'),
        ('debug', '0.5.0'),
      ]) {
        final status = (await check(installed, latest))!;
        expect(status.installed, installed);
        expect(status.newer, isNull);
        expect(status.checked, isFalse, reason: '$installed, $latest');
      }
    });

    test('says nothing when the installed version is unknown', () async {
      expect(await check(null, '0.5.0'), isNull);
    });

    test('says nothing when anything fails', () async {
      final update = Update(
        installed: () async => throw PlatformException(code: 'broken'),
        latest: () async => '0.5.0',
      );
      expect(await update.check(), isNull);
    });
  });

  group('on Android', () {
    test('reads the installed version', () async {
      messenger.setMockMethodCallHandler(
        Update.channel,
        (call) async => call.method == 'version' ? '0.4.0' : null,
      );
      expect(await installedVersion(), '0.4.0');
    });

    test('opens the download page', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(Update.channel, (call) async {
        calls.add(call);
        return null;
      });
      await Update.open();
      expect(calls.single.method, 'open');
      expect(calls.single.arguments, Update.page);
    });

    test('a phone without a browser is no crash', () async {
      messenger.setMockMethodCallHandler(
        Update.channel,
        (call) async => throw PlatformException(code: 'no_browser'),
      );
      await Update.open();
    });
  });

  group('elsewhere', () {
    // A browser running the tests never answers a channel nobody handles.
    test('the version is unknown and nothing opens', testOn: 'vm', () async {
      expect(await installedVersion(), isNull);
      await Update.open();
    });
  });
}
