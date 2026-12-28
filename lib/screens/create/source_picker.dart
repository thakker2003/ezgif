import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/media/media_gateway.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/pressable_scale.dart';

/// The presentation layer a card expands into.
///
/// The card's artwork flies along an arc into the panel (Hero), the background
/// blurs behind it, and the panel's own content settles in a beat later — so
/// the expansion reads as one object growing rather than a sheet appearing.
Future<PickSource?> showSourcePicker(
  BuildContext context, {
  required String title,
  required String subtitle,
  required Widget artwork,
  String? heroTag,
  String libraryLabel = 'Photo Library',
  String librarySubtitle = 'Pick from your photos',
  String filesLabel = 'Files',
  String filesSubtitle = 'Import from iCloud Drive',
}) {
  return Navigator.of(context).push<PickSource>(
    PageRouteBuilder<PickSource>(
      opaque: false,
      barrierColor: null,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      transitionDuration: const Duration(milliseconds: 560),
      reverseTransitionDuration: const Duration(milliseconds: 340),
      pageBuilder: (BuildContext context, Animation<double> animation, _) => _SourcePickerPage(
        animation: animation,
        heroTag: heroTag,
        title: title,
        subtitle: subtitle,
        artwork: artwork,
        libraryLabel: libraryLabel,
        librarySubtitle: librarySubtitle,
        filesLabel: filesLabel,
        filesSubtitle: filesSubtitle,
      ),
    ),
  );
}

class _SourcePickerPage extends StatelessWidget {
  const _SourcePickerPage({
    required this.animation,
    required this.heroTag,
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.libraryLabel,
    required this.librarySubtitle,
    required this.filesLabel,
    required this.filesSubtitle,
  });

  final Animation<double> animation;
  final String? heroTag;
  final String title;
  final String subtitle;
  final Widget artwork;
  final String libraryLabel;
  final String librarySubtitle;
  final String filesLabel;
  final String filesSubtitle;

  @override
  Widget build(BuildContext context) {
    final bool reduced = AppFeedback.motionReduced(context);
    final double width = math.min(380, MediaQuery.sizeOf(context).width - 36);

    final Animation<double> shell = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutQuint,
      reverseCurve: Curves.easeInCubic,
    );
    final Animation<double> veil = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.6, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    Widget staggered(double start, Widget child) {
      if (reduced) return child;
      final Animation<double> step = CurvedAnimation(
        parent: animation,
        curve: Interval(start, math.min(1, start + 0.45), curve: Curves.easeOutCubic),
        reverseCurve: const Interval(0.5, 1, curve: Curves.easeIn),
      );
      return AnimatedBuilder(
        animation: step,
        builder: (BuildContext context, Widget? inner) => Opacity(
          opacity: step.value.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 12 * (1 - step.value)), child: inner),
        ),
        child: child,
      );
    }

    final Widget panel = Container(
      decoration: AppDecorations.card(radius: AppRadius.hero, shadows: AppShadows.hero),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Artwork(heroTag: heroTag, child: artwork),
          staggered(
            0.18,
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          staggered(
            0.26,
            _SourceRow(
              icon: Icons.photo_library_outlined,
              label: libraryLabel,
              subtitle: librarySubtitle,
              onTap: () => Navigator.of(context).pop(PickSource.library),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 66),
            child: ColoredBox(
              color: AppColors.divider,
              child: SizedBox(height: 1, width: double.infinity),
            ),
          ),
          staggered(
            0.33,
            _SourceRow(
              icon: Icons.folder_open_outlined,
              label: filesLabel,
              subtitle: filesSubtitle,
              onTap: () => Navigator.of(context).pop(PickSource.files),
            ),
          ),
          staggered(
            0.4,
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: <Widget>[
          // Blur and dim the screen behind the panel as it grows.
          Positioned.fill(
            child: AnimatedBuilder(
              animation: veil,
              builder: (BuildContext context, _) {
                final double t = veil.value.clamp(0.0, 1.0);
                final Widget scrim = GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: ColoredBox(color: Colors.black.withValues(alpha: 0.62 * t)),
                );
                if (reduced) return scrim;
                return BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 16 * t, sigmaY: 16 * t),
                  child: scrim,
                );
              },
            ),
          ),
          Center(
            child: SizedBox(
              width: width,
              child: reduced
                  ? panel
                  : AnimatedBuilder(
                      animation: shell,
                      builder: (BuildContext context, Widget? child) {
                        final double t = shell.value.clamp(0.0, 1.0);
                        return Opacity(
                          opacity: math.min(1, t * 2.2),
                          child: Transform.translate(
                            offset: Offset(0, 34 * (1 - t)),
                            child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
                          ),
                        );
                      },
                      child: panel,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.heroTag, required this.child});

  final String? heroTag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Widget box = AspectRatio(aspectRatio: 16 / 10, child: child);
    if (heroTag == null) return box;
    return Hero(
      tag: heroTag!,
      // An arc gives the card a curved flight instead of a straight slide.
      createRectTween: (Rect? begin, Rect? end) =>
          MaterialRectCenterArcTween(begin: begin, end: end),
      child: box,
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () {
        AppFeedback.tap();
        onTap();
      },
      pressedScale: 0.985,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 16, 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.control,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderSoft),
              ),
              child: Icon(icon, size: 17, color: AppColors.accentBright),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: AppColors.textTertiary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}
