import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gif_studio/core/gif/edit_state.dart';
import 'package:gif_studio/core/gif/gif_composer.dart';
import 'package:gif_studio/core/gif/gif_document.dart';
import 'package:gif_studio/core/gif/gif_exporter.dart';
import 'package:gif_studio/core/gif/gif_frame.dart';
import 'package:image/image.dart' as img;

Future<ui.Image> _swatch(int width, int height, Color color) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = color,
  );
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width / 2, height / 2),
    ui.Paint()..color = const Color(0xFFFFFFFF),
  );
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

Future<GifDocument> _document() async {
  final List<GifFrame> frames = <GifFrame>[
    GifFrame(id: 'a', image: await _swatch(160, 80, const Color(0xFFEE3355)), durationMs: 100),
    GifFrame(id: 'b', image: await _swatch(160, 80, const Color(0xFF33AA66)), durationMs: 100),
    GifFrame(id: 'c', image: await _swatch(160, 80, const Color(0xFF3355EE)), durationMs: 200),
  ];
  return GifDocument.fromFrames(
    name: 'engine-test.gif',
    frames: frames,
    origin: DocumentOrigin.photos,
  );
}

void main() {
  test('layout follows crop, rotation and canvas fit', () async {
    final GifDocument doc = await _document();
    expect(GifComposer.layout(doc).canvas, const ui.Size(160, 80));

    // A cap never upscales, but it does shrink.
    expect(
      GifComposer.layout(doc.copyWith(output: const OutputSettings(maxEdge: 80))).canvas,
      const ui.Size(80, 40),
    );

    final GifDocument cropped = doc.copyWith(
      crop: const CropSettings(rect: Rect.fromLTRB(0, 0, 0.5, 1)),
      output: const OutputSettings(maxEdge: 480),
    );
    expect(GifComposer.layout(cropped).canvas, const ui.Size(80, 80));

    // A quarter turn swaps the source axes before the crop is applied.
    final GifDocument turned = cropped.copyWith(
      crop: cropped.crop.copyWith(quarterTurns: 1),
    );
    expect(GifComposer.layout(turned).canvas, const ui.Size(40, 160));

    final GifDocument padded = doc.copyWith(
      output: const OutputSettings(maxEdge: 160, canvasFitId: '16:9'),
    );
    final ComposedLayout box = GifComposer.layout(padded);
    expect(box.canvas.width, 160);
    expect(box.canvas.height, 90);
    expect(box.content.width, lessThanOrEqualTo(box.canvas.width));
  });

  test('speed scales the exported timeline', () async {
    final GifDocument doc = await _document();
    expect(doc.sourceDurationMs, 400);
    expect(doc.copyWith(speed: const SpeedSettings(factor: 2)).outputDurationMs, 200);
    expect(doc.copyWith(speed: const SpeedSettings(factor: 0.5)).outputDurationMs, 800);
  });

  test('exports a real animated GIF with the edits baked in', () async {
    final GifDocument doc = (await _document()).copyWith(
      crop: const CropSettings(rect: Rect.fromLTRB(0.1, 0.1, 0.9, 0.9), quarterTurns: 1, flipH: true),
      effect: const EffectSettings(presetId: 'bw', intensity: 1),
      speed: const SpeedSettings(factor: 2),
      texts: <TextOverlay>[
        const TextOverlay(id: 't', text: 'HI', sizeFactor: 0.2, fontId: 'system'),
      ],
      output: const OutputSettings(maxEdge: 64, colors: 64),
    );

    final List<double> progress = <double>[];
    final GifExportResult result = await GifExporter.export(doc, onProgress: progress.add);

    expect(File(result.path).existsSync(), isTrue);
    expect(result.frameCount, 3);
    expect(result.durationMs, 200);
    expect(progress.last, 1);

    final Uint8List bytes = File(result.path).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(4)), 'GIF8');

    final img.Image? decoded = img.decodeGif(bytes);
    expect(decoded, isNotNull);
    expect(decoded!.frames.length, 3);
    expect(decoded.width, result.size.width.round());
    expect(decoded.height, result.size.height.round());
    // Frame delays survive the round trip (100ms and 200ms at 2x speed).
    expect(decoded.frames.first.frameDuration, 50);
    expect(decoded.frames.last.frameDuration, 100);

    File(result.path).deleteSync();
  });
}
