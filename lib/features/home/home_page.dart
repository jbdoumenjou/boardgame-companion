import 'package:material_ui/material_ui.dart';

import '../dice/dice_page.dart';
import '../first_player/first_player_page.dart';

/// A tool available from the home screen.
class Tool {
  const Tool({required this.name, required this.icon, required this.builder});

  final String name;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Add new helpers (dice, scoring, timers...) to this list.
final tools = <Tool>[
  Tool(
    name: 'First player',
    icon: Icons.touch_app,
    builder: (_) => const FirstPlayerPage(),
  ),
  Tool(name: 'Dice', icon: Icons.casino, builder: (_) => const DicePage()),
];

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Boardgame Companion')),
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
                      tool.name,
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
