import 'package:material_ui/material_ui.dart';

import '../dice/dice_page.dart';
import '../first_player/first_player_page.dart';
import '../score/score_page.dart';
import '../timer/timer_page.dart';
import '../../l10n/language_setting.dart';
import '../../l10n/strings.dart';
import '../../shared/update.dart';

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

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.language, this.newVersion});

  final LanguageSetting language;

  /// A newer release's number once known, or null: shown in a banner.
  final Future<String?>? newVersion;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Language names stay in their own language, so anyone finds theirs.
  static const _languages = {'en': 'English', 'fr': 'Français'};

  /// The largest text in the tool cards: a word must fit across one.
  static const _maxScale = 1.5;

  /// Later was tapped: no banner until the app starts again.
  bool _later = false;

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
            onSelected: (code) => widget.language.choose(Locale(code)),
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
      // The banner scrolls with the tools: on a short screen, pinned, it
      // would leave them no room.
      body: CustomScrollView(
        slivers: [
          if (!_later)
            SliverToBoxAdapter(
              child: FutureBuilder(
                future: widget.newVersion,
                builder: (context, snapshot) => snapshot.data == null
                    ? const SizedBox.shrink()
                    : _banner(context, snapshot.data!),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: _tools(context),
          ),
        ],
      ),
    );
  }

  /// A newer version is out: say so, with a way to get it.
  Widget _banner(BuildContext context, String version) {
    final strings = Strings.of(context);
    const tall = Size(0, 48);
    return MaterialBanner(
      leading: const Icon(Icons.system_update, size: 32),
      content: Text(
        strings.newVersion(version),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: tall),
          onPressed: () => setState(() => _later = true),
          child: Text(strings.later),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: tall),
          icon: const Icon(Icons.download),
          label: Text(strings.update),
          onPressed: Update.open,
        ),
      ],
    );
  }

  Widget _tools(BuildContext context) {
    final strings = Strings.of(context);
    return SliverGrid.count(
      crossAxisCount: 2,
      // Taller cards for larger text, so the names fit; the page scrolls.
      childAspectRatio:
          1 / MediaQuery.textScalerOf(context).scale(1).clamp(1, _maxScale),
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
              // Names grow up to half again, so a word still fits across a
              // card; they wrap to its width, and shrink only if still too
              // tall for it.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: _maxScale,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: LayoutBuilder(
                    builder: (context, box) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: Column(
                          children: [
                            Icon(tool.icon, size: 48),
                            const SizedBox(height: 12),
                            Text(
                              tool.name(strings),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
