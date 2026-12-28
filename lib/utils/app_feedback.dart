import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'app_settings.dart';

/// Haptics, toasts and the accessibility check for reduced motion, in one
/// place so every interaction responds the same way.
abstract final class AppFeedback {
  static void tap() {
    if (AppSettings.hapticsEnabled.value) HapticFeedback.lightImpact();
  }

  static void select() {
    if (AppSettings.hapticsEnabled.value) HapticFeedback.selectionClick();
  }

  static void warn() {
    if (AppSettings.hapticsEnabled.value) HapticFeedback.mediumImpact();
  }

  /// `true` when the platform asks us to keep motion to a minimum.
  static bool motionReduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Clean, single-line placeholder response for features that are not built.
  static void toast(
    BuildContext context,
    String message, {
    IconData icon = Icons.auto_awesome_outlined,
  }) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1900),
        content: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppColors.accentBright),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
