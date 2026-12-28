import 'dart:async';

import '../../core/cloud/cloud_gif_store.dart';
import '../../core/gif/gif_document.dart';
import '../../core/gif/gif_exporter.dart';
import '../../core/media/media_gateway.dart';
import '../../data/project_store.dart';

/// Everything that happens to a finished GIF, in one place: encode it, hand it
/// to Photos or the share sheet, file it under Recent and copy it to the cloud.
///
/// Both export routes — the loading screen and the sheet's Share button — go
/// through here, so a GIF can never reach Photos without reaching Recent.
abstract final class ExportPipeline {
  static const MediaGateway _media = MediaGateway();

  static Future<GifExportResult> run(
    GifDocument document, {
    required bool saveToPhotos,
    void Function(double progress)? onProgress,
  }) async {
    final GifExportResult result = await GifExporter.export(
      document,
      onProgress: onProgress,
    );
    if (saveToPhotos) {
      final bool saved = await _media.saveGifToPhotos(result.path);
      if (!saved) throw MediaException('Photos would not accept the file');
    } else {
      await _media.share(result.path);
    }
    ProjectStore.addExport(result, name: document.name);
    // Best-effort cloud copy; nothing waits on it.
    unawaited(CloudGifStore.recordExport(result, document));
    return result;
  }
}
