import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'edit_state.dart';
import 'gif_document.dart';

/// Geometry of the exported canvas: the padded canvas plus where the cropped
/// artwork sits inside it.
class ComposedLayout {
  const ComposedLayout({required this.canvas, required this.content});

  final ui.Size canvas;
  final ui.Rect content;

  /// Content rect expressed in 0…1 of the canvas, so it can be re-applied at
  /// any preview scale.
  ui.Rect get contentFraction => ui.Rect.fromLTRB(
    content.left / canvas.width,
    content.top / canvas.height,
    content.right / canvas.width,
    content.bottom / canvas.height,
  );
}

/// Draws a document frame. The editor preview and the exporter both go through
/// here, so what you see really is what gets encoded.
abstract final class GifComposer {
  static ComposedLayout layout(GifDocument doc) {
    final ui.Size content = fitWithin(doc.croppedSize, doc.output.maxEdge);
    final double? ratio = doc.output.canvasFit.ratio;
    if (ratio == null) {
      return ComposedLayout(
        canvas: content,
        content: ui.Rect.fromLTWH(0, 0, content.width, content.height),
      );
    }
    ui.Size canvas = content.width / content.height > ratio
        ? ui.Size(content.width, content.width / ratio)
        : ui.Size(content.height * ratio, content.height);
    double scale = 1;
    final double longest = math.max(canvas.width, canvas.height);
    if (longest > doc.output.maxEdge) scale = doc.output.maxEdge / longest;
    canvas = ui.Size(
      (canvas.width * scale).roundToDouble(),
      (canvas.height * scale).roundToDouble(),
    );
    final ui.Size scaledContent = ui.Size(content.width * scale, content.height * scale);
    return ComposedLayout(
      canvas: canvas,
      content: ui.Rect.fromCenter(
        center: ui.Offset(canvas.width / 2, canvas.height / 2),
        width: scaledContent.width,
        height: scaledContent.height,
      ),
    );
  }

