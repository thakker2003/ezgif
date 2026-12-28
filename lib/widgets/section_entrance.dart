import 'package:flutter/widgets.dart';

import '../utils/app_feedback.dart';

/// Staggered entrance for one Home section: fade in while sliding up ~10px.
///
/// All sections share a single controller in [HomeScreen]; [index] shifts this
/// section's slice of that timeline, giving roughly 80ms between sections.
class SectionEntrance extends StatelessWidget {
  const SectionEntrance({
    super.key,
    required this.index,
    required this.animation,
    required this.child,
  });

  final int index;
  final Animation<double> animation;
  final Widget child;

  static const int _sections = 4;
  static const double _slice = 0.55;

  @override
  Widget build(BuildContext context) {
    if (AppFeedback.motionReduced(context)) return child;

    final double begin = (index * (1 - _slice) / (_sections - 1)).clamp(0.0, 1.0);
    final Animation<double> curved = CurvedAnimation(
      parent: animation,
      curve: Interval(begin, begin + _slice, curve: Curves.easeOutCubic),
    );

    return AnimatedBuilder(
      animation: curved,
      builder: (BuildContext context, Widget? inner) {
        return Opacity(
          opacity: curved.value.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 11 * (1 - curved.value)), child: inner),
        );
      },
      child: child,
    );
  }
}
