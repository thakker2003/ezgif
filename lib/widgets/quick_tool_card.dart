import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/quick_tool.dart';
import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';
import 'pressable_scale.dart';
import 'tool_icons.dart';

/// A calm, icon-led utility card. Less visually dominant than Create GIF:
/// no artwork, just a line icon that animates once on tap.
class QuickToolCard extends StatefulWidget {
  const QuickToolCard({
    super.key,
    required this.tool,
    required this.metrics,
    required this.height,
    required this.onTap,
    this.compact = false,
  });

  final QuickTool tool;
  final HomeMetrics metrics;
  final double height;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<QuickToolCard> createState() => _QuickToolCardState();
}

class _QuickToolCardState extends State<QuickToolCard> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!AppFeedback.motionReduced(context)) _controller.forward(from: 0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final HomeMetrics m = widget.metrics;
    final double iconSize = widget.compact ? 24 : m.toolIconSize;

    return Semantics(
      button: true,
      label: '${widget.tool.title}. ${widget.tool.subtitle}',
      child: PressableScale(
        onTap: _handleTap,
        child: Container(
          height: widget.height,
          decoration: AppDecorations.card(),
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: m.toolPadV),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // The icon is the flexible part: the label always gets the room
              // it needs, and the glyph gives way on very short screens.
              Flexible(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    final double side = math.min(iconSize, c.maxHeight);
                    return AnimatedBuilder(
                      animation: _controller,
                      builder: (BuildContext context, _) {
                        // One tap = a single out-and-back gesture.
                        final double t = math.sin(math.pi * _controller.value);
                        return CustomPaint(
                          size: Size.square(side),
                          painter: ToolIconPainter(
                            icon: widget.tool.icon,
                            t: t,
                            color: Color.lerp(const Color(0xFFEDE9FE), AppColors.accentBright, t)!,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              SizedBox(height: m.toolGap),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    widget.tool.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: m.toolTitleSize,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.35,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Long labels such as "Change dimensions" shrink a hair
                  // rather than truncating.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.tool.subtitle,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: m.toolSubSize,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.15,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
