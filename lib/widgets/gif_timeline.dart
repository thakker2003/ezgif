import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show Icons;

import '../theme/app_theme.dart';

/// A miniature GIF editing timeline: play toggle, a filmstrip of frame
/// thumbnails, trim handles, a draggable playhead and a hairline progress bar.
///
/// The strip is built from a single bundled image sampled at different
/// horizontal alignments, which reads as a sequence of frames.
class GifTimeline extends StatelessWidget {
  const GifTimeline({
    super.key,
    required this.asset,
    required this.height,
    required this.progress,
    required this.playing,
    required this.onTogglePlay,
    required this.onSeek,
    this.onSeekStart,
    this.onSeekEnd,
    this.frameCount = 8,
    this.trimEnd = 0.93,
  });

  final String asset;
  final double height;

  /// 0…1 playhead position inside the trimmed range.
  final double progress;
  final bool playing;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onSeek;
  final VoidCallback? onSeekStart;
  final VoidCallback? onSeekEnd;
  final int frameCount;

  /// Where the right trim handle sits, so the strip hints at trimmed frames.
  final double trimEnd;

  static const double _handleW = 4;

  @override
  Widget build(BuildContext context) {
    final double iconSize = (height * 0.44).clamp(12.0, 17.0);

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTogglePlay,
            child: SizedBox(
              width: iconSize + 8,
              child: Center(
                child: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: iconSize,
                  color: const Color(0xC7FFFFFF),
                ),
              ),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(child: _Filmstrip(timeline: this)),
        ],
      ),
    );
  }
}

class _Filmstrip extends StatelessWidget {
  const _Filmstrip({required this.timeline});

  final GifTimeline timeline;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double w = c.maxWidth;
        final double trimX = w * timeline.trimEnd;

        void seekTo(double dx) {
          final double usable = trimX - GifTimeline._handleW * 2;
          final double value = ((dx - GifTimeline._handleW) / (usable <= 0 ? 1 : usable)).clamp(
            0.0,
            1.0,
          );
          timeline.onSeek(value);
        }

        final double playX =
            GifTimeline._handleW +
            (trimX - GifTimeline._handleW * 2) * timeline.progress.clamp(0.0, 1.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (TapDownDetails d) {
            timeline.onSeekStart?.call();
            seekTo(d.localPosition.dx);
          },
          onTapUp: (_) => timeline.onSeekEnd?.call(),
          onTapCancel: () => timeline.onSeekEnd?.call(),
          onHorizontalDragStart: (DragStartDetails d) {
            timeline.onSeekStart?.call();
            seekTo(d.localPosition.dx);
          },
          onHorizontalDragUpdate: (DragUpdateDetails d) => seekTo(d.localPosition.dx),
          onHorizontalDragEnd: (_) => timeline.onSeekEnd?.call(),
          onHorizontalDragCancel: () => timeline.onSeekEnd?.call(),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Frame thumbnails.
                Row(
                  children: List<Widget>.generate(timeline.frameCount, (int i) {
                    final double a = timeline.frameCount == 1
                        ? 0
                        : -1 + 2 * (i / (timeline.frameCount - 1));
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i == timeline.frameCount - 1 ? 0 : 1),
                        child: Image.asset(
                          timeline.asset,
                          fit: BoxFit.cover,
                          alignment: Alignment(a * 0.75, 0),
                          filterQuality: FilterQuality.low,
                        ),
                      ),
                    );
                  }),
                ),
                // Frames beyond the trim point read as excluded.
                Positioned(
                  left: trimX,
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: const ColoredBox(color: Color(0xA6000000)),
                ),
                // Hairline progress bar along the bottom of the strip.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 1.5,
                  child: Stack(
                    children: <Widget>[
                      const Positioned.fill(child: ColoredBox(color: Color(0x1FFFFFFF))),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: playX,
                        child: const ColoredBox(color: Color(0x59FFFFFF)),
                      ),
                    ],
                  ),
                ),
                // Playhead.
                Positioned(
                  left: playX - 0.75,
                  top: 0,
                  bottom: 0,
                  width: 1.5,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xFFFFFFFF),
                      boxShadow: <BoxShadow>[BoxShadow(color: Color(0x80000000), blurRadius: 3)],
                    ),
                  ),
                ),
                // Trim handles.
                const Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: GifTimeline._handleW,
                  child: _TrimHandle(),
                ),
                Positioned(
                  left: trimX - GifTimeline._handleW,
                  top: 0,
                  bottom: 0,
                  width: GifTimeline._handleW,
                  child: const _TrimHandle(),
                ),
                // Keeps the strip visually joined to the card.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TrimHandle extends StatelessWidget {
  const _TrimHandle();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(2),
        boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x73000000), blurRadius: 4)],
      ),
    );
  }
}
