import 'package:material_ui/material_ui.dart';

import 'arcane_tray.dart';

/// Night purple behind the heroic fantasy screens.
const arcaneNight = Color(0xFF120A1E);

/// Heroic fantasy on top of [base]: a night-purple hall, gold, and a serif
/// book font. Used by the dice and score tools.
ThemeData arcaneTheme(ThemeData base) {
  final scheme = ColorScheme.fromSeed(
    seedColor: arcaneGold,
    brightness: Brightness.dark,
  ).copyWith(primary: arcaneGold, onPrimary: arcaneNight, surface: arcaneNight);
  // A fresh theme from the dark scheme: copying [base] would keep colours
  // it derived from its own scheme, such as light chips.
  final theme = ThemeData(colorScheme: scheme, fontFamily: 'serif');
  return theme.copyWith(
    platform: base.platform,
    scaffoldBackgroundColor: arcaneNight,
    appBarTheme: const AppBarTheme(
      backgroundColor: arcaneNight,
      titleTextStyle: TextStyle(
        color: arcaneGold,
        fontFamily: 'serif',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: 2,
      ),
    ),
    textTheme: theme.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
  );
}
