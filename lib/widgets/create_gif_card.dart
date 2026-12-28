import 'package:flutter/material.dart';

import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import 'pressable_scale.dart';

/// Shared shell for the three image-led "Create GIF" cards: artwork on top,
/// a two-line label and a chevron affordance underneath.
class CreateGifCard extends StatelessWidget {
  const CreateGifCard({
    super.key,
    required this.metrics,
    required this.height,
    required this.title,
    required this.subtitle,
    required this.preview,
    required this.onTap,
    this.heroTag,
    this.onHoldStart,
    this.onHoldEnd,
    this.semanticLabel,
  });

  final HomeMetrics metrics;
  final double height;
  final String title;
  final String subtitle;
  final Widget preview;
  final VoidCallback onTap;

  /// Shared with the source picker so the card expands into it.
  final String? heroTag;
  final VoidCallback? onHoldStart;
  final VoidCallback? onHoldEnd;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final double inset = metrics.cardInset;

    return Semantics(
      button: true,
      label: semanticLabel ?? '$title $subtitle',
      child: PressableScale(
        onTap: onTap,
        onHoldStart: onHoldStart,
        onHoldEnd: onHoldEnd,
        child: Container(
          height: height,
          decoration: AppDecorations.card(),
          padding: EdgeInsets.all(inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.image - 1),
                  child: heroTag == null
                      ? preview
                      : Hero(
                          tag: heroTag!,
                          createRectTween: (Rect? begin, Rect? end) =>
                              MaterialRectCenterArcTween(begin: begin, end: end),
                          child: preview,
                        ),
                ),
              ),
              SizedBox(height: metrics.cardLabelGap),
              Padding(
                padding: const EdgeInsets.only(left: 2, right: 1, bottom: 1),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // "Live Photo" shrinks a hair on narrow phones
                          // instead of truncating to "Live Ph…".
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              title,
                              maxLines: 1,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: metrics.cardTitleSize,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.35,
                                height: 1.15,
                              ),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: metrics.cardSubSize,
                              fontWeight: FontWeight.w400,
                              letterSpacing: -0.2,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: (metrics.cardTitleSize + 4).clamp(16.0, 21.0),
                      color: AppColors.textTertiary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
