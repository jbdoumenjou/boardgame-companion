import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dice_cup.dart';
import 'die_face.dart';

/// Rolls any number of identical dice. The display suits every kind of game:
/// the total for board games, pips on a d6, gold highest face and red 1 for
/// role-playing games, held dice for Yahtzee-like games, and a count per face
/// for dice pools.
class DicePage extends StatefulWidget {
  const DicePage({super.key, this.random});

  /// Defaults to a cryptographically secure generator; tests pass a seed.
  final Random? random;

  @override
  State<DicePage> createState() => _DicePageState();
}

class _DicePageState extends State<DicePage>
    with SingleTickerProviderStateMixin {
  late final DiceCup _cup = DiceCup(random: widget.random ?? Random.secure());
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  )..addListener(() => setState(() {}));

  /// The dice that changed in the last roll; they shake.
  Set<int> _rolled = {};

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _roll() {
    setState(() => _rolled = _cup.roll().toSet());
    HapticFeedback.mediumImpact();
    _shake.forward(from: 0);
  }

  void _setCount(int count) => setState(() => _cup.count = count);

  void _setSides(int sides) => setState(() => _cup.sides = sides);

  void _toggleHold(int index) => setState(() => _cup.toggleHold(index));

  String get _rollLabel {
    if (!_cup.hasRolled) return 'Roll';
    final n = _cup.rollingCount;
    if (n == 0) return 'All dice held';
    if (n == _cup.count) return 'Roll again';
    return 'Reroll $n ${n == 1 ? 'die' : 'dice'}';
  }

  double get _dieSize => switch (_cup.count) {
    1 => 160,
    <= 4 => 88,
    <= 9 => 72,
    _ => 56,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dice')),
      body: SafeArea(
        child: Column(
          children: [
            _setup(context),
            const Divider(height: 1),
            Expanded(child: _results(context)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 64,
                child: FilledButton.icon(
                  icon: const Icon(Icons.casino),
                  label: Text(_rollLabel, style: const TextStyle(fontSize: 20)),
                  onPressed: _cup.rollingCount == 0 ? null : _roll,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final count = _cup.count;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.remove),
                tooltip: 'Fewer dice',
                onPressed: count > DiceCup.minCount
                    ? () => _setCount(count - 1)
                    : null,
              ),
              SizedBox(
                width: 120,
                child: Text(
                  '$count ${count == 1 ? 'die' : 'dice'}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add),
                tooltip: 'More dice',
                onPressed: count < DiceCup.maxCount
                    ? () => _setCount(count + 1)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final sides in DiceCup.sidesOptions)
                ChoiceChip(
                  label: Text('d$sides'),
                  selected: _cup.sides == sides,
                  onSelected: (_) => _setSides(sides),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (!_cup.hasRolled) {
      return Center(
        child: Text(
          'Choose your dice, then tap Roll',
          style: textTheme.titleMedium?.copyWith(color: Colors.white70),
        ),
      );
    }
    final many = _cup.count > 1;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (many)
            Semantics(
              label: 'Total ${_cup.total}',
              excludeSemantics: true,
              child: Column(
                children: [
                  Text('Total', style: textTheme.titleMedium),
                  Text(
                    '${_cup.total}',
                    style: textTheme.displayLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (i, value) in _cup.values.indexed) _die(i, value),
            ],
          ),
          if (_cup.count >= 3) ...[
            const SizedBox(height: 20),
            Text('By value', style: textTheme.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (:face, :count) in _cup.byFace)
                  Chip(label: Text('$face × $count')),
              ],
            ),
          ],
          if (many) ...[
            const SizedBox(height: 16),
            Text(
              'Tap a die to keep it for the next roll',
              style: textTheme.bodySmall?.copyWith(color: Colors.white60),
            ),
          ],
        ],
      ),
    );
  }

  Widget _die(int index, int value) {
    final held = _cup.isHeld(index);
    final t = _shake.value;
    final shaking = _rolled.contains(index) && _shake.isAnimating;
    final face = DieFace(
      value: value,
      sides: _cup.sides,
      size: _dieSize,
      held: held,
    );
    return Semantics(
      label: 'Die ${index + 1}: $value${held ? ', kept' : ''}',
      button: _cup.count > 1,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _cup.count > 1 ? () => _toggleHold(index) : null,
        child: Transform.rotate(
          angle: shaking ? 0.35 * sin(t * pi * 4) * (1 - t) : 0,
          child: face,
        ),
      ),
    );
  }
}
