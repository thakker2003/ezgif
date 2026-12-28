import 'package:flutter/material.dart';

/// App-wide page transition: the incoming page fades up and settles from 97%,
/// while the page behind it eases back slightly. Softer than a stock iOS push
/// and consistent everywhere, including the modal-feeling editor.
class PremiumPageRoute<T> extends PageRoute<T> {
  PremiumPageRoute({required this.builder, this.opaque = true, super.settings});

  final WidgetBuilder builder;

  @override
  final bool opaque;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final bool reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) return child;

    // easeOutQuint decelerates for longer than easeOutCubic, so the page
    // settles instead of arriving.
    final Animation<double> curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutQuint,
      reverseCurve: Curves.easeInCubic,
    );
    final Animation<double> exit = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutQuint,
    );

    return FadeTransition(
      // The fade runs ahead of the movement so the page is legible before it
      // has finished settling.
      opacity: CurvedAnimation(parent: animation, curve: const Interval(0, 0.7)),
      child: AnimatedBuilder(
        animation: exit,
        builder: (BuildContext context, Widget? inner) => Transform.scale(
          scale: 1 - 0.02 * exit.value,
          child: Opacity(opacity: 1 - 0.25 * exit.value, child: inner),
        ),
        child: AnimatedBuilder(
          animation: curved,
          builder: (BuildContext context, Widget? inner) => Transform.scale(
            scale: 0.97 + 0.03 * curved.value,
            child: Transform.translate(offset: Offset(0, 16 * (1 - curved.value)), child: inner),
          ),
          child: child,
        ),
      ),
    );
  }
}
