import 'package:flutter/widgets.dart';

import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';

/// A section title with an optional trailing "See all" action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    required this.metrics,
    this.onSeeAll,
    this.seeAllLabel = 'See all',
  });

  final String title;
  final HomeMetrics metrics;
  final VoidCallback? onSeeAll;
  final String seeAllLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: metrics.headingH,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: metrics.sectionSize,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.45,
                height: 1.05,
              ),
            ),
          ),
          if (onSeeAll != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                AppFeedback.tap();
                onSeeAll!.call();
              },
              child: Padding(
                padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
                child: Text(
                  seeAllLabel,
                  style: TextStyle(
                    color: AppColors.accentBright,
                    fontSize: metrics.seeAllSize,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    height: 1.05,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
