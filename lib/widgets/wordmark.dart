import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The EZGIF logotype: "EZ" in white, "GIF" in the accent, with the sparkle
/// riding the top-right corner. Shared by the splash and the export screen so
/// the mark is identical wherever it appears.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.fontSize = 38, this.sparkle = true});

  final double fontSize;

  /// The sparkle is dropped where the mark sits inside tight chrome.
  final bool sparkle;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Text.rich(
          TextSpan(
            children: const <InlineSpan>[
              TextSpan(text: 'EZ'),
              TextSpan(text: 'GIF', style: TextStyle(color: AppColors.accentBright)),
            ],
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -fontSize * 0.026,
              height: 1.1,
            ),
          ),
        ),
        if (sparkle)
          Positioned(
            right: -fontSize * 0.42,
            top: -fontSize * 0.1,
            child: Icon(
              Icons.auto_awesome,
              size: fontSize * 0.4,
              color: AppColors.accentBright,
            ),
          ),
      ],
    );
  }
}
