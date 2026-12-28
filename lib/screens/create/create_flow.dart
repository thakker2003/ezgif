import 'package:flutter/material.dart';

import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/gif/gif_frame.dart';
import '../../core/media/media_gateway.dart';
import '../../models/quick_tool.dart';
import '../../utils/app_feedback.dart';
import '../../widgets/premium_route.dart';
import '../editor/editor_screen.dart';
import 'movie_to_gif_screen.dart';
import 'source_picker.dart';
import 'photos_to_gif_screen.dart';

/// Every route into the editor. Each entry point asks where the media comes
/// from, pulls it in through the native picker, then opens the right screen.
abstract final class CreateFlow {
  static const MediaGateway _media = MediaGateway();

  /// Home's hero card: pick an existing GIF (or a still) and edit it.
  static Future<void> editGif(BuildContext context, PickSource source) async {
    try {
      final List<PickedMedia> picked = await _media.pick(
        source: source,
        kind: MediaKind.image,
        limit: 1,
      );
      if (!context.mounted) return;
      if (picked.isEmpty) return;
      final PickedMedia media = picked.first;
      final List<GifFrame> frames = await FrameLoader.fromImageFile(media.path);
      if (!context.mounted) return;
      if (frames.isEmpty) return;
      await _openEditor(
        context,
        GifDocument.fromFrames(
          name: media.isAnimated ? media.fileName : 'photo.gif',
          frames: frames,
          origin: GifDocument.originFor(media),
          sourcePath: media.path,
          note: frames.length == 1
              ? 'That is a still image, so it starts as one frame. Add frames or drop the speed to build motion.'
              : null,
        ),
      );
    } on MediaException catch (error) {
      if (!context.mounted) return;
      _report(context, error);
    }
  }

  /// A Quick Tool: ask for a GIF, then open the editor on that tool.
  static Future<void> startTool(
    BuildContext context,
    QuickTool tool, {
    required String heroTag,
    required Widget artwork,
  }) async {
    final PickSource? source = await _askSource(
      context,
      heroTag: heroTag,
      artwork: artwork,
      title: tool.title,
      subtitle: '${tool.subtitle}. Choose a GIF to work on.',
      librarySubtitle: 'Pick a GIF or photo',
      filesSubtitle: 'Import a GIF file',
    );
    if (source == null || !context.mounted) return;
    try {
      final List<PickedMedia> picked = await _media.pick(
        source: source,
        kind: MediaKind.image,
        limit: 1,
      );
      if (!context.mounted) return;
      if (picked.isEmpty) return;
      final PickedMedia media = picked.first;
      final List<GifFrame> frames = await FrameLoader.fromImageFile(media.path);
      if (!context.mounted) return;
      if (frames.isEmpty) return;
      await _push(
        context,
        EditorScreen(
          document: GifDocument.fromFrames(
            name: media.isAnimated ? media.fileName : 'photo.gif',
            frames: frames,
            origin: GifDocument.originFor(media),
            sourcePath: media.path,
          ),
          initialTool: tool.target.tool,
          initialMoreOption: tool.target.more,
        ),
      );
    } on MediaException catch (error) {
      if (!context.mounted) return;
      _report(context, error);
    }
  }

  static Future<void> startVideo(
    BuildContext context, {
    required String heroTag,
    required Widget artwork,
  }) async {
    final PickSource? source = await _askSource(
      context,
      heroTag: heroTag,
      artwork: artwork,
      title: 'Video → GIF',
      subtitle: 'Trim a clip and turn it into frames.',
      librarySubtitle: 'Pick a video',
      filesSubtitle: 'Import a movie file',
    );
    if (source == null || !context.mounted) return;
    try {
      final List<PickedMedia> picked = await _media.pick(
        source: source,
        kind: MediaKind.video,
        limit: 1,
      );
      if (!context.mounted) return;
      if (picked.isEmpty) return;
      await _push(context, MovieToGifScreen(media: picked.first, isLivePhoto: false));
    } on MediaException catch (error) {
      if (!context.mounted) return;
      _report(context, error);
    }
  }

