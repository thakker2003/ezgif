import 'package:flutter/widgets.dart';

import '../utils/app_feedback.dart';

/// Wraps a card in the iOS press feel: a small scale-down on touch, a spring
/// back on release, and one light haptic per tap.
///
/// Also forwards long-press start/end so a card can animate while held (used
/// by the Live Photo preview).
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onHoldStart,
    this.onHoldEnd,
    this.pressedScale = 0.975,
    this.haptic = true,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onHoldStart;
  final VoidCallback? onHoldEnd;
  final double pressedScale;
  final bool haptic;
  final HitTestBehavior behavior;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 260),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press() {
    if (AppFeedback.motionReduced(context)) return;
    _controller.animateTo(1, duration: const Duration(milliseconds: 100), curve: Curves.easeOut);
  }

  void _release() {
    if (AppFeedback.motionReduced(context)) {
      _controller.value = 0;
      return;
    }
    // easeOutBack undershoots past zero, which reads as a gentle spring back.
    _controller.animateBack(
      0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
    );
  }

  void _handleTap() {
    if (widget.haptic) AppFeedback.tap();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      onTap: widget.onTap == null ? null : _handleTap,
      onLongPressStart: widget.onHoldStart == null
          ? null
          : (_) {
              if (widget.haptic) AppFeedback.select();
              widget.onHoldStart!.call();
            },
      onLongPressEnd: widget.onHoldEnd == null ? null : (_) => widget.onHoldEnd!.call(),
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              AppFeedback.select();
              widget.onLongPress!.call();
            },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final double t = Curves.easeOut.transform(_controller.value.clamp(0.0, 1.0));
          final double scale = 1 - (1 - widget.pressedScale) * t;
          return Transform.scale(scale: scale, child: child);
        },
        child: widget.child,
      ),
    );
  }
}
