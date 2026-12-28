import 'package:flutter/material.dart';

import '../models/quick_tool.dart';
import '../theme/app_theme.dart';
import 'tool_icons.dart';

/// Header art for a Quick Tool's source picker: the tool's own line icon,
/// drawn large on a soft purple field.
class ToolArtwork extends StatefulWidget {
  const ToolArtwork({super.key, required this.icon});

  final ToolIcon icon;

  @override
  State<ToolArtwork> createState() => _ToolArtworkState();
}

class _ToolArtworkState extends State<ToolArtwork> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF241A42), Color(0xFF11141A)],
        ),
      ),
      child: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, _) => CustomPaint(
            size: const Size.square(62),
            painter: ToolIconPainter(
              icon: widget.icon,
              t: Curves.easeInOut.transform(_controller.value),
              color: AppColors.accentBright,
            ),
          ),
        ),
      ),
    );
  }
}
