// Reads the repository's files.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the web rings with the same sound as Android', () {
    expect(
      File('web/ring.wav').readAsBytesSync(),
      File('android/app/src/main/res/raw/ring.wav').readAsBytesSync(),
    );
  });
}
