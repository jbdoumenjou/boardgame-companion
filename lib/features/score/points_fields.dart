import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/cat_art.dart';
import 'score_game.dart';

/// A number field per hero, in table order. What is typed goes to [typed],
/// by hero.
class PointsFields extends StatefulWidget {
  const PointsFields({
    super.key,
    required this.players,
    required this.typed,
    required this.onChanged,
    required this.onDone,
  });

  final List<Player> players;
  final Map<int, String> typed;
  final VoidCallback onChanged;

  /// The keyboard's button on the last field.
  final VoidCallback onDone;

  /// Whether [typed] can be filed. Heroes left empty score 0, but not all
  /// of them. A lone minus sign is a number still being typed.
  static bool ready(Map<int, String> typed) {
    final texts = typed.values.where((text) => text.isNotEmpty);
    return texts.isNotEmpty && texts.every((t) => int.tryParse(t) != null);
  }

  /// The points in [typed] of [count] heroes.
  static List<int> points(Map<int, String> typed, int count) => [
    for (var i = 0; i < count; i++) int.tryParse(typed[i] ?? '') ?? 0,
  ];

  @override
  State<PointsFields> createState() => _PointsFieldsState();
}

class _PointsFieldsState extends State<PointsFields> {
  // Asked for at once, and not by autofocus: these fields may take the
  // place of others, one of which still has the focus.
  final _first = FocusNode()..requestFocus();

  @override
  void dispose() {
    _first.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.players.length - 1;
    return Column(
      children: [
        for (final (i, p) in widget.players.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                CatAvatar(look: CatLook.forIndex(p.cat), size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: widget.typed[i],
                    focusNode: i == 0 ? _first : null,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d{0,6}')),
                    ],
                    textInputAction: i == last
                        ? TextInputAction.done
                        : TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: p.name,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (text) {
                      widget.typed[i] = text;
                      widget.onChanged();
                    },
                    onFieldSubmitted: (_) {
                      if (i == last) widget.onDone();
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
