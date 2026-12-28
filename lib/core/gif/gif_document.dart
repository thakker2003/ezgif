import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../media/media_gateway.dart';
import 'edit_state.dart';
import 'gif_frame.dart';

/// Where the frames in a document came from — used for the editor's title and
/// for honest labelling of synthesised motion.
enum DocumentOrigin { gif, still, photos, video, livePhoto }

/// The whole editable state of one GIF: its frames plus every edit layered on
/// top. Immutable, so undo/redo is just a stack of these (frames are shared by
/// reference, so snapshots are cheap).
@immutable
class GifDocument {
  const GifDocument({
    required this.name,
    required this.frames,
    required this.origin,
    this.sourcePath,
    this.crop = const CropSettings(),
    this.texts = const <TextOverlay>[],
    this.speed = const SpeedSettings(),
    this.effect = const EffectSettings(),
    this.output = const OutputSettings(),
    this.note,
  });

  factory GifDocument.fromFrames({
    required String name,
    required List<GifFrame> frames,
    required DocumentOrigin origin,
    String? sourcePath,
    String? note,
    int maxEdge = 480,
  }) {
    final Size source = frames.isEmpty
        ? const Size(480, 480)
        : Size(frames.first.width.toDouble(), frames.first.height.toDouble());
    final int edge = math.max(source.width, source.height).round().clamp(120, maxEdge);
    return GifDocument(
      name: name,
      frames: frames,
      origin: origin,
      sourcePath: sourcePath,
      note: note,
      output: OutputSettings(maxEdge: edge),
    );
  }

  final String name;
  final List<GifFrame> frames;
  final DocumentOrigin origin;
  final String? sourcePath;
  final CropSettings crop;
  final List<TextOverlay> texts;
  final SpeedSettings speed;
  final EffectSettings effect;
  final OutputSettings output;

  /// Optional honest note shown in the editor (e.g. synthesised Live Photo
  /// motion).
  final String? note;

  bool get isEmpty => frames.isEmpty;

  Size get sourceSize => frames.isEmpty
      ? const Size(480, 480)
      : Size(frames.first.width.toDouble(), frames.first.height.toDouble());

  /// Source size after the quarter-turn rotation — the space the crop rect and
  /// the crop overlay both live in.
  Size get rotatedSize =>
      crop.quarterTurns.isOdd ? Size(sourceSize.height, sourceSize.width) : sourceSize;

  Size get croppedSize =>
      Size(rotatedSize.width * crop.rect.width, rotatedSize.height * crop.rect.height);

  /// Durations after the speed multiplier.
  List<int> get outputDurations => frames
      .map((GifFrame f) => math.max(20, (f.durationMs / speed.factor).round()))
      .toList(growable: false);

  int get sourceDurationMs => frames.fold<int>(0, (int sum, GifFrame f) => sum + f.durationMs);

  int get outputDurationMs => outputDurations.fold<int>(0, (int sum, int d) => sum + d);

  /// Start of a frame on the exported timeline (after the speed multiplier).
  int outputFrameStartMs(int index) {
    final List<int> durations = outputDurations;
    int sum = 0;
    for (int i = 0; i < index && i < durations.length; i++) {
      sum += durations[i];
    }
    return sum;
  }

  /// Frame showing at [timeMs] on the exported timeline.
  int outputFrameIndexAt(int timeMs) {
    final List<int> durations = outputDurations;
    if (durations.isEmpty) return 0;
    int sum = 0;
    for (int i = 0; i < durations.length; i++) {
      sum += durations[i];
      if (timeMs < sum) return i;
    }
    return durations.length - 1;
  }

  int frameStartMs(int index) {
    int sum = 0;
    for (int i = 0; i < index && i < frames.length; i++) {
      sum += frames[i].durationMs;
    }
    return sum;
  }

  /// Frame showing at [timeMs] on the source timeline.
  int frameIndexAt(int timeMs) {
    if (frames.isEmpty) return 0;
    int sum = 0;
    for (int i = 0; i < frames.length; i++) {
      sum += frames[i].durationMs;
      if (timeMs < sum) return i;
    }
    return frames.length - 1;
  }

  GifDocument copyWith({
    String? name,
    List<GifFrame>? frames,
    CropSettings? crop,
    List<TextOverlay>? texts,
    SpeedSettings? speed,
    EffectSettings? effect,
    OutputSettings? output,
    String? note,
    bool clearNote = false,
  }) {
    return GifDocument(
      name: name ?? this.name,
      frames: frames ?? this.frames,
      origin: origin,
      sourcePath: sourcePath,
      crop: crop ?? this.crop,
      texts: texts ?? this.texts,
      speed: speed ?? this.speed,
      effect: effect ?? this.effect,
      output: output ?? this.output,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  static String suggestName(DocumentOrigin origin) => switch (origin) {
    DocumentOrigin.gif => 'edited.gif',
    DocumentOrigin.still => 'photo.gif',
    DocumentOrigin.photos => 'photos.gif',
    DocumentOrigin.video => 'video.gif',
    DocumentOrigin.livePhoto => 'live.gif',
  };

  static DocumentOrigin originFor(PickedMedia media) => switch (media.kind) {
    MediaKind.gif => media.isAnimated ? DocumentOrigin.gif : DocumentOrigin.still,
    MediaKind.image => DocumentOrigin.still,
    MediaKind.video => DocumentOrigin.video,
    MediaKind.livePhoto => DocumentOrigin.livePhoto,
  };
}
