// Plain tests only: widget tests block real HTTP, and this talks to a
// small server on this machine. Not in a browser, which cannot run one.
@TestOn('vm')
library;

import 'dart:io';

import 'package:boardgame_companion/shared/update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late Uri uri;
  var status = HttpStatus.ok;
  var body = '';

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    uri = Uri.parse('http://${server.address.host}:${server.port}/latest');
    server.listen((request) {
      request.response
        ..statusCode = status
        ..write(body)
        ..close();
    });
  });

  tearDown(() => server.close(force: true));

  test("reads the latest release's version from its tag", () async {
    status = HttpStatus.ok;
    body = '{"tag_name": "v0.5.0", "name": "0.5.0"}';
    expect(await latestRelease(uri), '0.5.0');
  });

  test('gives null on a tag that is not a version', () async {
    status = HttpStatus.ok;
    body = '{"tag_name": "1.bad.tag"}';
    expect(await latestRelease(uri), isNull);
    body = '{"tag_name": "release-v2"}';
    expect(await latestRelease(uri), isNull);
  });

  test('gives null on an error page', () async {
    status = HttpStatus.notFound;
    body = '{"message": "Not Found"}';
    expect(await latestRelease(uri), isNull);
  });

  test('gives null on an unexpected answer', () async {
    status = HttpStatus.ok;
    body = '{"tag_name": 5}';
    expect(await latestRelease(uri), isNull);
    body = 'not json';
    expect(await latestRelease(uri), isNull);
  });

  test('gives null when nobody answers', () async {
    await server.close(force: true);
    expect(await latestRelease(uri), isNull);
  });
}
