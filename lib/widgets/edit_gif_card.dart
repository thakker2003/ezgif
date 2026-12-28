import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/app_assets.dart';
import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';
import 'gif_timeline.dart';
import 'pressable_scale.dart';

/// The primary feature card: copy and a call to action on the left, a live
/// looking GIF preview with a mini timeline on the right.
class EditGifCard extends StatefulWidget {
  const EditGifCard({super.key, required this.metrics, required this.onChooseGif});

  final HomeMetrics metrics;
  final VoidCallback onChooseGif;

  @override
  State<EditGifCard> createState() => _EditGifCardState();
}

class _EditGifCardState extends State<EditGifCard> with SingleTickerProviderStateMixin {
  late final AnimationController _playback = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  bool _playing = true;
  double? _scrub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _playing && !AppFeedback.motionReduced(context)) _playback.repeat();
    });
  }

  @override
  void dispose() {
    _playback.dispose();
    super.dispose();
  }

  double get _progress => _scrub ?? _playback.value;

  void _togglePlay() {
    AppFeedback.select();
    setState(() {
      _playing = !_playing;
      if (_playing) {
        _playback.repeat(min: 0, max: 1, period: const Duration(milliseconds: 3600));
      } else {
        _playback.stop();
      }
    });
  }

  void _beginScrub() {
    _playback.stop();
    setState(() => _scrub = _progress);
  }

  void _scrubTo(double value) {
    setState(() => _scrub = value);
  }

  void _endScrub() {
    if (_scrub == null) return;
    _playback.value = _scrub!;
    setState(() => _scrub = null);
    if (_playing && !AppFeedback.motionReduced(context)) {
      _playback.repeat(min: 0, max: 1, period: const Duration(milliseconds: 3600));
    }
  }

  @override
  Widget build(BuildContext context) {
    final HomeMetrics m = widget.metrics;

    return PressableScale(
      onTap: widget.onChooseGif,
      pressedScale: 0.98,
      child: Container(
        height: m.heroH,
        decoration: AppDecorations.card(radius: AppRadius.hero, shadows: AppShadows.hero),
        padding: EdgeInsets.fromLTRB(m.heroPadLeft, m.heroPadTop, m.heroPadRight, m.heroPadBottom),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              flex: 40,
              child: _HeroCopy(metrics: m, onChooseGif: widget.onChooseGif),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 60,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _playback,
                      builder: (BuildContext context, _) => _GifPreview(progress: _progress),
                    ),
                  ),
                  SizedBox(height: m.tight ? 7 : 9),
                  AnimatedBuilder(
                    animation: _playback,
                    builder: (BuildContext context, _) => GifTimeline(
                      asset: AppAssets.waterfall,
                      height: m.timelineH,
                      progress: _progress,
                      playing: _playing && _scrub == null,
                      onTogglePlay: _togglePlay,
                      onSeek: _scrubTo,
                      onSeekStart: _beginScrub,
                      onSeekEnd: _endScrub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.metrics, required this.onChooseGif});

  final HomeMetrics metrics;
  final VoidCallback onChooseGif;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // The CTA keeps a comfortable tap size but gives way on short screens,
        // and the copy block scales down rather than clipping — so the designed
        // line breaks survive from iPhone SE up to Pro Max.
        final double cta = metrics.heroCtaSize.clamp(30.0, (c.maxHeight * 0.42).clamp(30.0, 52.0));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Edit GIF',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: metrics.heroTitleSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.1,
                          height: 1.02,
                        ),
                      ),
                      SizedBox(height: metrics.tight ? 6 : 8),
                      Text(
                        'Everything you need\nto perfect a GIF.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: metrics.heroBodySize,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.2,
                          height: 1.42,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: metrics.tight ? 8 : 12),
            _ChooseGifButton(size: cta, onTap: onChooseGif),
          ],
        );
      },
    );
  }
}

/// Purple pill CTA. Circular in the design, so it stays a single confident
/// accent instead of a glowing gradient bar.
class _ChooseGifButton extends StatelessWidget {
  const _ChooseGifButton({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Choose GIF',
      child: PressableScale(
        pressedScale: 0.93,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[AppColors.accentBright, AppColors.accent],
            ),
            boxShadow: AppShadows.accentGlow(0.34),
          ),
          child: Center(
            child: Icon(Icons.arrow_forward_rounded, size: size * 0.44, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

/// The preview drifts and breathes while playing, which sells "this is a GIF"
/// without shipping a real animated file.
class _GifPreview extends StatelessWidget {
  const _GifPreview({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final double phase = progress * 2 * math.pi;
    final double zoom = 1.015 + 0.025 * (0.5 - 0.5 * math.cos(phase));
    final double pan = 0.12 * math.sin(phase);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Transform.scale(
            scale: zoom,
            child: Image.asset(
              AppAssets.waterfall,
              fit: BoxFit.cover,
              alignment: Alignment(pan, -0.08),
              filterQuality: FilterQuality.medium,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x1FFFFFFF)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
