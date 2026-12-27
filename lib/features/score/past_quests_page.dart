import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_theme.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';
import 'past_quests.dart';
import 'score_game.dart';
import 'score_sheet.dart';
import 'undo_bar.dart';

/// Each hero's wins, then the past quests, of every game or of one. A quest
/// opens on its score sheet, where it can be deleted.
class PastQuestsPage extends StatefulWidget {
  const PastQuestsPage({
    super.key,
    required this.quests,
    required this.onChanged,
  });

  final PastQuests quests;

  /// Called after a quest is deleted, or brought back.
  final VoidCallback onChanged;

  @override
  State<PastQuestsPage> createState() => _PastQuestsPageState();
}

class _PastQuestsPageState extends State<PastQuestsPage> {
  /// A quest of the only game shown; null for all games.
  ScoreGame? _only;

  /// The page's own: its undo bar leaves with it.
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  void _delete(ScoreGame quest) {
    late final int place;
    setState(() => place = widget.quests.delete(quest));
    widget.onChanged();
    showUndoBar(
      context,
      _messenger.currentState!,
      Strings.of(context).questDeleted,
      leaves: true,
      onUndo: () {
        setState(() => widget.quests.restore(quest, place));
        widget.onChanged();
      },
    );
  }

  /// Opens the score sheet of [quest]. [context] is under the page's theme,
  /// which the sheet takes.
  Future<void> _open(BuildContext context, ScoreGame quest) async {
    final delete = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF221533),
      builder: (context) => ScoreSheet(
        game: quest,
        title: [_gameOf(context, quest), ?_dateOf(context, quest)].join(' · '),
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (mounted && (delete ?? false)) _delete(quest);
  }

  static String _gameOf(BuildContext context, ScoreGame quest) {
    final s = Strings.of(context);
    return s.questGame(quest) ?? s.unnamedGame;
  }

  static String? _dateOf(BuildContext context, ScoreGame quest) =>
      switch (quest.finishedAt) {
        null => null,
        final at => MaterialLocalizations.of(context).formatShortDate(at),
      };

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    key: _messenger,
    child: Theme(
      data: arcaneTheme(Theme.of(context)),
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final games = widget.quests.games;
    // All games again once the last quest of the only one is deleted.
    final only = games.where((g) => _only?.sameGame(g) ?? false).firstOrNull;
    final quests = widget.quests.of(only);
    final wins = PastQuests.wins(quests);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: textTheme.titleMedium?.copyWith(color: arcaneGold),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(s.records)),
      body: SafeArea(
        child: quests.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    s.noPastQuests,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: quests.length + 1,
                itemBuilder: (context, i) => i > 0
                    ? _questCard(context, quests[i - 1])
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (games.length > 1) _gameChips(s, games, only),
                          if (wins.isNotEmpty) ...[
                            heading(s.wins),
                            _winsRow(context, wins),
                          ],
                          heading(s.pastQuests),
                        ],
                      ),
              ),
      ),
    );
  }

  Widget _gameChips(Strings s, List<ScoreGame> games, ScoreGame? only) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 8,
          children: [
            for (final game in [null, ...games])
              ChoiceChip(
                // One of the players' own, as in the list of games.
                avatar: game?.ownName == null || game == only
                    ? null
                    : Icon(
                        Icons.bookmark,
                        color: arcaneGold,
                        semanticLabel: s.yourGame,
                      ),
                label: Text(
                  game == null
                      ? s.allGames
                      : s.questGame(game) ?? s.unnamedGame,
                ),
                selected: game == only,
                onSelected: (_) => setState(() => _only = game),
              ),
          ],
        ),
      );

  Widget _winsRow(BuildContext context, List<HeroWins> wins) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      alignment: WrapAlignment.spaceEvenly,
      runSpacing: 16,
      children: [
        for (final hero in wins)
          Semantics(
            container: true,
            label: s.heroWins(hero.name, hero.wins, hero.played),
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 88, maxWidth: 176),
              child: Column(
                children: [
                  CatAvatar(
                    look: CatLook.forIndex(hero.cat),
                    crowned: hero.wins > 0 && hero.wins == wins.first.wins,
                  ),
                  Text(hero.name, textAlign: TextAlign.center),
                  Text(
                    '${hero.wins}',
                    style: textTheme.headlineSmall?.copyWith(color: arcaneGold),
                  ),
                  Text(s.winsOutOf(hero.played), style: textTheme.bodySmall),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _questCard(BuildContext context, ScoreGame quest) {
    final winners = [for (final i in quest.winners) quest.players[i]];
    return Card(
      color: const Color(0xFF2A1A3E),
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => unawaited(_open(context, quest)),
        leading: Semantics(
          label: Strings.of(context).triumph([for (final p in winners) p.name]),
          // One winner, or up to four tied ones in a square.
          child: SizedBox(
            width: 48,
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final p in winners.take(4))
                  CatAvatar(
                    look: CatLook.forIndex(p.cat),
                    size: winners.length == 1 ? 44 : 24,
                    crowned: true,
                  ),
              ],
            ),
          ),
        ),
        title: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(_gameOf(context, quest)),
            if (_dateOf(context, quest) case final date?)
              Text(date, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        subtitle: Text(
          [
            for (final i in quest.ranking())
              '${quest.players[i].name} ${quest.players[i].score}',
          ].join(' · '),
        ),
      ),
    );
  }
}
