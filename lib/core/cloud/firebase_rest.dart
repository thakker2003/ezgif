import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../media/media_gateway.dart';
import 'firebase_options.dart';

/// Thrown for any non-2xx response. Callers above treat cloud work as
/// best-effort, so this never reaches the user as an error.
class FirebaseRestException implements Exception {
  FirebaseRestException(this.message, {this.status});

  final String message;
  final int? status;

  @override
  String toString() => 'FirebaseRestException($status): $message';
}

/// The signed-in (anonymous) user plus its live ID token.
class FirebaseSession {
  FirebaseSession({
    required this.uid,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAt,
    this.isNew = false,
  });

  final String uid;
  String idToken;
  String refreshToken;
  DateTime expiresAt;

  /// True only for the run that actually created the account, so first-write
  /// fields are not rewritten on every launch.
  final bool isNew;

  /// Refreshed a minute early so a long upload cannot start on a dead token.
  bool get isFresh => DateTime.now().isBefore(expiresAt.subtract(const Duration(minutes: 1)));
}

/// Firebase over its public REST APIs: Identity Toolkit for anonymous
/// sign-in, Firestore for documents and Storage for the GIF bytes.
///
/// Doing it this way keeps EZGIF free of CocoaPods/SPM — the same reason the
/// media layer talks to a hand-written method channel instead of a plugin.
class FirebaseRest {
  FirebaseRest(this.options);

  final FirebaseOptions options;

  static const Duration _timeout = Duration(seconds: 30);
  static const String _sessionFile = 'firebase_user.json';

  FirebaseSession? _session;
  Future<FirebaseSession>? _signIn;

  /// The current anonymous user, signing in (or restoring) on first use.
  /// Concurrent callers share one sign-in rather than creating several users.
  Future<FirebaseSession> session() {
    final FirebaseSession? current = _session;
    if (current != null && current.isFresh) return Future<FirebaseSession>.value(current);
    return _signIn ??= _resolveSession().whenComplete(() => _signIn = null);
  }

  Future<FirebaseSession> _resolveSession() async {
    final FirebaseSession? current = _session;
    if (current != null) {
      // Token aged out but the account is known — swap it for a fresh one.
      return _session = await _refresh(current.refreshToken);
    }
    final String? stored = await _readStoredRefreshToken();
    if (stored != null) {
      try {
        return _session = await _refresh(stored);
      } on Object {
        // Revoked or from another project: fall through and make a new user.
      }
    }
    final FirebaseSession created = await _signUpAnonymously();
    await _storeRefreshToken(created.refreshToken);
    return _session = created;
  }

  // --------------------------------------------------------------------- auth

