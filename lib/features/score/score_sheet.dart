import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';
import 'score_game.dart';

/// The game on paper: a row per round, a column per hero, totals below.
class ScoreSheet extends StatelessWidget {
  const ScoreSheet({super.key, required this.game, this.title, this.onDelete});

  final ScoreGame game;

  /// Which quest it is, when it is not the one on screen.
  final String? title;

  /// Deletes the quest; no button without it.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final rounds = game.sheet;
    final gold = textTheme.titleMedium?.copyWith(
      color: arcaneGold,
      fontWeight: FontWeight.w900,
    );
    final categories = game.categories;
    // What a round changes; the points of a category are just added up.
    String signed(int n) => n > 0 && categories.isEmpty ? '+$n' : '$n';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title case final title?) ...[
              Text(title, style: gold),
              const SizedBox(height: 4),
            ],
            Text(s.scoreSheet, style: textTheme.titleLarge),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 20,
                horizontalMargin: 8,
                columns: [
                  const DataColumn(label: SizedBox()),
                  for (final p in game.players)
                    DataColumn(
                      numeric: true,
                      label: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CatAvatar(look: CatLook.forIndex(p.cat), size: 28),
                          Text(p.name),
                        ],
                      ),
                    ),
                ],
                dataRowMinHeight: 40,
                // Cat and name; taller with large text.
                headingRowHeight:
                    36 + 30 * MediaQuery.textScalerOf(context).scale(1),
                rows: [
                  for (final (i, points) in rounds.indexed)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            categories.isNotEmpty
                                ? s.categoryName(categories[i])
                                : i + 1 == game.round && !game.finished
                                ? s.roundInProgress(i + 1)
                                : s.round(i + 1),
                          ),
                        ),
                        for (final p in points) DataCell(Text(signed(p))),
                      ],
                    ),
                  DataRow(
                    cells: [
                      DataCell(Text(s.sheetTotal, style: gold)),
                      for (final p in game.players)
                        DataCell(Text('${p.score}', style: gold)),
                    ],
                  ),
                ],
              ),
            ),
            if (onDelete case final onDelete?) ...[
              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: Text(s.deleteQuest),
                  onPressed: onDelete,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
