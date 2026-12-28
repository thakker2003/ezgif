import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../models/quick_tool.dart';

/// Hand-drawn line icons for the quick tools, so each one can animate on tap:
/// the compress lines close in, the crop corners breathe, the gauge needle
/// sweeps. [t] runs 0 → 1 → 0 over a single tap.
class ToolIconPainter extends CustomPainter {
  const ToolIconPainter({required this.icon, required this.t, required this.color});

  final ToolIcon icon;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    Offset at(double x, double y) => Offset(x * s, y * s);

    switch (icon) {
      case ToolIcon.compress:
        final double drop = 0.055 * t;
        final double close = 0.035 * t;
        // Arrow driving down onto the stacked lines.
        canvas.drawLine(at(0.5, 0.08 + drop), at(0.5, 0.44 + drop), p);
        canvas.drawLine(at(0.33, 0.30 + drop), at(0.5, 0.46 + drop), p);
        canvas.drawLine(at(0.67, 0.30 + drop), at(0.5, 0.46 + drop), p);
        canvas.drawLine(at(0.17, 0.63 - close * 0.4), at(0.83, 0.63 - close * 0.4), p);
        canvas.drawLine(at(0.26, 0.84 - close), at(0.74, 0.84 - close), p);
      case ToolIcon.resize:
      case ToolIcon.crop:
        // Crop frame whose corners pull inward.
        final double d = 0.05 * t;
        canvas.drawLine(at(0.28 + d, 0.10), at(0.28 + d, 0.72 - d), p);
        canvas.drawLine(at(0.28 + d, 0.72 - d), at(0.90, 0.72 - d), p);
        canvas.drawLine(at(0.10, 0.28 + d), at(0.72 - d, 0.28 + d), p);
        canvas.drawLine(at(0.72 - d, 0.28 + d), at(0.72 - d, 0.90), p);
      case ToolIcon.speed:
        final Offset c = at(0.5, 0.52);
        final double r = s * 0.40;
        canvas.drawCircle(c, r, p);
        final double angle = math.pi * (-0.78 + 0.5 * t);
        canvas.drawLine(c, c + Offset(math.cos(angle), math.sin(angle)) * (r * 0.66), p);
        canvas.drawCircle(c, s * 0.045, Paint()..color = color);
      case ToolIcon.reverse:
        final Rect arc = Rect.fromCircle(center: at(0.5, 0.52), radius: s * 0.36);
        canvas.drawArc(arc, math.pi * 0.9, math.pi * 1.25, false, p);
        final Offset head = at(0.5 - 0.36 * math.cos(0.35), 0.52 - 0.36);
        canvas.drawLine(head, head + Offset(s * 0.14, -s * 0.10), p);
        canvas.drawLine(head, head + Offset(s * 0.14, s * 0.11), p);
      case ToolIcon.loop:
        final Rect r = Rect.fromLTRB(s * 0.14, s * 0.20, s * 0.86, s * 0.84);
        canvas.drawArc(r, -math.pi * 0.9, math.pi * 1.7, false, p);
        canvas.drawLine(at(0.74, 0.16), at(0.86, 0.27), p);
        canvas.drawLine(at(0.72, 0.34), at(0.86, 0.27), p);
      case ToolIcon.text:
        canvas.drawLine(at(0.16, 0.22), at(0.84, 0.22), p);
        canvas.drawLine(at(0.5, 0.22), at(0.5, 0.86), p);
      case ToolIcon.frames:
        for (int i = 0; i < 3; i++) {
          final double x = 0.13 + i * 0.28;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x * s, s * 0.26, s * 0.22, s * 0.48),
              Radius.circular(s * 0.05),
            ),
            p,
          );
        }
    }
  }

  @override
  bool shouldRepaint(ToolIconPainter old) => old.t != t || old.icon != icon || old.color != color;
}
