import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';
import 'games.dart';
import 'points_fields.dart';
import 'score_game.dart';

/// The picture and colour of a category, after the cards of the game.
(IconData, Color) _lookOf(ScoreCategory category) => switch (category) {
  ScoreCategory.military => (Icons.shield, const Color(0xFFE5645A)),
  ScoreCategory.treasury => (Icons.paid, arcaneGold),
  ScoreCategory.wonder => (Icons.account_balance, const Color(0xFFD9B99B)),
  ScoreCategory.civilian => (Icons.location_city, const Color(0xFF6FA8FF)),
  ScoreCategory.science => (Icons.science, const Color(0xFF6CCB7F)),
  ScoreCategory.commerce => (Icons.storefront, const Color(0xFFFFE27A)),
  ScoreCategory.guilds => (Icons.groups, const Color(0xFFC08BFF)),
};

/// The sheet of a game scored by categories: a row for each, a column per
/// hero in table order, totals below. The rows counted, and the next one,
/// open with [onTap].
class CategorySheet extends StatelessWidget {
  const CategorySheet({super.key, required this.game, required this.onTap});

  final ScoreGame game;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final players = game.players;
    final sheet = game.sheet;
    double scaled(double size) => MediaQuery.textScalerOf(context).scale(size);
    return LayoutBuilder(
      builder: (context, space) {
        final names = scaled(90) + 13;
        final icons = (space.maxWidth - names - 26) / players.length >= 40;
        final label = names + (icons ? 26 : 0);
        // As wide as fits, up to 54. A big party or large text scrolls.
        final column = max(
          scaled(28),
          min(54.0, (space.maxWidth - label) / players.length),
        );
        final width = max(space.maxWidth, label + column * players.length);
        final size = column < 40 ? 15.0 : 18.0;

        Widget row(Widget name, List<Widget> cells) => Row(
          children: [
            Expanded(child: name),
            for (final cell in cells)
              SizedBox(
                width: column,
                child: Center(child: cell),
              ),
          ],
        );
        Widget number(int n, [TextStyle? style]) => FittedBox(
          child: Text('$n', style: TextStyle(fontSize: size).merge(style)),
        );
        Widget name(String text, [TextStyle? style]) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            text,
            style: TextStyle(fontSize: column < 40 ? 14 : 16).merge(style),
          ),
        );

        Widget category(int i, ScoreCategory category) {
          final (icon, color) = _lookOf(category);
          final next = i == sheet.length;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Semantics(
              label: s.sheetRow(s.categoryName(category), [
                if (i < sheet.length)
                  for (final (hero, n) in sheet[i].indexed)
                    (players[hero].name, n),
              ]),
              excludeSemantics: true,
              button: i <= sheet.length,
              onTap: i <= sheet.length ? () => onTap(i) : null,
              container: true,
              child: Material(
                color: next ? const Color(0xFF4A3530) : const Color(0x66221533),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: next ? arcaneGold : Colors.white12),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: i <= sheet.length ? () => onTap(i) : null,
                  child: SizedBox(
                    height: max(50, scaled(34)),
                    child: row(
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 34,
                            margin: const EdgeInsets.only(left: 4, right: 5),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          if (icons) ...[
                            Icon(icon, size: 20, color: color),
                            const SizedBox(width: 6),
                          ],
                          Flexible(child: name(s.categoryName(category))),
                        ],
                      ),
                      [
                        for (final (hero, _) in players.indexed)
                          i < sheet.length
                              ? number(sheet[i][hero])
                              : const Text(
                                  '·',
                                  style: TextStyle(color: Colors.white54),
                                ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        const gold = TextStyle(color: arcaneGold, fontWeight: FontWeight.w900);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                // Every row says its heroes.
                ExcludeSemantics(
                  child: row(const SizedBox(), [
                    for (final p in players)
                      Column(
                        children: [
                          CatAvatar(
                            look: CatLook.forIndex(p.cat),
                            size: min(40, column - 6),
                          ),
                          Text(
                            p.name,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            // Large text grows as far as the column does.
                            textScaler: MediaQuery.textScalerOf(context)
                                .clamp(maxScaleFactor: max(1, column / 40)),
                            style: TextStyle(fontSize: column < 40 ? 11 : 14),
                          ),
                        ],
                      ),
                  ]),
                ),
                const SizedBox(height: 8),
                for (final (i, c) in game.categories.indexed) category(i, c),
                const Divider(color: arcaneGold),
                Semantics(
                  label: s.sheetRow(s.sheetTotal, [
                    for (final p in players) (p.name, p.score),
                  ]),
                  excludeSemantics: true,
                  container: true,
                  child: row(
                    Padding(
                      padding: const EdgeInsets.only(left: 13),
                      child: name(s.sheetTotal, gold),
                    ),
                    [
                      for (final p in players)
                        number(p.score, gold.copyWith(fontSize: size + 2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Everyone's points for a category of [game], then for the ones after it.
/// One already counted is only corrected.
class CategoryEntry extends StatefulWidget {
  const CategoryEntry({
    super.key,
    required this.game,
    required this.category,
    required this.typed,
    required this.onTyped,
    required this.onFile,
  });

  final ScoreGame game;

  /// The first one shown, from 0.
  final int category;

  /// What is typed, by hero: [onFile] empties it for the next category.
  final Map<int, String> typed;

  /// Called each time [typed] changes.
  final VoidCallback onTyped;

  /// Files everyone's points for a category.
  final void Function(int category, List<int> points) onFile;

  @override
  State<CategoryEntry> createState() => _CategoryEntryState();
}

class _CategoryEntryState extends State<CategoryEntry> {
  late int _category = widget.category;
  late final bool _correcting = _category < widget.game.sheet.length;

  bool get _last =>
      _correcting || _category == widget.game.categories.length - 1;

  void _file() {
    if (!PointsFields.ready(widget.typed)) return;
    final last = _last;
    widget.onFile(
      _category,
      PointsFields.points(widget.typed, widget.game.players.length),
    );
    last ? Navigator.pop(context) : setState(() => _category++);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final categories = widget.game.categories;
    final category = categories[_category];
    final (icon, color) = _lookOf(category);
    final textTheme = Theme.of(context).textTheme;
    final file = PointsFields.ready(widget.typed) ? _file : null;
    // Scrolls above the keyboard, like the score pad.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        // Each category starts at its top.
        key: ValueKey(category),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Read aloud as it changes, since the fields look the same.
            Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: color, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.categoryName(category),
                          style: textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        s.stepOf(_category + 1, categories.length),
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(s.categoryHint(category), style: textTheme.bodyMedium),
                ],
              ),
            ),
            PointsFields(
              players: widget.game.players,
              typed: widget.typed,
              onChanged: () {
                setState(() {});
                widget.onTyped();
              },
              onDone: _file,
            ),
            const SizedBox(height: 16),
            if (_last)
              FilledButton.icon(
                icon: const Icon(Icons.check),
                label: Text(_correcting ? s.saveGame : s.seeSheet),
                onPressed: file,
              )
            else
              FilledButton.icon(
                icon: const Icon(Icons.arrow_forward),
                iconAlignment: IconAlignment.end,
                label: Text(
                  s.nextCategory(s.categoryName(categories[_category + 1])),
                ),
                onPressed: file,
              ),
          ],
        ),
      ),
    );
  }
}
