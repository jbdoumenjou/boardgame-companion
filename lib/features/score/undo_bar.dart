import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_tray.dart';

/// Says what just happened in a bar of [messenger] that can undo it. It
/// replaces the one before at once, so bars never queue up. It stays until
/// then, unless it [leaves] on its own, where it may cover something. With a
/// screen reader it always stays.
void showUndoBar(
  BuildContext context,
  ScaffoldMessengerState messenger,
  String text, {
  required VoidCallback onUndo,
  bool leaves = false,
}) => messenger
  ..removeCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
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
