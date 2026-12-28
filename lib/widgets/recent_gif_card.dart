import 'dart:io';

import 'package:flutter/material.dart';

import '../models/recent_gif.dart';
import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';
import 'pressable_scale.dart';

/// A recent project: thumbnail with a GIF badge, duration, a subtle overflow
/// affordance, then the project name and date.
///
/// Only the card that is currently "previewing" animates — the rest stay still
/// so the screen never turns into a wall of movement.
class RecentGifCard extends StatefulWidget {
  const RecentGifCard({
    super.key,
    required this.gif,
    required this.metrics,
    required this.height,
    required this.previewing,
    required this.onTap,
    required this.onMenu,
  });

  final RecentGif gif;
  final HomeMetrics metrics;
  final double height;
  final bool previewing;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  State<RecentGifCard> createState() => _RecentGifCardState();
}

class _RecentGifCardState extends State<RecentGifCard> with SingleTickerProviderStateMixin {
  late final AnimationController _preview = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPreview());
  }

  @override
  void didUpdateWidget(RecentGifCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.previewing != widget.previewing) _syncPreview();
  }

  void _syncPreview() {
    if (!mounted) return;
    if (widget.gif.isExported) {
      _preview.value = 0;
      return;
    }
    if (widget.previewing && !AppFeedback.motionReduced(context)) {
      _preview.repeat(reverse: true);
    } else {
      _preview.stop();
      _preview.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final HomeMetrics m = widget.metrics;
    final double moreSize = (m.colW * 0.22).clamp(24.0, 29.0);

    return Semantics(
      button: true,
      label: '${widget.gif.title}, ${widget.gif.dateLabel}, ${widget.gif.duration}',
      child: PressableScale(
        onTap: widget.onTap,
        onLongPress: widget.onMenu,
        child: SizedBox(
          height: widget.height,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card - 2),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      AnimatedBuilder(
                        animation: _preview,
                        builder: (BuildContext context, Widget? child) {
                          final double t = Curves.easeInOut.transform(_preview.value);
                          return Transform.scale(
                            scale: 1 + 0.055 * t,
                            alignment: Alignment(0, -0.2 + 0.2 * t),
                            child: child,
                          );
                        },
                        child: widget.gif.isExported
                            ? Image.file(
                                File(widget.gif.filePath!),
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                                gaplessPlayback: true,
                              )
                            : Image.asset(
                                widget.gif.thumbnail,
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                              ),
                      ),
                      Positioned(
                        top: 7,
                        right: 7,
                        child: _Badge(
                          label: 'GIF',
                          fontSize: m.badgeSize,
                          weight: FontWeight.w700,
                          spacing: 0.4,
                        ),
                      ),
                      Positioned(
                        left: 7,
                        bottom: 7,
                        child: _Badge(
                          label: widget.gif.duration,
                          fontSize: m.badgeSize,
                          weight: FontWeight.w600,
                          spacing: 0.1,
                        ),
                      ),
                      Positioned(
                        right: 7,
                        bottom: 7,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            AppFeedback.select();
                            widget.onMenu();
                          },
                          child: Container(
                            width: moreSize,
                            height: moreSize,
                            decoration: BoxDecoration(
                              color: AppColors.glassSoft,
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0x1FFFFFFF)),
                            ),
                            child: Icon(
                              Icons.more_horiz_rounded,
                              size: moreSize * 0.6,
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: m.recentLabelGap),
              Text(
                widget.gif.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: m.cardTitleSize,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.35,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.gif.dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: m.cardSubSize,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.fontSize,
    required this.weight,
    required this.spacing,
  });

  final String label;
  final double fontSize;
  final FontWeight weight;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(AppRadius.badge),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: weight,
          letterSpacing: spacing,
          height: 1.1,
        ),
      ),
    );
  }
}
