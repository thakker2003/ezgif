import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/app_assets.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/wordmark.dart';
import '../home/home_screen.dart';

/// First thing the app draws: the logotype settling into place over the same
/// near-black canvas the rest of EZGIF uses, so there is no seam between the
/// iOS launch screen, this, and Home.
///
/// It also covers the moment Superwall and Firebase spend configuring, which is
/// why it holds for a beat rather than flashing past.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.hold = defaultHold});

  /// How long the whole sequence runs before Home takes over.
  final Duration hold;

  static const Duration defaultHold = Duration(milliseconds: 1900);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// Each element gets its own slice of the timeline, so they arrive in
  /// sequence instead of all at once.
  late final Animation<double> _glow = _interval(0.00, 0.70, Curves.easeOutCubic);
  late final Animation<double> _logo = _interval(0.00, 0.60, Curves.easeOutBack);
  late final Animation<double> _mark = _interval(0.25, 0.80, Curves.easeOutCubic);
  late final Animation<double> _tagline = _interval(0.45, 0.90, Curves.easeOutCubic);
  late final Animation<double> _rule = _interval(0.55, 1.00, Curves.easeOutCubic);

  Timer? _handoff;

  Animation<double> _interval(double begin, double end, Curve curve) => CurvedAnimation(
    parent: _c,
    curve: Interval(begin, end, curve: curve),
  );

  @override
  void initState() {
    super.initState();
    // MediaQuery is only safe to read once the first frame is scheduled.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppFeedback.motionReduced(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    });
    _handoff = Timer(widget.hold, _toHome);
  }

  @override
  void dispose() {
    _handoff?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _toHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 620),
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const HomeScreen(),
        // A straight cross-fade: the two screens share a background, so
        // anything more would read as a jolt.
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (BuildContext context, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    // Accent bloom behind the mark, breathing outward.
                    Opacity(
                      opacity: 0.55 * _glow.value,
                      child: Container(
                        width: 265 * (0.6 + 0.4 * _glow.value),
                        height: 265 * (0.6 + 0.4 * _glow.value),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: <Color>[Color(0x668B5CF6), Color(0x00000000)],
                          ),
                        ),
                      ),
                    ),
                    Opacity(
                      // easeOutBack overshoots past 1, which would read as a
                      // flicker if it were not clamped.
                      opacity: _logo.value.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.72 + 0.28 * _logo.value,
                        child: const _LogoTile(size: 122),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Opacity(
                  opacity: _mark.value,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - _mark.value)),
                    child: const Wordmark(fontSize: 34),
                  ),
                ),
                const SizedBox(height: 12),
                Opacity(
                  opacity: _tagline.value,
                  child: Transform.translate(
                    offset: Offset(0, 10 * (1 - _tagline.value)),
                    child: const Text(
                      'TURN MOMENTS INTO GIFS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 2.6,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                // A hairline that draws itself out from the centre.
                SizedBox(
                  width: 120,
                  height: 2,
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: _rule.value,
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(1),
                          gradient: const LinearGradient(
                            colors: <Color>[
                              Color(0x008B5CF6),
                              AppColors.accentBright,
                              Color(0x008B5CF6),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The app icon as it appears on the Home Screen: the artwork on its own plate,
/// corners rounded, lifted off the canvas with an accent glow.
class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.225),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.4),
            blurRadius: 40,
            spreadRadius: -4,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.225),
        child: Image.asset(
          AppAssets.logo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
