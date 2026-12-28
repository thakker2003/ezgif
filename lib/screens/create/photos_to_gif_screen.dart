import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/gif/gif_frame.dart';
import '../../core/media/media_gateway.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/premium_route.dart';
import '../../widgets/pressable_scale.dart';
import '../editor/editor_screen.dart';
import '../editor/widgets/panel_kit.dart';
import 'create_shell.dart';

/// Orders a set of photos into frames, then hands them to the editor.
class PhotosToGifScreen extends StatefulWidget {
  const PhotosToGifScreen({super.key, required this.media, required this.source});

  final List<PickedMedia> media;
  final PickSource source;

  @override
  State<PhotosToGifScreen> createState() => _PhotosToGifScreenState();
}

class _PhotosToGifScreenState extends State<PhotosToGifScreen> {
  final MediaGateway _gateway = const MediaGateway();
  late List<PickedMedia> _photos = List<PickedMedia>.of(widget.media);
  int _frameMs = 350;
  int _previewIndex = 0;
  bool _busy = false;

  Future<void> _addMore() async {
    try {
      final List<PickedMedia> picked = await _gateway.pick(
        source: widget.source,
        kind: MediaKind.image,
        limit: 20,
      );
      if (picked.isEmpty || !mounted) return;
      setState(() => _photos = <PickedMedia>[..._photos, ...picked]);
    } on MediaException catch (error) {
      if (mounted) AppFeedback.toast(context, error.message, icon: Icons.info_outline_rounded);
    }
  }

  Future<void> _create() async {
    if (_photos.isEmpty) return;
    setState(() => _busy = true);
    final List<GifFrame> frames = await FrameLoader.fromStills(
      _photos.map((PickedMedia m) => m.path).toList(),
      durationMs: _frameMs,
    );
    if (!mounted) return;
    final GifDocument document = GifDocument.fromFrames(
      name: 'photos.gif',
      frames: frames,
      origin: DocumentOrigin.photos,
    );
    await Navigator.of(context).pushReplacement(
      PremiumPageRoute<GifExportResult>(builder: (_) => EditorScreen(document: document)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double totalSeconds = _photos.length * _frameMs / 1000;
    final int preview = _previewIndex.clamp(0, _photos.isEmpty ? 0 : _photos.length - 1);

    return CreateShell(
      title: 'Photos → GIF',
      busy: _busy,
      busyLabel: 'Building frames…',
      actionLabel: 'Create GIF',
      onAction: _create,
      optionsTitle: 'Sequence',
      preview: Column(
        children: <Widget>[
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: Colors.black,
                width: double.infinity,
                child: _photos.isEmpty
                    ? const Center(
                        child: Text(
                          'No photos selected',
                          style: TextStyle(color: AppColors.textTertiary),
                        ),
                      )
                    : Image.file(
                        File(_photos[preview].path),
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 62,
            child: ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              buildDefaultDragHandles: false,
              padding: EdgeInsets.zero,
              itemCount: _photos.length,
              proxyDecorator: (Widget child, int index, Animation<double> animation) =>
                  Transform.scale(scale: 1.06, child: child),
              // onReorderItem already accounts for the removed item.
              onReorderItem: (int from, int to) {
                setState(() {
                  final PickedMedia moved = _photos.removeAt(from);
                  _photos.insert(to, moved);
                  _previewIndex = to;
                });
                AppFeedback.select();
              },
              itemBuilder: (BuildContext context, int index) {
                final PickedMedia photo = _photos[index];
                return ReorderableDragStartListener(
                  key: ValueKey<String>(photo.path),
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _previewIndex = index),
                      child: Stack(
                        children: <Widget>[
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: index == preview ? AppColors.accentBright : AppColors.border,
                                width: index == preview ? 1.8 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Image.file(File(photo.path), fit: BoxFit.cover),
                            ),
                          ),
                          Positioned(
                            right: -4,
                            top: -4,
                            child: PressableScale(
                              onTap: () => setState(() {
                                _photos.removeAt(index);
                                _previewIndex = 0;
                              }),
                              pressedScale: 0.85,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: AppColors.glass,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0x33FFFFFF)),
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      options: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '${_photos.length} photos',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              '${totalSeconds.toStringAsFixed(1)}s total',
              style: const TextStyle(color: AppColors.textTertiary, fontSize: 12.5),
            ),
          ],
        ),
        const PanelLabel('Frame duration'),
        PanelSlider(
          value: _frameMs.toDouble(),
          min: 60,
          max: 1200,
          valueLabel: '${(_frameMs / 1000).toStringAsFixed(2)} sec',
          onChanged: (double value) => setState(() => _frameMs = value.round()),
        ),
        const PanelHelper('Drag the thumbnails to reorder. Tap one to preview it.'),
        const SizedBox(height: 12),
        PanelSecondaryButton(label: 'Add more photos', onTap: _addMore),
      ],
    );
  }
}
