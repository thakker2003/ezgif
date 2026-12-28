import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/app_assets.dart';
import '../screens/home/home_metrics.dart';
import '../theme/app_theme.dart';
import '../utils/app_feedback.dart';
import 'create_gif_card.dart';

/// Video → GIF. Still frame with a play badge that breathes gently.
class VideoToGifCard extends StatefulWidget {
  const VideoToGifCard({
    super.key,
    required this.metrics,
    required this.height,
    required this.onTap,
  });

  final HomeMetrics metrics;
  final double height;
  final VoidCallback onTap;

  @override
  State<VideoToGifCard> createState() => _VideoToGifCardState();
}

class _VideoToGifCardState extends State<VideoToGifCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !AppFeedback.motionReduced(context)) _pulse.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double badge = (widget.height * 0.21).clamp(24.0, 32.0);

    return CreateGifCard(
      metrics: widget.metrics,
      height: widget.height,
      heroTag: 'create-video',
      title: 'Video',
      subtitle: 'to GIF',
      onTap: widget.onTap,
      preview: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(AppAssets.surfer, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
          const DecoratedBox(decoration: BoxDecoration(gradient: AppDecorations.imageScrim)),
          Positioned(
            left: 7,
            bottom: 7,
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (BuildContext context, Widget? child) {
                final double t = Curves.easeInOut.transform(_pulse.value);
                return Transform.scale(scale: 1 + 0.055 * t, child: child);
              },
              child: Container(
                width: badge,
                height: badge,
                decoration: BoxDecoration(
                  color: AppColors.glass,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: Icon(Icons.play_arrow_rounded, size: badge * 0.62, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Photos → GIF. A six-up collage where one tile at a time slowly crossfades
/// to another bundled photo.
class PhotosToGifCard extends StatefulWidget {
  const PhotosToGifCard({
    super.key,
    required this.metrics,
    required this.height,
    required this.onTap,
  });

  final HomeMetrics metrics;
  final double height;
  final VoidCallback onTap;

  @override
  State<PhotosToGifCard> createState() => _PhotosToGifCardState();
}

class _PhotosToGifCardState extends State<PhotosToGifCard> {
  late List<String> _tiles = List<String>.of(AppAssets.collage);
  Timer? _timer;
  int _cursor = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || AppFeedback.motionReduced(context)) return;
      _timer = Timer.periodic(const Duration(milliseconds: 2600), (_) => _swapNextTile());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _swapNextTile() {
    if (!mounted) return;
    final int index = _cursor % _tiles.length;
    final String current = _tiles[index];
    final String original = AppAssets.collage[index];
    final String alternate = AppAssets.collageAlternates[index];
    setState(() {
      _tiles = List<String>.of(_tiles)..[index] = current == original ? alternate : original;
      _cursor++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return CreateGifCard(
      metrics: widget.metrics,
      height: widget.height,
      heroTag: 'create-photos',
      title: 'Photos',
      subtitle: 'to GIF',
      onTap: widget.onTap,
      preview: ColoredBox(
        color: AppColors.background,
        child: Column(
          children: <Widget>[
            Expanded(child: _collageRow(0)),
            const SizedBox(height: 2),
            Expanded(child: _collageRow(3)),
          ],
        ),
      ),
    );
  }

  Widget _collageRow(int offset) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < 3; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 900),
                switchInCurve: Curves.easeInOut,
                switchOutCurve: Curves.easeInOut,
                layoutBuilder: (Widget? current, List<Widget> previous) =>
                    Stack(fit: StackFit.expand, children: <Widget>[...previous, ?current]),
                child: Image.asset(
                  _tiles[offset + i],
                  key: ValueKey<String>('$offset$i${_tiles[offset + i]}'),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Live Photo → GIF. Holding the card slowly zooms the frame, the way a Live
/// Photo plays back on press.
class LivePhotoToGifCard extends StatefulWidget {
  const LivePhotoToGifCard({
    super.key,
    required this.metrics,
    required this.height,
    required this.onTap,
  });

  final HomeMetrics metrics;
  final double height;
  final VoidCallback onTap;

  @override
  State<LivePhotoToGifCard> createState() => _LivePhotoToGifCardState();
}

class _LivePhotoToGifCardState extends State<LivePhotoToGifCard> {
  bool _holding = false;

  @override
  Widget build(BuildContext context) {
    final double badge = (widget.height * 0.185).clamp(21.0, 27.0);
    final bool still = AppFeedback.motionReduced(context);

    return CreateGifCard(
      metrics: widget.metrics,
      height: widget.height,
      heroTag: 'create-live',
      title: 'Live Photo',
      subtitle: 'to GIF',
      onTap: widget.onTap,
      onHoldStart: still ? null : () => setState(() => _holding = true),
      onHoldEnd: still ? null : () => setState(() => _holding = false),
      preview: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedScale(
            scale: _holding ? 1.075 : 1,
            duration: Duration(milliseconds: _holding ? 1100 : 520),
            curve: Curves.easeOutCubic,
            child: Image.asset(
              AppAssets.retriever,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
          const DecoratedBox(decoration: BoxDecoration(gradient: AppDecorations.imageScrim)),
          Positioned(
            left: 7,
            bottom: 7,
            child: AnimatedOpacity(
              opacity: _holding ? 1 : 0.92,
              duration: const Duration(milliseconds: 240),
              child: CustomPaint(
                size: Size.square(badge),
                painter: _LiveBadgePainter(active: _holding),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Live Photo mark: a dot inside a ring inside a dashed circle.
class _LiveBadgePainter extends CustomPainter {
  _LiveBadgePainter({required this.active});

  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2;

    canvas.drawCircle(c, r, Paint()..color = AppColors.glassSoft);

    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: active ? 1 : 0.88);

    canvas.drawCircle(c, r * 0.30, Paint()..color = stroke.color);
    canvas.drawCircle(c, r * 0.52, stroke);

    // Dashed outer ring.
    const int dashes = 15;
    final Paint dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: active ? 0.92 : 0.7);
    const double step = 2 * math.pi / dashes;
    final Rect ring = Rect.fromCircle(center: c, radius: r * 0.78);
    for (int i = 0; i < dashes; i++) {
      canvas.drawArc(ring, i * step, step * 0.55, false, dash);
    }
  }

  @override
  bool shouldRepaint(_LiveBadgePainter oldDelegate) => oldDelegate.active != active;
}
