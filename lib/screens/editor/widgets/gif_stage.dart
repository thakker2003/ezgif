import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/gif/edit_state.dart';
import '../../../core/gif/gif_composer.dart';
import '../../../core/gif/gif_document.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/app_feedback.dart';
import '../editor_controller.dart';

/// Paints one composed frame of a document — used by the stage, the effect
/// thumbnails and the frame strip.
class DocumentFramePainter extends CustomPainter {
  const DocumentFramePainter({
    required this.document,
    required this.frameIndex,
    this.withText = true,
    this.withBackground = true,
  });

  final GifDocument document;
  final int frameIndex;
  final bool withText;
  final bool withBackground;

  @override
  void paint(Canvas canvas, Size size) {
    GifComposer.paintFrame(
      canvas,
      size,
      document,
      frameIndex,
      withText: withText,
      withBackground: withBackground,
    );
  }

  @override
  bool shouldRepaint(DocumentFramePainter old) =>
      old.document != document ||
      old.frameIndex != frameIndex ||
      old.withText != withText ||
      old.withBackground != withBackground;
}

/// The editor's preview area. Shows the composed GIF, and switches to a live
/// crop overlay or draggable text handles depending on the active tool.
class GifStage extends StatelessWidget {
  const GifStage({super.key, required this.controller, this.onFullscreen});

  final EditorController controller;
  final VoidCallback? onFullscreen;

  @override
  Widget build(BuildContext context) {
    final GifDocument doc = controller.document;
    final bool cropping = controller.tool == EditorTool.crop;
    final GifDocument staged = cropping
        ? doc.copyWith(crop: doc.crop.copyWith(rect: const Rect.fromLTRB(0, 0, 1, 1)))
        : doc;
    final ComposedLayout layout = GifComposer.layout(staged);
    final double aspect = layout.canvas.width / math.max(1, layout.canvas.height);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        double width = constraints.maxWidth;
        double height = width / aspect;
        if (height > constraints.maxHeight) {
          height = constraints.maxHeight;
          width = height * aspect;
        }
        final Size box = Size(width, height);

        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CustomPaint(
                    painter: DocumentFramePainter(
                      document: staged,
                      frameIndex: controller.displayFrame,
                      withText: !cropping,
                    ),
                  ),
                  if (cropping)
                    CropOverlay(
                      rect: doc.crop.rect,
                      locked: doc.crop.locked,
                      aspect: doc.crop.aspect.ratio,
                      onChanged: (Rect next) =>
                          controller.updateCrop(doc.crop.copyWith(rect: next, aspectId: 'custom')),
                    ),
                  if (controller.tool == EditorTool.text)
                    TextOverlayLayer(controller: controller, box: box),
                  if (onFullscreen != null && !cropping)
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: _StageButton(icon: Icons.fullscreen_rounded, onTap: onFullscreen!),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StageButton extends StatelessWidget {
  const _StageButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        AppFeedback.tap();
        onTap();
      },
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.glass,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0x1FFFFFFF)),
        ),
        child: Icon(icon, size: 17, color: Colors.white),
      ),
    );
  }
}

/// Rule-of-thirds crop frame with eight draggable handles.
class CropOverlay extends StatelessWidget {
  const CropOverlay({
    super.key,
    required this.rect,
    required this.onChanged,
    this.aspect,
    this.locked = false,
  });

  final Rect rect;
  final ValueChanged<Rect> onChanged;
  final double? aspect;
  final bool locked;

  static const double _handle = 26;
  static const double _minSize = 0.12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = constraints.biggest;
        final Rect pixels = Rect.fromLTRB(
          rect.left * size.width,
          rect.top * size.height,
          rect.right * size.width,
          rect.bottom * size.height,
        );

        void moveBy(Offset delta) {
          final double dx = delta.dx / size.width;
          final double dy = delta.dy / size.height;
          double left = rect.left + dx;
          double top = rect.top + dy;
          left = left.clamp(0.0, 1 - rect.width);
          top = top.clamp(0.0, 1 - rect.height);
          onChanged(Rect.fromLTWH(left, top, rect.width, rect.height));
        }

