import 'package:material_ui/material_ui.dart';

import '../dice/dice_page.dart';
import '../first_player/first_player_page.dart';
import '../score/score_page.dart';
import '../timer/timer_page.dart';
import '../../l10n/language_setting.dart';
import '../../l10n/strings.dart';

/// A tool available from the home screen.
class Tool {
  const Tool({required this.name, required this.icon, required this.builder});

  /// The tool's name in the current language.
  final String Function(Strings) name;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Add new helpers (dice, scoring, timers...) to this list.
final tools = <Tool>[
  Tool(
    name: (s) => s.firstPlayer,
    icon: Icons.touch_app,
    builder: (_) => const FirstPlayerPage(),
  ),
  Tool(
    name: (s) => s.dice,
    icon: Icons.casino,
    builder: (_) => const DicePage(),
  ),
  Tool(
    name: (s) => s.scores,
    icon: Icons.emoji_events,
    builder: (_) => const ScorePage(),
  ),
  Tool(
    name: (s) => s.sandTimer,
    icon: Icons.hourglass_bottom,
    builder: (_) => const TimerPage(),
  ),
];

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.language});

  final LanguageSetting language;

  /// Language names stay in their own language, so anyone finds theirs.
  static const _languages = {'en': 'English', 'fr': 'Français'};

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final current = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Boardgame Companion'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.translate),
            tooltip: strings.language,
            onSelected: (code) => language.choose(Locale(code)),
            itemBuilder: (_) => [
              for (final MapEntry(key: code, value: name) in _languages.entries)
                CheckedPopupMenuItem(
                  value: code,
                  checked: code == current,
                  child: Text(name),
                ),
            ],
          ),
        ],
      ),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(16),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        children: [
          for (final tool in tools)
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: tool.builder)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(tool.icon, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      tool.name(strings),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
