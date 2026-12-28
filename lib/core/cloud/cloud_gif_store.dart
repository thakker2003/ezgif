import 'dart:io';

import 'package:flutter/foundation.dart';

import '../gif/gif_document.dart';
import '../gif/gif_exporter.dart';
import 'firebase_options.dart';
import 'firebase_rest.dart';

/// EZGIF's cloud side: every device gets an anonymous Firebase user recorded in
/// the `EZGIF` collection, and every exported GIF is uploaded to Storage and
/// listed under that user.
///
/// All of it is best-effort. Exporting, saving to Photos and the Recent row
/// work exactly the same with no network, so nothing here is ever awaited on a
/// path the user is waiting behind, and no failure surfaces as an error.
abstract final class CloudGifStore {
  /// Top-level Firestore collection holding one document per user.
  static const String collection = 'EZGIF';

  /// Per-user sub-collection of the GIFs they exported.
  static const String gifsSubcollection = 'gifs';

  static FirebaseRest? _client;
  static Future<FirebaseRest?>? _starting;

  /// The signed-in user id, once there is one. Null until sign-in lands (or
  /// forever, if the plist is missing or the network is down).
  static final ValueNotifier<String?> userId = ValueNotifier<String?>(null);

  static Future<FirebaseRest?> _connect() {
    if (_client != null) return Future<FirebaseRest?>.value(_client);
    return _starting ??= _open().whenComplete(() => _starting = null);
  }

  static Future<FirebaseRest?> _open() async {
    final FirebaseOptions? options = await FirebaseOptions.load();
    if (options == null) return null;
    return _client = FirebaseRest(options);
  }

  /// Signs the device in and writes its user document. Safe to call at launch;
  /// it returns immediately on a device that has already been registered.
  static Future<void> ensureUser() async {
    try {
      final FirebaseRest? client = await _connect();
      if (client == null) return;
      final FirebaseSession session = await client.session();
      userId.value = session.uid;
      await client.setDocument(
        path: '$collection/${session.uid}',
        fields: <String, Object?>{
          'uid': session.uid,
          'platform': Platform.operatingSystem,
          'lastSeenAt': DateTime.now(),
          // Only on the run that created the account — a merge lists the fields
          // it writes, so including this every launch would keep resetting it.
          if (session.isNew) 'createdAt': DateTime.now(),
        },
      );
    } on Object catch (error) {
      _report('sign-in', error);
    }
  }

  /// Uploads one finished GIF and lists it under the user.
  ///
  /// Returns the download URL, or null when the cloud is unreachable.
  static Future<String?> recordExport(GifExportResult result, GifDocument document) async {
    try {
      final FirebaseRest? client = await _connect();
      if (client == null) return null;
      final FirebaseSession session = await client.session();
      userId.value = session.uid;

      final File file = File(result.path);
      if (!file.existsSync()) return null;

      final String gifId = result.path.split('/').last.replaceAll(RegExp(r'\.gif$'), '');
      final String url = await client.uploadFile(
        file: file,
        objectPath: '$collection/${session.uid}/$gifId.gif',
      );

      await client.setDocument(
        path: '$collection/${session.uid}/$gifsSubcollection/$gifId',
        fields: <String, Object?>{
          'name': document.name,
          'url': url,
          'storagePath': '$collection/${session.uid}/$gifId.gif',
          'bytes': result.byteLength,
          'width': result.size.width.round(),
          'height': result.size.height.round(),
          'frames': result.frameCount,
          'durationMs': result.durationMs,
          'origin': document.origin.name,
          'createdAt': DateTime.now(),
        },
      );
      return url;
    } on Object catch (error) {
      _report('export upload', error);
      return null;
    }
  }

  static void _report(String what, Object error) {
    // Debug-only: the user never needs to know the cloud copy did not land.
    if (kDebugMode) debugPrint('[EZGIF cloud] $what failed: $error');
  }
}
