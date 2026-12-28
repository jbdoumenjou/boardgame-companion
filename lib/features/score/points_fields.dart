import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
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
  late final _fields = [
    for (var i = 0; i < widget.players.length; i++)
      (text: TextEditingController(text: widget.typed[i]), focus: FocusNode()),
  ];

  @override
  void initState() {
    super.initState();
    // Asked for at once, and not by autofocus: these fields may take the
    // place of others, one of which still has the focus.
    _fields.first.focus.requestFocus();
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.text.dispose();
      field.focus.dispose();
    }
    super.dispose();
  }

  void _type(int player, String text) {
    widget.typed[player] = text;
    widget.onChanged();
  }

  /// Puts a minus sign before the points of [player], or takes it away.
  void _changeSign(int player) {
    final field = _fields[player];
    final text = field.text.text;
    final changed = text.startsWith('-') ? text.substring(1) : '-$text';
    field.text.value = TextEditingValue(
      text: changed,
      selection: TextSelection.collapsed(offset: changed.length),
    );
    field.focus.requestFocus();
    _type(player, changed);
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.players.length - 1;
    // The number keyboard of an iPhone has no minus sign.
    final signButton = defaultTargetPlatform == TargetPlatform.iOS;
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
                  child: TextField(
                    controller: _fields[i].text,
                    focusNode: _fields[i].focus,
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
                      suffixIcon: signButton
                          ? IconButton(
                              icon: const ExcludeSemantics(
                                child: Text(
                                  '±',
                                  style: TextStyle(fontSize: 26),
                                ),
                              ),
                              tooltip: Strings.of(context).changeSign(p.name),
                              onPressed: () => _changeSign(i),
                            )
                          : null,
                    ),
                    onChanged: (text) => _type(i, text),
                    // To the next hero, and not to the button in between.
                    onEditingComplete: i == last
                        ? null
                        : _fields[i + 1].focus.requestFocus,
                    onSubmitted: (_) {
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
