import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/gif/gif_frame.dart';
import '../../core/media/media_gateway.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/premium_route.dart';
import '../editor/editor_screen.dart';
import '../editor/widgets/editor_chrome.dart';
import '../editor/widgets/panel_kit.dart';
import 'create_shell.dart';

/// Turns a movie into GIF frames: trim the range, choose a frame rate, and the
/// native side pulls exactly those frames out with AVAssetImageGenerator.
///
/// Used for both Video → GIF and the motion half of a Live Photo.
class MovieToGifScreen extends StatefulWidget {
  const MovieToGifScreen({super.key, required this.media, required this.isLivePhoto});

  final PickedMedia media;
  final bool isLivePhoto;

  @override
  State<MovieToGifScreen> createState() => _MovieToGifScreenState();
}

class _MovieToGifScreenState extends State<MovieToGifScreen> {
  final MediaGateway _media = const MediaGateway();

  static const List<int> _fpsOptions = <int>[5, 8, 10, 12, 15];
  static const int _maxFrames = 60;

  int _durationMs = 0;
  double _startMs = 0;
  double _endMs = 0;
  int _fps = 10;
  bool _busy = true;
  String? _error;
  List<String> _stripPaths = <String>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final VideoInfo info = await _media.videoInfo(widget.media.path);
      final int duration = info.durationMs > 0 ? info.durationMs : widget.media.durationMs;
      final ExtractedFrames strip = await _media.videoFrames(
        path: widget.media.path,
        startMs: 0,
        endMs: duration,
        count: 8,
        maxEdge: 220,
      );
      if (!mounted) return;
      setState(() {
        _durationMs = duration;
        _startMs = 0;
        _endMs = math.min(duration, widget.isLivePhoto ? duration : 6000).toDouble();
        _stripPaths = strip.paths;
        _busy = false;
      });
    } on MediaException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  int get _frameCount {
    final double seconds = (_endMs - _startMs) / 1000;
    return math.max(2, math.min(_maxFrames, (seconds * _fps).round()));
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final ExtractedFrames extracted = await _media.videoFrames(
        path: widget.media.path,
        startMs: _startMs.round(),
        endMs: _endMs.round(),
        count: _frameCount,
        maxEdge: 480,
      );
      final List<GifFrame> frames = await FrameLoader.fromStills(
        extracted.paths,
        durationMs: (1000 / _fps).round(),
      );
      if (!mounted) return;
      final GifDocument document = GifDocument.fromFrames(
        name: widget.isLivePhoto ? 'live-photo.gif' : 'video.gif',
        frames: frames,
        origin: widget.isLivePhoto ? DocumentOrigin.livePhoto : DocumentOrigin.video,
        sourcePath: widget.media.path,
      );
      await Navigator.of(context).pushReplacement(
        PremiumPageRoute<GifExportResult>(builder: (_) => EditorScreen(document: document)),
      );
    } on MediaException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppFeedback.toast(context, error.message, icon: Icons.info_outline_rounded);
    }
  }

  Widget _preview() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.4),
          ),
        ),
      );
    }
    if (_stripPaths.isEmpty) {
      return const SizedBox.shrink();
    }
    // Show the frame closest to the start handle.
    final int index = _durationMs == 0
        ? 0
        : ((_startMs / _durationMs) * (_stripPaths.length - 1)).round().clamp(
            0,
            _stripPaths.length - 1,
          );
    return Column(
      children: <Widget>[
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: Image.file(
                File(_stripPaths[index]),
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 46,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < _stripPaths.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: Opacity(
                      opacity: _inRange(i) ? 1 : 0.32,
                      child: Image.file(
                        File(_stripPaths[i]),
                        fit: BoxFit.cover,
                        height: 46,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  bool _inRange(int stripIndex) {
    if (_durationMs == 0) return true;
    final double t = stripIndex / math.max(1, _stripPaths.length - 1) * _durationMs;
    return t >= _startMs - 1 && t <= _endMs + 1;
  }

  @override
  Widget build(BuildContext context) {
    final double seconds = (_endMs - _startMs) / 1000;
    return CreateShell(
      title: widget.isLivePhoto ? 'Live Photo → GIF' : 'Video → GIF',
      note: widget.isLivePhoto
          ? 'Using the motion half of your Live Photo, straight from the library.'
          : null,
      preview: _preview(),
      optionsTitle: 'Frames',
      busy: _busy,
      busyLabel: 'Reading frames…',
      actionLabel: 'Create GIF',
      onAction: _error != null ? () {} : _create,
      options: <Widget>[
        const PanelLabel('Trim', top: 0),
        RangeSlider(
          values: RangeValues(_startMs, math.max(_startMs + 200, _endMs)),
          max: math.max(1000, _durationMs.toDouble()),
          onChanged: (RangeValues values) => setState(() {
            _startMs = values.start;
            _endMs = values.end;
          }),
          activeColor: AppColors.accent,
          inactiveColor: const Color(0x1FFFFFFF),
        ),
        Row(
          children: <Widget>[
            PanelValuePill(label: formatClock(_startMs.round())),
            const Spacer(),
            Text(
              '${seconds.toStringAsFixed(1)}s selected',
              style: const TextStyle(color: AppColors.textTertiary, fontSize: 12.5),
            ),
            const Spacer(),
            PanelValuePill(label: formatClock(_endMs.round())),
          ],
        ),
        const PanelLabel('Frame rate'),
        PanelChipRow<int>(
          values: _fpsOptions,
          labelOf: (int fps) => '$fps fps',
          isSelected: (int fps) => fps == _fps,
          onSelect: (int fps) => setState(() => _fps = fps),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Text(
              '$_frameCount frames',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              _frameCount >= _maxFrames ? 'capped at $_maxFrames' : '$_fps per second',
              style: const TextStyle(color: AppColors.textTertiary, fontSize: 12.5),
            ),
          ],
        ),
        const PanelHelper('Frames are decoded from the movie itself, then opened in the editor.'),
      ],
    );
  }
}
