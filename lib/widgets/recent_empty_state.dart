import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import 'pressable_scale.dart';

/// Stands in for the Recent row until the user has exported something. Real
/// projects only — no sample artwork.
class RecentEmptyState extends StatelessWidget {
  const RecentEmptyState({super.key, required this.metrics, required this.onTap});

  final HomeMetrics metrics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.985,
      child: CustomPaint(
        painter: const _DashedBorderPainter(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.accentWash,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accentEdge),
                ),
                child: const Icon(Icons.add_rounded, size: 22, color: AppColors.accentBright),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'No GIFs yet',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: metrics.cardTitleSize,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'The GIFs you make land here, ready to reopen.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: metrics.cardSubSize,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final RRect box = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
      const Radius.circular(AppRadius.card),
    );
    canvas.drawRRect(box, Paint()..color = const Color(0xFF0E1116));

    final Path path = Path()..addRRect(box);
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x24FFFFFF);
    for (final ui.PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, (distance + 7).clamp(0, metric.length)),
          stroke,
        );
        distance += 12;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
