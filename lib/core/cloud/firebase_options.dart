import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The values EZGIF needs out of `GoogleService-Info.plist`.
///
/// The plist ships as an asset and is parsed here rather than going through the
/// Firebase SDKs, so the project keeps its "no plugins, no CocoaPods" shape.
/// Everything in it is a client-side identifier — the same values any iOS build
/// hands out — so shipping it in the bundle is exactly how Firebase intends it.
@immutable
class FirebaseOptions {
  const FirebaseOptions({
    required this.apiKey,
    required this.projectId,
    required this.storageBucket,
    required this.appId,
    required this.messagingSenderId,
    required this.bundleId,
  });

  final String apiKey;
  final String projectId;
  final String storageBucket;
  final String appId;
  final String messagingSenderId;
  final String bundleId;

  bool get isUsable => apiKey.isNotEmpty && projectId.isNotEmpty;

  static const String assetPath = 'assets/firebase/GoogleService-Info.plist';

  static FirebaseOptions? _cached;

  /// Reads and caches the plist. Returns `null` when it is missing or has no
  /// usable keys, which callers treat as "cloud is simply off".
  static Future<FirebaseOptions?> load() async {
    if (_cached != null) return _cached;
    try {
      final String xml = await rootBundle.loadString(assetPath);
      final Map<String, String> values = parsePlist(xml);
      final FirebaseOptions options = FirebaseOptions(
        apiKey: values['API_KEY'] ?? '',
        projectId: values['PROJECT_ID'] ?? '',
        storageBucket: values['STORAGE_BUCKET'] ?? '',
        appId: values['GOOGLE_APP_ID'] ?? '',
        messagingSenderId: values['GCM_SENDER_ID'] ?? '',
        bundleId: values['BUNDLE_ID'] ?? '',
      );
      if (!options.isUsable) return null;
      return _cached = options;
    } on Object {
      return null;
    }
  }

  /// Flat `<key>…</key><string>…</string>` pairs — which is all a
  /// GoogleService-Info plist ever contains. Booleans are skipped; nothing here
  /// needs them.
  @visibleForTesting
  static Map<String, String> parsePlist(String xml) {
    final RegExp pair = RegExp(
      r'<key>\s*([^<]+?)\s*</key>\s*<string>\s*([^<]*?)\s*</string>',
      dotAll: true,
    );
    return <String, String>{
      for (final RegExpMatch match in pair.allMatches(xml))
        match.group(1)!: match.group(2)!,
    };
  }
}