        void dragCorner(Alignment corner, Offset delta) {
          final double dx = delta.dx / size.width;
          final double dy = delta.dy / size.height;
          double left = rect.left;
          double top = rect.top;
          double right = rect.right;
          double bottom = rect.bottom;
          if (corner.x <= 0) left = math.min(right - _minSize, math.max(0, left + dx));
          if (corner.x >= 0) right = math.max(left + _minSize, math.min(1, right + dx));
          if (corner.y <= 0) top = math.min(bottom - _minSize, math.max(0, top + dy));
          if (corner.y >= 0) bottom = math.max(top + _minSize, math.min(1, bottom + dy));

          Rect next = Rect.fromLTRB(left, top, right, bottom);
          final double? ratio = locked
              ? (rect.width * size.width) / (rect.height * size.height)
              : aspect;
          if (ratio != null) {
            // Keep the ratio by trimming the axis that grew too much.
            final double targetHeight = (next.width * size.width) / ratio / size.height;
            if (targetHeight <= 1) {
              next = corner.y <= 0
                  ? Rect.fromLTRB(next.left, next.bottom - targetHeight, next.right, next.bottom)
                  : Rect.fromLTRB(next.left, next.top, next.right, next.top + targetHeight);
            }
          }
          if (next.top < 0 || next.bottom > 1 || next.left < 0 || next.right > 1) return;
          onChanged(next);
        }

        return Stack(
          children: <Widget>[
            // Dim everything outside the crop.
            Positioned.fill(
              child: CustomPaint(painter: _CropScrimPainter(rect: rect)),
            ),
            Positioned.fromRect(
              rect: pixels,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanUpdate: (DragUpdateDetails d) => moveBy(d.delta),
                child: const SizedBox.expand(),
              ),
            ),
            for (final Alignment corner in const <Alignment>[
              Alignment.topLeft,
              Alignment.topRight,
              Alignment.bottomLeft,
              Alignment.bottomRight,
            ])
              Positioned(
                left: (corner.x <= 0 ? pixels.left : pixels.right) - _handle / 2,
                top: (corner.y <= 0 ? pixels.top : pixels.bottom) - _handle / 2,
                width: _handle,
                height: _handle,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (DragUpdateDetails d) => dragCorner(corner, d.delta),
                  child: const Center(child: _CropHandle(corner: true)),
                ),
              ),
            for (final Alignment edge in const <Alignment>[
              Alignment.topCenter,
              Alignment.bottomCenter,
              Alignment.centerLeft,
              Alignment.centerRight,
            ])
              Positioned(
                left: switch (edge.x) {
                  -1 => pixels.left - _handle / 2,
                  1 => pixels.right - _handle / 2,
                  _ => pixels.center.dx - _handle / 2,
                },
                top: switch (edge.y) {
                  -1 => pixels.top - _handle / 2,
                  1 => pixels.bottom - _handle / 2,
                  _ => pixels.center.dy - _handle / 2,
                },
                width: _handle,
                height: _handle,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (DragUpdateDetails d) => dragCorner(edge, d.delta),
                  child: Center(child: _CropHandle(vertical: edge.x != 0)),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CropHandle extends StatelessWidget {
  const _CropHandle({this.corner = false, this.vertical = false});

  final bool corner;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final double w = corner ? 13 : (vertical ? 5 : 20);
    final double h = corner ? 13 : (vertical ? 20 : 5);
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: corner ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: corner ? null : BorderRadius.circular(3),
        boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x66000000), blurRadius: 4)],
      ),
    );
  }
}

class _CropScrimPainter extends CustomPainter {
  const _CropScrimPainter({required this.rect});

