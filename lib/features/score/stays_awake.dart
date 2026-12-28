import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../timer/alarm.dart';

/// Keeps the phone's screen on while [child] is shown, as it lies on the
/// table and is used once per turn. To spare the battery, the screen may
/// turn off again once nobody has used the app for [patience].
class StaysAwake extends StatefulWidget {
  const StaysAwake({super.key, required this.child});

  static const patience = Duration(minutes: 10);

  final Widget child;

  @override
  State<StaysAwake> createState() => _StaysAwakeState();
}

class _StaysAwakeState extends State<StaysAwake> {
  Timer? _patience;

  // Browsers let the screen turn off once the page is hidden: asked again
  // when it comes back.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _sleep, onShow: _wake);
    // Every touch in the app, those on a sheet above the screen too. A screen
    // reader's taps are no touches: they come as actions.
    GestureBinding.instance.pointerRouter.addGlobalRoute(_touched);
    SemanticsBinding.instance.addSemanticsActionListener(_acted);
    _wake();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_touched);
    SemanticsBinding.instance.removeSemanticsActionListener(_acted);
    _lifecycle.dispose();
    _sleep();
    super.dispose();
  }

  void _touched(PointerEvent event) {
    if (event is PointerDownEvent) _wake();
  }

  void _acted(SemanticsActionEvent _) => _wake();

  void _wake() {
    if (_patience == null) Alarm.keepAwake(true);
    _patience?.cancel();
    _patience = Timer(StaysAwake.patience, _sleep);
  }

  void _sleep() {
    if (_patience == null) return;
    _patience!.cancel();
    _patience = null;
    Alarm.keepAwake(false);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
