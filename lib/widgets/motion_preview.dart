import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';

/// Plays a clip stored as a sprite sheet (one JPEG holding every frame), so a
/// real moving preview costs one image and no video plugin.
class SpriteClip extends StatefulWidget {
  const SpriteClip({
    super.key,
    required this.asset,
    required this.columns,
    required this.rows,
    required this.frameCount,
    this.fps = 14,
    this.playing = true,
  });

  final String asset;
  final int columns;
  final int rows;
  final int frameCount;
  final double fps;
  final bool playing;

  @override
  State<SpriteClip> createState() => _SpriteClipState();
}

class _SpriteClipState extends State<SpriteClip> with SingleTickerProviderStateMixin {
  ui.Image? _sheet;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  late final Ticker _ticker = createTicker(_onTick);
  int _frame = 0;
  Duration _last = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
    if (widget.playing && !AppFeedback.motionReduced(context) && !_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(SpriteClip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_ticker.isActive) {
      _ticker.start();
    } else if (!widget.playing && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _resolve() {
    final ImageStream stream = AssetImage(
      widget.asset,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    if (_listener != null) _stream?.removeListener(_listener!);
    _stream = stream;
    _listener = ImageStreamListener((ImageInfo info, bool _) {
      if (!mounted) return;
      setState(() => _sheet = info.image);
    });
    stream.addListener(_listener!);
  }

  void _onTick(Duration elapsed) {
    if (_last == Duration.zero) {
      _last = elapsed;
      return;
    }
    final int step = (1000 / widget.fps).round();
    if ((elapsed - _last).inMilliseconds < step) return;
    _last = elapsed;
    setState(() => _frame = (_frame + 1) % widget.frameCount);
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui.Image? sheet = _sheet;
    if (sheet == null) return const ColoredBox(color: AppColors.control);
    return CustomPaint(
      painter: _SpritePainter(
        sheet: sheet,
        columns: widget.columns,
        rows: widget.rows,
        frame: _frame,
      ),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: FractionallySizedBox(
          widthFactor: (_frame + 1) / widget.frameCount,
          child: Container(height: 2.5, color: AppColors.accentBright),
        ),
      ),
    );
  }
}

class _SpritePainter extends CustomPainter {
  const _SpritePainter({
    required this.sheet,
    required this.columns,
    required this.rows,
    required this.frame,
  });

  final ui.Image sheet;
  final int columns;
  final int rows;
  final int frame;

  @override
  void paint(Canvas canvas, Size size) {
    final double cellW = sheet.width / columns;
    final double cellH = sheet.height / rows;
    final Rect src = Rect.fromLTWH(
      (frame % columns) * cellW,
      (frame ~/ columns) * cellH,
      cellW,
      cellH,
    );
    // Cover the box without distorting the frame.
    final double scale = (size.width / cellW) > (size.height / cellH)
        ? size.width / cellW
        : size.height / cellH;
    final Rect dest = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: cellW * scale,
      height: cellH * scale,
    );
    canvas.drawImageRect(sheet, src, dest, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_SpritePainter old) => old.frame != frame || old.sheet != sheet;
}

/// Cross-fades through a set of photos — what Photos → GIF actually produces.
class PhotoSlideshow extends StatefulWidget {
  const PhotoSlideshow({
    super.key,
    required this.assets,
    this.interval = const Duration(milliseconds: 1500),
    this.fade = const Duration(milliseconds: 700),
  });

  final List<String> assets;
  final Duration interval;
  final Duration fade;

  @override
  State<PhotoSlideshow> createState() => _PhotoSlideshowState();
}

class _PhotoSlideshowState extends State<PhotoSlideshow> {
  int _index = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null || AppFeedback.motionReduced(context)) return;
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.assets.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: widget.fade,
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      layoutBuilder: (Widget? current, List<Widget> previous) =>
          Stack(fit: StackFit.expand, children: <Widget>[...previous, ?current]),
      child: _KenBurns(
        key: ValueKey<int>(_index),
        asset: widget.assets[_index],
        duration: widget.interval + widget.fade,
      ),
    );
  }
}

/// Slow push-in on a still — how a Live Photo plays back.
class LiveMotion extends StatelessWidget {
  const LiveMotion({super.key, required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) =>
      _KenBurns(asset: asset, duration: const Duration(milliseconds: 3600), loop: true, zoom: 0.12);
}

class _KenBurns extends StatefulWidget {
  const _KenBurns({
    super.key,
    required this.asset,
    required this.duration,
    this.loop = false,
    this.zoom = 0.08,
  });

  final String asset;
  final Duration duration;
  final bool loop;
  final double zoom;

  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppFeedback.motionReduced(context)) return;
    if (widget.loop) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeInOut.transform(_controller.value);
        return Transform.scale(
          scale: 1 + widget.zoom * t,
          alignment: Alignment(0.1 * t, -0.1 * t),
          child: child,
        );
      },
      child: Image.asset(widget.asset, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
    );
  }
}

/// Lands on the still the card flew up with, then starts playing.
class PosterThenMotion extends StatefulWidget {
  const PosterThenMotion({
    super.key,
    required this.poster,
    required this.motion,
    this.delay = const Duration(milliseconds: 340),
  });

  final String poster;
  final Widget motion;
  final Duration delay;

  @override
  State<PosterThenMotion> createState() => _PosterThenMotionState();
}

class _PosterThenMotionState extends State<PosterThenMotion> {
  bool _playing = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _playing = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(widget.poster, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
        AnimatedOpacity(
          opacity: _playing ? 1 : 0,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOut,
          child: widget.motion,
        ),
      ],
    );
  }
}