  final Rect rect;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect box = Rect.fromLTRB(
      rect.left * size.width,
      rect.top * size.height,
      rect.right * size.width,
      rect.bottom * size.height,
    );
    final Path scrim = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRect(box)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(scrim, Paint()..color = const Color(0x8C000000));

    final Paint line = Paint()
      ..color = const Color(0x59FFFFFF)
      ..strokeWidth = 1;
    for (int i = 1; i < 3; i++) {
      final double x = box.left + box.width * i / 3;
      final double y = box.top + box.height * i / 3;
      canvas.drawLine(Offset(x, box.top), Offset(x, box.bottom), line);
      canvas.drawLine(Offset(box.left, y), Offset(box.right, y), line);
    }
    canvas.drawRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_CropScrimPainter old) => old.rect != rect;
}

/// Drag / scale / rotate handles for the text overlays.
class TextOverlayLayer extends StatelessWidget {
  const TextOverlayLayer({super.key, required this.controller, required this.box});

  final EditorController controller;
  final Size box;

  @override
  Widget build(BuildContext context) {
    final List<TextOverlay> texts = controller.document.texts;
    return Stack(
      children: <Widget>[
        for (final TextOverlay overlay in texts)
          _TextHandles(
            key: ValueKey<String>(overlay.id),
            overlay: overlay,
            box: box,
            selected: overlay.id == controller.selectedTextId,
            onSelect: () => controller.selectText(overlay.id),
            onChanged: (TextOverlay next, bool commit) =>
                controller.updateText(next, history: commit),
          ),
      ],
    );
  }
}

class _TextHandles extends StatelessWidget {
  const _TextHandles({
    super.key,
    required this.overlay,
    required this.box,
    required this.selected,
    required this.onSelect,
    required this.onChanged,
  });

  final TextOverlay overlay;
  final Size box;
  final bool selected;
  final VoidCallback onSelect;
  final void Function(TextOverlay overlay, bool commit) onChanged;

  @override
  Widget build(BuildContext context) {
    final Rect bounds = GifComposer.textBounds(overlay, box).inflate(10);

    return Positioned.fromRect(
      rect: bounds,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: onSelect,
        onPanStart: (_) => onSelect(),
        onPanUpdate: (DragUpdateDetails d) {
          onChanged(
            overlay.copyWith(
              center: Offset(
                (overlay.center.dx + d.delta.dx / box.width).clamp(0.04, 0.96),
                (overlay.center.dy + d.delta.dy / box.height).clamp(0.04, 0.96),
              ),
            ),
            false,
          );
        },
        onPanEnd: (_) => onChanged(overlay, true),
        child: IgnorePointer(
          ignoring: true,
          child: AnimatedOpacity(
            opacity: selected ? 1 : 0.35,
            duration: const Duration(milliseconds: 180),
            child: CustomPaint(painter: _TextFramePainter(selected: selected)),
          ),
        ),
      ),
    );
  }
}

class _TextFramePainter extends CustomPainter {
  const _TextFramePainter({required this.selected});

  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = selected ? AppColors.accentBright : const Color(0x80FFFFFF);

    // Dashed rectangle.
    const double dash = 6;
    const double gap = 4;
    final Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);
    for (final bool horizontal in const <bool>[true, false]) {
      final double length = horizontal ? size.width : size.height;
      for (double t = 0; t < length; t += dash + gap) {
        final double end = math.min(t + dash, length);
        if (horizontal) {
          canvas.drawLine(Offset(t, 0), Offset(end, 0), stroke);
          canvas.drawLine(Offset(t, size.height), Offset(end, size.height), stroke);
        } else {
          canvas.drawLine(Offset(0, t), Offset(0, end), stroke);
          canvas.drawLine(Offset(size.width, t), Offset(size.width, end), stroke);
        }
      }
    }

    if (!selected) return;
    final Paint dot = Paint()..color = Colors.white;
    for (final Offset corner in <Offset>[
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawCircle(corner, 3.4, dot);
    }
  }

  @override
  bool shouldRepaint(_TextFramePainter old) => old.selected != selected;
}
