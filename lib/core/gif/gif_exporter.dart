import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../media/media_gateway.dart';
import 'gif_composer.dart';
import 'gif_document.dart';

class GifExportResult {
  const GifExportResult({
    required this.path,
    required this.byteLength,
    required this.size,
    required this.frameCount,
    required this.durationMs,
  });

  final String path;
  final int byteLength;
  final ui.Size size;
  final int frameCount;
  final int durationMs;

  String get readableSize {
    if (byteLength < 1024) return '$byteLength B';
    if (byteLength < 1024 * 1024) return '${(byteLength / 1024).toStringAsFixed(0)} KB';
    return '${(byteLength / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Renders the document through [GifComposer] frame by frame, then quantises
/// and encodes a real animated GIF on a background isolate.
abstract final class GifExporter {
  static Future<GifExportResult> export(GifDocument doc, {ValueChanged<double>? onProgress}) async {
    if (doc.frames.isEmpty) {
      throw StateError('Nothing to export');
    }
    final ComposedLayout box = GifComposer.layout(doc);
    final int width = box.canvas.width.round().clamp(16, 1600);
    final int height = box.canvas.height.round().clamp(16, 1600);
    final ui.Size canvas = ui.Size(width.toDouble(), height.toDouble());

    final List<Uint8List> rawFrames = <Uint8List>[];
    for (int i = 0; i < doc.frames.length; i++) {
      rawFrames.add(await _composeFrame(doc, i, canvas, width, height));
      onProgress?.call(0.05 + 0.5 * ((i + 1) / doc.frames.length));
    }

    final List<int> delaysCs = doc.outputDurations
        .map((int ms) => (ms / 10).round().clamp(2, 65535))
        .toList(growable: false);

    final Uint8List bytes = await _encode(
      frames: rawFrames,
      delaysCs: delaysCs,
      width: width,
      height: height,
      colors: doc.output.colors,
      repeat: doc.output.repeatCount,
      onProgress: (double value) => onProgress?.call(0.55 + 0.4 * value),
    );

    final File file = await _outputFile(doc.name);
    await file.writeAsBytes(bytes, flush: true);
    onProgress?.call(1);

    return GifExportResult(
      path: file.path,
      byteLength: bytes.length,
      size: canvas,
      frameCount: doc.frames.length,
      durationMs: doc.outputDurationMs,
    );
  }

  static Future<Uint8List> _composeFrame(
    GifDocument doc,
    int index,
    ui.Size canvas,
    int width,
    int height,
  ) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas painter = ui.Canvas(recorder);
    GifComposer.paintFrame(painter, canvas, doc, index);
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    picture.dispose();
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) throw StateError('Could not read frame ${index + 1}');
    return data.buffer.asUint8List();
  }

  static Future<File> _outputFile(String name) async {
    // Application Support, not the temp directory: iOS purges temp whenever it
    // feels like it, which used to take the whole Recent row with it.
    final String root = await const MediaGateway().appDirectory();
    final Directory dir = Directory('$root/exports');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    String base = name.replaceAll(RegExp(r'[^A-Za-z0-9-_ ]'), '').trim();
    if (base.isEmpty) base = 'gif-studio';
    if (base.toLowerCase().endsWith('gif')) {
      base = base.substring(0, base.length - 3).trim();
    }
    final String stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    return File('${dir.path}/$base-$stamp.gif');
  }

  static Future<Uint8List> _encode({
    required List<Uint8List> frames,
    required List<int> delaysCs,
    required int width,
    required int height,
    required int colors,
    required int repeat,
    ValueChanged<double>? onProgress,
  }) async {
    final ReceivePort responses = ReceivePort();
    final ReceivePort errors = ReceivePort();
    final Completer<Uint8List> completer = Completer<Uint8List>();

    responses.listen((Object? message) {
      if (message is! Map) return;
      final double? progress = message['progress'] as double?;
      if (progress != null) {
        onProgress?.call(progress);
        return;
      }
      final Uint8List? bytes = message['bytes'] as Uint8List?;
      if (!completer.isCompleted) {
        if (bytes == null) {
          completer.completeError(StateError('The encoder returned nothing'));
        } else {
          completer.complete(bytes);
        }
      }
    });
    errors.listen((Object? error) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Encoding failed: $error'));
      }
    });

    final Isolate isolate = await Isolate.spawn(
      _encodeWorker,
      _EncodeJob(
        port: responses.sendPort,
        frames: frames,
        delaysCs: delaysCs,
        width: width,
        height: height,
        colors: colors,
        repeat: repeat,
      ),
      onError: errors.sendPort,
      debugName: 'gif-encoder',
    );

    try {
      return await completer.future;
    } finally {
      responses.close();
      errors.close();
      isolate.kill(priority: Isolate.beforeNextEvent);
    }
  }

  static void _encodeWorker(_EncodeJob job) {
    final img.GifEncoder encoder = img.GifEncoder(
      numColors: job.colors,
      repeat: job.repeat,
      // A coarser sampling factor keeps quantisation quick without a visible
      // quality drop at GIF colour depths.
      samplingFactor: 16,
      quantizerType: img.QuantizerType.neural,
      dither: img.DitherKernel.floydSteinberg,
    );
    for (int i = 0; i < job.frames.length; i++) {
      final img.Image frame = img.Image.fromBytes(
        width: job.width,
        height: job.height,
        bytes: job.frames[i].buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      encoder.addFrame(frame, duration: job.delaysCs[i]);
      job.port.send(<String, Object?>{'progress': (i + 1) / job.frames.length});
    }
    job.port.send(<String, Object?>{'bytes': encoder.finish()});
  }
}

class _EncodeJob {
  const _EncodeJob({
    required this.port,
    required this.frames,
    required this.delaysCs,
    required this.width,
    required this.height,
    required this.colors,
    required this.repeat,
  });

  final SendPort port;
  final List<Uint8List> frames;
  final List<int> delaysCs;
  final int width;
  final int height;
  final int colors;
  final int repeat;
}