  static Future<void> startPhotos(
    BuildContext context, {
    required String heroTag,
    required Widget artwork,
  }) async {
    final PickSource? source = await _askSource(
      context,
      heroTag: heroTag,
      artwork: artwork,
      title: 'Photos → GIF',
      subtitle: 'Pick a few photos and set the pace.',
      librarySubtitle: 'Pick up to 20 photos',
      filesSubtitle: 'Import image files',
    );
    if (source == null || !context.mounted) return;
    try {
      final List<PickedMedia> picked = await _media.pick(
        source: source,
        kind: MediaKind.image,
        limit: 20,
      );
      if (!context.mounted) return;
      if (picked.isEmpty) return;
      await _push(context, PhotosToGifScreen(media: picked, source: source));
    } on MediaException catch (error) {
      if (!context.mounted) return;
      _report(context, error);
    }
  }

  static Future<void> startLivePhoto(
    BuildContext context, {
    required String heroTag,
    required Widget artwork,
  }) async {
    final PickSource? source = await _askSource(
      context,
      heroTag: heroTag,
      artwork: artwork,
      title: 'Live Photo → GIF',
      subtitle: 'Uses the motion half of a Live Photo.',
      librarySubtitle: 'Pick a Live Photo',
      filesSubtitle: 'Import a .mov file',
    );
    if (source == null || !context.mounted) return;
    try {
      final List<PickedMedia> picked = await _media.pick(
        source: source,
        // From Files a Live Photo can only arrive as its movie half.
        kind: source == PickSource.library ? MediaKind.livePhoto : MediaKind.video,
        limit: 1,
      );
      if (!context.mounted) return;
      if (picked.isEmpty) return;
      final PickedMedia media = picked.first;

      if (media.kind == MediaKind.livePhoto || media.kind == MediaKind.video) {
        await _push(context, MovieToGifScreen(media: media, isLivePhoto: true));
        return;
      }

      // iOS had no motion half for this asset — say so, and animate the still.
      final List<GifFrame> frames = await FrameLoader.synthesiseMotion(media.path);
      if (!context.mounted) return;
      await _openEditor(
        context,
        GifDocument.fromFrames(
          name: 'live-photo.gif',
          frames: frames,
          origin: DocumentOrigin.livePhoto,
          sourcePath: media.path,
          note:
              'This Live Photo had no motion data, so the movement here is '
              'synthesised from the still.',
        ),
      );
    } on MediaException catch (error) {
      if (!context.mounted) return;
      _report(context, error);
    }
  }

  /// Reopens a GIF this app exported earlier.
  static Future<void> reopen(BuildContext context, String path, String name) async {
    final List<GifFrame> frames = await FrameLoader.fromImageFile(path);
    if (!context.mounted) return;
    if (frames.isEmpty) return;
    await _openEditor(
      context,
      GifDocument.fromFrames(
        name: name.endsWith('.gif') ? name : '$name.gif',
        frames: frames,
        origin: DocumentOrigin.gif,
        sourcePath: path,
      ),
    );
  }

  // --------------------------------------------------------------- internals

  static Future<PickSource?> _askSource(
    BuildContext context, {
    required String heroTag,
    required Widget artwork,
    required String title,
    required String subtitle,
    required String librarySubtitle,
    required String filesSubtitle,
  }) {
    return showSourcePicker(
      context,
      heroTag: heroTag,
      title: title,
      subtitle: subtitle,
      artwork: artwork,
      librarySubtitle: librarySubtitle,
      filesSubtitle: filesSubtitle,
    );
  }

  static Future<void> _openEditor(BuildContext context, GifDocument document) =>
      _push(context, EditorScreen(document: document));

  static Future<void> _push(BuildContext context, Widget screen) async {
    final GifExportResult? result = await Navigator.of(
      context,
    ).push<GifExportResult>(PremiumPageRoute<GifExportResult>(builder: (_) => screen));
    // ExportSheet already filed it under Recent; this is just the confirmation.
    if (result == null) return;
    if (context.mounted) {
      AppFeedback.toast(
        context,
        'Saved · ${result.readableSize}',
        icon: Icons.check_circle_outline_rounded,
      );
    }
  }

  static void _report(BuildContext context, MediaException error) {
    if (!context.mounted) return;
    AppFeedback.toast(context, error.message, icon: Icons.info_outline_rounded);
  }
}
