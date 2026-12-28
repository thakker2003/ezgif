import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// One frame of the document: a decoded image plus how long it shows.
@immutable
class GifFrame {
  const GifFrame({required this.id, required this.image, required this.durationMs});

  final String id;
  final ui.Image image;
  final int durationMs;

  int get width => image.width;
  int get height => image.height;

  GifFrame copyWith({String? id, int? durationMs}) =>
      GifFrame(id: id ?? this.id, image: image, durationMs: durationMs ?? this.durationMs);
}

/// Loads frames from the shapes the pickers hand us. Everything comes back at a
/// single uniform size so the compositor can treat frames interchangeably.
abstract final class FrameLoader {
  static const int maxSourceEdge = 720;
  static const int maxFrames = 80;
  static int _seed = 0;

  static String nextId() => 'f${_seed++}';

  /// Decodes an animated GIF (or any still image) with Flutter's own codec, so
  /// frame composition and per-frame delays come from the engine.
  static Future<List<GifFrame>> fromImageFile(String path) async =>
      fromEncodedBytes(await File(path).readAsBytes());

  /// Same as [fromImageFile] for bytes already in memory (bundled assets).
  static Future<List<GifFrame>> fromEncodedBytes(Uint8List bytes) async {
    final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final ui.ImageDescriptor descriptor = await ui.ImageDescriptor.encoded(buffer);
    final ui.Size target = _fit(
      ui.Size(descriptor.width.toDouble(), descriptor.height.toDouble()),
      maxSourceEdge,
    );
    final ui.Codec codec = await descriptor.instantiateCodec(
      targetWidth: target.width.round(),
      targetHeight: target.height.round(),
    );

    final List<GifFrame> frames = <GifFrame>[];
    final int count = codec.frameCount.clamp(1, maxFrames);
    for (int i = 0; i < count; i++) {
      final ui.FrameInfo info = await codec.getNextFrame();
      final int ms = info.duration.inMilliseconds;
      frames.add(
        GifFrame(
          id: nextId(),
          image: info.image,
          // Browsers and Photos treat 0/10ms delays as 100ms; match that.
          durationMs: count == 1 ? 400 : (ms <= 10 ? 100 : ms),
        ),
      );
    }
    codec.dispose();
    descriptor.dispose();
    return frames;
  }

  static Future<List<GifFrame>> fromAsset(String assetKey) async {
    final ByteData data = await rootBundle.load(assetKey);
    return fromEncodedBytes(data.buffer.asUint8List());
  }

  /// Turns a single still into a slow pan-and-zoom sequence. Used when a Live
  /// Photo has no motion half — the editor says so plainly.
  static Future<List<GifFrame>> synthesiseMotion(
    String path, {
    int frameCount = 12,
    int durationMs = 90,
    double zoom = 0.14,
  }) async {
    final ui.Image source = await _decodeStill(path);
    final ui.Size size = _fit(
      ui.Size(source.width.toDouble(), source.height.toDouble()),
      maxSourceEdge,
    );
    final int w = size.width.round();
    final int h = size.height.round();
    final List<GifFrame> frames = <GifFrame>[];
    for (int i = 0; i < frameCount; i++) {
      final double t = frameCount == 1 ? 0 : i / (frameCount - 1);
      final double eased = 0.5 - 0.5 * math.cos(t * math.pi * 2);
      final double scale = 1 + zoom * eased;
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final ui.Canvas canvas = ui.Canvas(recorder);
      final double sw = source.width / scale;
      final double sh = source.height / scale;
      final ui.Rect src = ui.Rect.fromCenter(
        center: ui.Offset(
          source.width / 2 + source.width * 0.02 * (eased - 0.5),
          source.height / 2,
        ),
        width: sw,
        height: sh,
      );
      canvas.drawImageRect(
        source,
        src,
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      final ui.Picture picture = recorder.endRecording();
      frames.add(
        GifFrame(id: nextId(), image: await picture.toImage(w, h), durationMs: durationMs),
      );
      picture.dispose();
    }
    source.dispose();
    return frames;
  }

  /// Builds frames from a list of still images, normalising each one onto a
  /// shared canvas with a cover fit.
  static Future<List<GifFrame>> fromStills(
    List<String> paths, {
    required int durationMs,
    ui.Size? canvas,
  }) async {
    final List<ui.Image> decoded = <ui.Image>[];
    for (final String path in paths.take(maxFrames)) {
      decoded.add(await _decodeStill(path));
    }
    if (decoded.isEmpty) return const <GifFrame>[];

    final ui.Size target =
        canvas ??
        _fit(
          ui.Size(decoded.first.width.toDouble(), decoded.first.height.toDouble()),
          maxSourceEdge,
        );

    final List<GifFrame> frames = <GifFrame>[];
    for (final ui.Image image in decoded) {
      final ui.Image normalised = await _coverInto(image, target);
      if (normalised != image) image.dispose();
      frames.add(GifFrame(id: nextId(), image: normalised, durationMs: durationMs));
    }
    return frames;
  }

  static Future<ui.Image> _decodeStill(String path) async {
    final Uint8List bytes = await File(path).readAsBytes();
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo info = await codec.getNextFrame();
    codec.dispose();
    return info.image;
  }

  static Future<ui.Image> _coverInto(ui.Image source, ui.Size target) async {
    final int w = target.width.round();
    final int h = target.height.round();
    if (source.width == w && source.height == h) return source;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    final ui.Rect dest = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final double scale = (w / source.width) > (h / source.height)
        ? w / source.width
        : h / source.height;
    final double sw = w / scale;
    final double sh = h / scale;
    final ui.Rect src = ui.Rect.fromCenter(
      center: ui.Offset(source.width / 2, source.height / 2),
      width: sw,
      height: sh,
    );
    canvas.drawRect(dest, ui.Paint()..color = const ui.Color(0xFF000000));
    canvas.drawImageRect(source, src, dest, ui.Paint()..filterQuality = ui.FilterQuality.medium);
    final ui.Picture picture = recorder.endRecording();
    final ui.Image out = await picture.toImage(w, h);
    picture.dispose();
    return out;
  }

  static ui.Size _fit(ui.Size size, int maxEdge) {
    final double longest = size.width > size.height ? size.width : size.height;
    if (longest <= maxEdge || longest == 0) return size;
    final double scale = maxEdge / longest;
    return ui.Size((size.width * scale).floorToDouble(), (size.height * scale).floorToDouble());
  }
}
