import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_tray.dart';

/// Says what just happened in a bar of [messenger] that can undo it. It
/// replaces the one before at once, so bars never queue up. It stays until
/// then, unless it [leaves] on its own, where it may cover something. With a
/// screen reader it always stays.
///
/// [onHeight] follows its height, to keep what it covers in reach: once it
/// shows, as the phone turns, and 0 when it leaves. A bar removed at once is
/// up to the caller, as another may take its place.
void showUndoBar(
  BuildContext context,
  ScaffoldMessengerState messenger,
  String text, {
  required VoidCallback onUndo,
  bool leaves = false,
  ValueChanged<double>? onHeight,
}) {
  final bar = GlobalKey();
  // Once it is laid out.
  void measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (bar.currentContext?.size case final size?) onHeight?.call(size.height);
  });

  messenger.removeCurrentSnackBar();
  final shown = messenger.showSnackBar(
    SnackBar(
      key: bar,
      onVisible: measure,
      backgroundColor: const Color(0xFF2A1B3D),
      content: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          measure();
          return true;
        },
        child: SizeChangedLayoutNotifier(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white, fontFamily: 'serif'),
          ),
        ),
      ),
      duration: const Duration(seconds: 6),
      persist: !leaves || MediaQuery.accessibleNavigationOf(context),
      action: SnackBarAction(
        label: Strings.of(context).undo,
        textColor: arcaneGold,
        onPressed: onUndo,
      ),
    ),
  );
  unawaited(
    shown.closed.then((reason) {
      if (reason != SnackBarClosedReason.remove) onHeight?.call(0);
    }),
  );
}
