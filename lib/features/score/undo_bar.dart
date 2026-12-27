import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_tray.dart';

/// Says what just happened in a bar of [messenger] that can undo it. It
/// replaces the one before at once, so bars never queue up. It stays until
/// then, unless it [leaves] on its own, where it may cover something. With a
/// screen reader it always stays. Once it shows, [onShown] gets its height, to
/// keep what it covers in reach.
void showUndoBar(
  BuildContext context,
  ScaffoldMessengerState messenger,
  String text, {
  required VoidCallback onUndo,
  bool leaves = false,
  ValueChanged<double>? onShown,
}) {
  final bar = GlobalKey();
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: bar,
        onVisible: () => onShown?.call(bar.currentContext!.size!.height),
        backgroundColor: const Color(0xFF2A1B3D),
        content: Text(
          text,
          style: const TextStyle(color: Colors.white, fontFamily: 'serif'),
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
}