  /// Paints frame [index] of [doc] into a box of [size].
  ///
  /// [size] does not have to be the export size — everything is normalised, so
  /// the same call renders a thumbnail, the on-screen stage or the final frame.
  static void paintFrame(
    ui.Canvas canvas,
    ui.Size size,
    GifDocument doc,
    int index, {
    bool withText = true,
    bool withBackground = true,
  }) {
    if (doc.frames.isEmpty) return;
    final int frameIndex = index.clamp(0, doc.frames.length - 1);
    final ComposedLayout box = layout(doc);
    final ui.Rect fraction = box.contentFraction;
    final ui.Rect dest = ui.Rect.fromLTRB(
      fraction.left * size.width,
      fraction.top * size.height,
      fraction.right * size.width,
      fraction.bottom * size.height,
    );

    if (withBackground) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, size.width, size.height),
        ui.Paint()..color = doc.output.background,
      );
    }

    paintArtwork(canvas, dest, doc, frameIndex);

    if (withText) {
      final int timeMs = doc.outputFrameStartMs(frameIndex);
      for (final TextOverlay overlay in doc.texts) {
        if (!overlay.visibleAt(timeMs, doc.outputDurationMs)) continue;
        paintText(canvas, size, overlay);
      }
      if (doc.output.watermark) {
        paintWatermark(canvas, size, doc.output.resolvedWatermarkText);
      }
    }
  }

  /// Draws just the artwork (crop + orientation + effect) into [dest].
  static void paintArtwork(ui.Canvas canvas, ui.Rect dest, GifDocument doc, int frameIndex) {
    final ui.Image image = doc.frames[frameIndex].image;
    final ui.Size source = doc.sourceSize;
    final ui.Size rotated = doc.rotatedSize;
    final ui.Rect crop = doc.crop.rect;

    final ui.Paint paint = ui.Paint()
      ..filterQuality = ui.FilterQuality.medium
      ..isAntiAlias = true;
    final ColorFilter? filter = doc.effect.colorFilter;
    if (filter != null) paint.colorFilter = filter;
    final double sigma = doc.effect.blurSigma;
    if (sigma > 0.01) {
      paint.imageFilter = ui.ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: ui.TileMode.decal,
      );
    }

    canvas.save();
    canvas.clipRect(dest);
    canvas.translate(dest.left, dest.top);
    canvas.scale(
      dest.width / math.max(1, crop.width * rotated.width),
      dest.height / math.max(1, crop.height * rotated.height),
    );
    canvas.translate(-crop.left * rotated.width, -crop.top * rotated.height);
    _applyOrientation(canvas, doc, source, rotated);
    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, source.width, source.height),
      paint,
    );
    canvas.restore();
  }

  /// Maps source pixels into the rotated/flipped space the crop rect uses.
  static void _applyOrientation(
    ui.Canvas canvas,
    GifDocument doc,
    ui.Size source,
    ui.Size rotated,
  ) {
    switch (doc.crop.quarterTurns % 4) {
      case 1:
        canvas.translate(rotated.width, 0);
        canvas.rotate(math.pi / 2);
      case 2:
        canvas.translate(rotated.width, rotated.height);
        canvas.rotate(math.pi);
      case 3:
        canvas.translate(0, rotated.height);
        canvas.rotate(math.pi * 3 / 2);
      default:
        break;
    }
    if (doc.crop.flipH) {
      canvas.translate(source.width, 0);
      canvas.scale(-1, 1);
    }
    if (doc.crop.flipV) {
      canvas.translate(0, source.height);
      canvas.scale(1, -1);
    }
  }

  // -------------------------------------------------------------------- text

  static TextPainter textPainter(TextOverlay overlay, ui.Size size) {
    final double fontSize = math.max(6, overlay.sizeFactor * size.height);
    final TextStyle style = TextStyle(
      color: overlay.color,
      fontSize: fontSize,
      fontFamily: overlay.font.family,
      fontWeight: overlay.bold ? FontWeight.w800 : overlay.font.weight,
      fontStyle: overlay.italic ? FontStyle.italic : FontStyle.normal,
      letterSpacing: overlay.letterSpacing * fontSize,
      height: 1.15,
      decoration: TextDecoration.combine(<TextDecoration>[
        if (overlay.underline) TextDecoration.underline,
        if (overlay.strike) TextDecoration.lineThrough,
      ]),
      decorationColor: overlay.color,
      shadows: overlay.shadow
          ? <ui.Shadow>[
              ui.Shadow(
                color: const ui.Color(0xB3000000),
                blurRadius: fontSize * 0.22,
                offset: ui.Offset(0, fontSize * 0.06),
              ),
            ]
          : null,
    );
    return TextPainter(
      text: TextSpan(text: overlay.text, style: style),
      textAlign: switch (overlay.align) {
        TextAlignChoice.left => TextAlign.left,
        TextAlignChoice.center => TextAlign.center,
        TextAlignChoice.right => TextAlign.right,
        TextAlignChoice.justify => TextAlign.justify,
      },
      textDirection: TextDirection.ltr,
      maxLines: 4,
    )..layout(maxWidth: math.max(24, size.width * overlay.widthFactor));
  }

  static void paintText(ui.Canvas canvas, ui.Size size, TextOverlay overlay) {
    if (overlay.text.trim().isEmpty) return;
    final TextPainter painter = textPainter(overlay, size);
    canvas.save();
    canvas.translate(overlay.center.dx * size.width, overlay.center.dy * size.height);
    if (overlay.rotation != 0) canvas.rotate(overlay.rotation);
    painter.paint(canvas, ui.Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
    painter.dispose();
  }

  /// On-screen bounds of an overlay, for hit testing and handles.
  static ui.Rect textBounds(TextOverlay overlay, ui.Size size) {
    final TextPainter painter = textPainter(overlay, size);
    final ui.Rect rect = ui.Rect.fromCenter(
      center: ui.Offset(overlay.center.dx * size.width, overlay.center.dy * size.height),
      width: painter.width,
      height: painter.height,
    );
    painter.dispose();
    return rect;
  }

  static void paintWatermark(
    ui.Canvas canvas,
    ui.Size size, [
    String text = OutputSettings.defaultWatermark,
  ]) {
    if (text.trim().isEmpty) return;
    final double fontSize = math.max(9, size.height * 0.038);
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const ui.Color(0xCCFFFFFF),
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          letterSpacing: fontSize * 0.02,
          shadows: <ui.Shadow>[
            ui.Shadow(color: const ui.Color(0x99000000), blurRadius: fontSize * 0.4),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: size.width * 0.8);
    final double pad = size.shortestSide * 0.035;
    painter.paint(
      canvas,
      ui.Offset(size.width - painter.width - pad, size.height - painter.height - pad),
    );
    painter.dispose();
  }
}