  Future<FirebaseSession> _signUpAnonymously() async {
    final Map<String, Object?> json = await _json(
      method: 'POST',
      url: Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:signUp', <String, String>{
        'key': options.apiKey,
      }),
      body: utf8.encode(jsonEncode(<String, Object?>{'returnSecureToken': true})),
      contentType: 'application/json',
    );
    return FirebaseSession(
      uid: json['localId'] as String? ?? '',
      idToken: json['idToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      expiresAt: _expiry(json['expiresIn']),
      isNew: true,
    );
  }

  Future<FirebaseSession> _refresh(String refreshToken) async {
    final Map<String, Object?> json = await _json(
      method: 'POST',
      url: Uri.https('securetoken.googleapis.com', '/v1/token', <String, String>{
        'key': options.apiKey,
      }),
      body: utf8.encode(
        'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(refreshToken)}',
      ),
      contentType: 'application/x-www-form-urlencoded',
    );
    return FirebaseSession(
      uid: json['user_id'] as String? ?? '',
      idToken: json['id_token'] as String? ?? '',
      refreshToken: json['refresh_token'] as String? ?? refreshToken,
      expiresAt: _expiry(json['expires_in']),
    );
  }

  static DateTime _expiry(Object? seconds) {
    final int value = switch (seconds) {
      final int n => n,
      final String s => int.tryParse(s) ?? 3600,
      _ => 3600,
    };
    return DateTime.now().add(Duration(seconds: value));
  }

  Future<File> _sessionPath() async {
    final String dir = await const MediaGateway().appDirectory();
    await Directory(dir).create(recursive: true);
    return File('$dir/$_sessionFile');
  }

  Future<String?> _readStoredRefreshToken() async {
    try {
      final File file = await _sessionPath();
      if (!file.existsSync()) return null;
      final Object? json = jsonDecode(await file.readAsString());
      if (json is! Map) return null;
      final Object? token = json['refreshToken'];
      return token is String && token.isNotEmpty ? token : null;
    } on Object {
      return null;
    }
  }

  Future<void> _storeRefreshToken(String token) async {
    try {
      final File file = await _sessionPath();
      await file.writeAsString(jsonEncode(<String, Object?>{'refreshToken': token}), flush: true);
    } on Object {
      // Losing the token only costs a new anonymous user next launch.
    }
  }

  // ---------------------------------------------------------------- firestore

  String get _documentsRoot =>
      '/v1/projects/${options.projectId}/databases/(default)/documents';

  /// Creates or merges a document at `collection/docId`.
  ///
  /// Uses a field mask so a merge only touches the fields passed in, leaving
  /// anything already on the document — an earlier `createdAt`, say — intact.
  Future<void> setDocument({
    required String path,
    required Map<String, Object?> fields,
    bool merge = true,
  }) async {
    // A merge names its fields one query parameter at a time — comma-joining
    // them reads as a single field literally called "a,b" and silently no-ops.
    final Map<String, dynamic> query = <String, dynamic>{
      if (merge) 'updateMask.fieldPaths': fields.keys.toList(growable: false),
    };
    await _json(
      method: 'PATCH',
      url: Uri.https(
        'firestore.googleapis.com',
        '$_documentsRoot/$path',
        query.isEmpty ? null : query,
      ),
      body: utf8.encode(jsonEncode(<String, Object?>{'fields': encodeFields(fields)})),
      contentType: 'application/json',
      authorization: 'Bearer ${(await session()).idToken}',
    );
  }

  /// Firestore's typed-value JSON. Only the shapes EZGIF actually writes.
  @visibleForTesting
  static Map<String, Object?> encodeFields(Map<String, Object?> fields) =>
      fields.map((String key, Object? value) => MapEntry<String, Object?>(key, encodeValue(value)));

  @visibleForTesting
  static Map<String, Object?> encodeValue(Object? value) {
    return switch (value) {
      null => <String, Object?>{'nullValue': null},
      final bool v => <String, Object?>{'booleanValue': v},
      final int v => <String, Object?>{'integerValue': '$v'},
      final double v => <String, Object?>{'doubleValue': v},
      final String v => <String, Object?>{'stringValue': v},
      final DateTime v => <String, Object?>{'timestampValue': v.toUtc().toIso8601String()},
      final List<Object?> v => <String, Object?>{
        'arrayValue': <String, Object?>{
          'values': v.map(encodeValue).toList(growable: false),
        },
      },
      final Map<String, Object?> v => <String, Object?>{
        'mapValue': <String, Object?>{'fields': encodeFields(v)},
      },
      _ => <String, Object?>{'stringValue': '$value'},
    };
  }

  // ------------------------------------------------------------------ storage

  /// Uploads [file] to `objectPath` in the project's bucket and returns a URL
  /// that can be opened directly.
  Future<String> uploadFile({
    required File file,
    required String objectPath,
    String contentType = 'image/gif',
  }) async {
    final Map<String, Object?> json = await _json(
      method: 'POST',
      url: Uri.https('firebasestorage.googleapis.com', '/v0/b/${options.storageBucket}/o', <String, String>{
        'uploadType': 'media',
        'name': objectPath,
      }),
      body: await file.readAsBytes(),
      contentType: contentType,
      // Storage wants the "Firebase" scheme here, not "Bearer".
      authorization: 'Firebase ${(await session()).idToken}',
    );
    final String token = (json['downloadTokens'] as String? ?? '').split(',').first;
    // Built by hand: the object name has to reach the server as %2F-escaped,
    // and Uri.https would encode those percent signs a second time.
    final String encoded = Uri.encodeComponent(objectPath);
    final String query = token.isEmpty ? 'alt=media' : 'alt=media&token=$token';
    return 'https://firebasestorage.googleapis.com'
        '/v0/b/${options.storageBucket}/o/$encoded?$query';
  }

  // ----------------------------------------------------------------- plumbing

  Future<Map<String, Object?>> _json({
    required String method,
    required Uri url,
    required List<int> body,
    required String contentType,
    String? authorization,
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = _timeout;
    try {
      final HttpClientRequest request = await client.openUrl(method, url).timeout(_timeout);
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      if (authorization != null) {
        request.headers.set(HttpHeaders.authorizationHeader, authorization);
      }
      // Ties the call to this app in Firebase's API-key restrictions.
      request.headers.set('X-Ios-Bundle-Identifier', options.bundleId);
      request.contentLength = body.length;
      request.add(body);

      final HttpClientResponse response = await request.close().timeout(_timeout);
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw FirebaseRestException(text, status: response.statusCode);
      }
      if (text.isEmpty) return const <String, Object?>{};
      final Object? decoded = jsonDecode(text);
      return decoded is Map<String, Object?> ? decoded : const <String, Object?>{};
    } on FirebaseRestException {
      rethrow;
    } on Object catch (error) {
      throw FirebaseRestException('$error');
    } finally {
      client.close(force: true);
    }
  }
}
