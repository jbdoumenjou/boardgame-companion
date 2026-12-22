import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

/// Tells whether a newer release than the installed app is out, so the
/// family hears about it without watching GitHub.
class Update {
  Update({
    Future<String?> Function()? installed,
    Future<String?> Function()? latest,
  }) : _installed = installed ?? installedVersion,
       _latest = latest ?? latestRelease;

  final Future<String?> Function() _installed;
  final Future<String?> Function() _latest;

  /// Answered by MainActivity on Android.
  static const channel = MethodChannel('boardgame_companion/app');

  /// Where to download a release: the page the README sends people to.
  static const page =
      'https://github.com/jbdoumenjou/boardgame-companion/releases/latest';

  static final api = Uri.parse(
    'https://api.github.com/repos/jbdoumenjou/boardgame-companion/releases/latest',
  );

  /// The installed version and what GitHub says about it; null when the
  /// installed version is unknown (not on Android, or anything fails).
  Future<VersionStatus?> check() async {
    try {
      final (installed, latest) = await (_installed(), _latest()).wait;
      if (installed == null) return null;
      // No answer, or one that cannot be compared: no claim either way.
      if (latest == null || !isVersion(latest) || !isVersion(installed)) {
        return VersionStatus(installed);
      }
      return VersionStatus(
        installed,
        newer: newer(latest, installed) ? latest : null,
        checked: true,
      );
    } catch (_) {
      return null;
    }
  }

  /// Opens the download page in the browser; does nothing if it cannot.
  static Future<void> open() async {
    try {
      await channel.invokeMethod<void>('open', page);
    } on MissingPluginException {
      // Not on Android.
    } on PlatformException {
      // No browser.
    }
  }
}

/// The app's version, and whether a newer one is out.
class VersionStatus {
  const VersionStatus(this.installed, {this.newer, this.checked = false});

  final String installed;

  /// A newer release's number, like "0.5.0", if one is out.
  final String? newer;

  /// GitHub answered: the app can say it is up to date.
  final bool checked;
}

/// The installed app's version, like "0.4.0", or null off Android.
Future<String?> installedVersion() async {
  try {
    return await Update.channel.invokeMethod<String>('version');
  } on MissingPluginException {
    return null;
  }
}

/// The latest release's version from GitHub, like "0.5.0", or null.
Future<String?> latestRelease([Uri? uri]) async {
  const wait = Duration(seconds: 5);
  final client = HttpClient()..connectionTimeout = wait;
  try {
    final request = await client.getUrl(uri ?? Update.api);
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/vnd.github+json',
    );
    final response = await request.close().timeout(wait);
    if (response.statusCode != HttpStatus.ok) return null;
    final body = await response.transform(utf8.decoder).join().timeout(wait);
    final tag = (jsonDecode(body) as Map<String, Object?>)['tag_name'];
    if (tag is! String) return null;
    final version = tag.replaceFirst(RegExp('^v'), '');
    return isVersion(version) ? version : null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Numbers separated by dots, like "1.2.3", maybe with a build number
/// after "+", like "1.2.3+4".
bool isVersion(String v) => RegExp(r'^\d+(\.\d+)*(\+\d+)?$').hasMatch(v);

/// Whether version [a] comes after [b], both like "1.2.3"; a build number
/// is ignored, and a malformed version is never newer, nor older.
bool newer(String a, String b) {
  if (!isVersion(a) || !isVersion(b)) return false;
  List<int> parts(String v) =>
      v.split('+').first.split('.').map(int.parse).toList();
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < max(x.length, y.length); i++) {
    final p = i < x.length ? x[i] : 0;
    final q = i < y.length ? y[i] : 0;
    if (p != q) return p > q;
  }
  return false;
}
