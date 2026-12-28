import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

enum MediaKind { gif, image, video, livePhoto }

enum PickSource { library, files }

/// One item handed back by the system picker. GIFs arrive untouched so their
/// animation survives; everything else is already normalised to PNG by the
/// native side, because Dart cannot decode HEIC.
class PickedMedia {
  const PickedMedia({
    required this.path,
    required this.kind,
    required this.width,
    required this.height,
    this.frameCount = 1,
    this.durationMs = 0,
    this.stillPath,
    this.livePhotoUnavailable = false,
  });

  final String path;
  final MediaKind kind;
  final int width;
  final int height;
  final int frameCount;
  final int durationMs;

  /// Still frame of a Live Photo (the movie itself is [path]).
  final String? stillPath;

  /// True when a Live Photo was picked but iOS had no motion half for it.
  final bool livePhotoUnavailable;

  String get fileName => path.split('/').last;

  bool get isAnimated => kind == MediaKind.gif && frameCount > 1;

  static PickedMedia fromMap(Map<Object?, Object?> map) {
    final String kindName = (map['kind'] as String?) ?? 'image';
    return PickedMedia(
      path: map['path'] as String,
      kind: MediaKind.values.firstWhere(
        (MediaKind k) => k.name == kindName,
        orElse: () => MediaKind.image,
      ),
      width: (map['width'] as int?) ?? 0,
      height: (map['height'] as int?) ?? 0,
      frameCount: (map['frameCount'] as int?) ?? 1,
      durationMs: (map['durationMs'] as int?) ?? 0,
      stillPath: (map['stillPath'] as String?)?.isEmpty ?? true
          ? null
          : map['stillPath'] as String?,
      livePhotoUnavailable: (map['livePhotoUnavailable'] as bool?) ?? false,
    );
  }
}

class VideoInfo {
  const VideoInfo({required this.durationMs, required this.width, required this.height});

  final int durationMs;
  final int width;
  final int height;
}

class ExtractedFrames {
  const ExtractedFrames({required this.paths, required this.startMs, required this.endMs});

  final List<String> paths;
  final int startMs;
  final int endMs;
}

/// Thrown with a message that is safe to show the user.
class MediaException implements Exception {
  MediaException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thin wrapper over the native `gif_studio/media` channel implemented in the
/// Runner target (see `ios/Runner/MediaChannel.swift`). No plugins involved.
class MediaGateway {
  const MediaGateway();

  static const MethodChannel _channel = MethodChannel('gif_studio/media');

  /// Only one system picker can be on screen at a time, so overlapping calls —
  /// a double tap, or a second feature opened before the first settled — queue
  /// behind each other instead of racing into "a picker is already open".
  static Future<void> _pickerQueue = Future<void>.value();

  Future<List<PickedMedia>> pick({
    required PickSource source,
    required MediaKind kind,
    int limit = 1,
    int maxEdge = 1440,
  }) {
    final Completer<void> slot = Completer<void>();
    final Future<void> ahead = _pickerQueue;
    _pickerQueue = slot.future;
    return ahead
        .then(
          (_) => _pick(source: source, kind: kind, limit: limit, maxEdge: maxEdge),
        )
        .whenComplete(slot.complete);
  }

  Future<List<PickedMedia>> _pick({
    required PickSource source,
    required MediaKind kind,
    required int limit,
    required int maxEdge,
  }) async {
    final List<Object?>? raw = await _invoke<List<Object?>>('pick', <String, Object?>{
      'source': source.name,
      'kind': kind.name,
      'limit': limit,
      'maxEdge': maxEdge,
    });
    if (raw == null) return const <PickedMedia>[];
    return raw.whereType<Map<Object?, Object?>>().map(PickedMedia.fromMap).toList(growable: false);
  }

  Future<VideoInfo> videoInfo(String path) async {
    final Map<Object?, Object?>? map = await _invoke<Map<Object?, Object?>>(
      'videoInfo',
      <String, Object?>{'path': path},
    );
    if (map == null) throw MediaException('Could not read that video');
    return VideoInfo(
      durationMs: (map['durationMs'] as int?) ?? 0,
      width: (map['width'] as int?) ?? 0,
      height: (map['height'] as int?) ?? 0,
    );
  }

  Future<ExtractedFrames> videoFrames({
    required String path,
    required int startMs,
    required int endMs,
    required int count,
    int maxEdge = 480,
  }) async {
    final Map<Object?, Object?>? map = await _invoke<Map<Object?, Object?>>(
      'videoFrames',
      <String, Object?>{
        'path': path,
        'startMs': startMs,
        'endMs': endMs,
        'count': count,
        'maxEdge': maxEdge,
      },
    );
    final List<String> paths = ((map?['paths'] as List<Object?>?) ?? const <Object?>[])
        .cast<String>();
    if (paths.isEmpty) throw MediaException('No frames could be read from that video');
    return ExtractedFrames(
      paths: paths,
      startMs: (map?['startMs'] as int?) ?? startMs,
      endMs: (map?['endMs'] as int?) ?? endMs,
    );
  }

  Future<bool> saveGifToPhotos(String path) async {
    return await _invoke<bool>('saveGifToPhotos', <String, Object?>{'path': path}) ?? false;
  }

  Future<void> share(String path) async {
    await _invoke<bool>('share', <String, Object?>{'path': path});
  }

  /// Opens a link (mailto:, https:, …) in whichever app owns it.
  Future<bool> openUrl(String url) async {
    return await _invoke<bool>('openUrl', <String, Object?>{'url': url}) ?? false;
  }

  /// The app's own persistent directory: where exports, the Recent index and
  /// the signed-in user are kept.
  ///
  /// Falls back to the temp directory for any reason at all — off-device, a
  /// channel failure, an uninitialised binding in a unit test. Somewhere to
  /// write always beats an exception out of an export.
  Future<String> appDirectory() async {
    try {
      final String? path = await _channel.invokeMethod<String>('appDirectory');
      if (path != null && path.isNotEmpty) return path;
    } on Object {
      // Fall through to the temp directory.
    }
    return '${Directory.systemTemp.path}/gif_studio';
  }

  Future<T?> _invoke<T>(String method, Map<String, Object?> args) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (error) {
      throw MediaException(switch (error.code) {
        'denied' => 'EZGIF needs photo access for that. You can grant it in Settings.',
        'busy' => 'A picker is already open',
        'decode_failed' => error.message ?? 'That file could not be read',
        _ => error.message ?? 'Something went wrong talking to the system',
      });
    } on MissingPluginException {
      throw MediaException('This feature needs the iOS build of EZGIF');
    }
  }
}
