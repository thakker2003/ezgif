import 'package:flutter/foundation.dart';

/// A tiny in-memory settings holder so the Settings placeholder controls
/// something real. Persistence arrives with the editor.
abstract final class AppSettings {
  static final ValueNotifier<bool> hapticsEnabled = ValueNotifier<bool>(true);

  /// TESTING ONLY — set back to `false` before release.
  ///
  /// While this is `true` everyone is treated as a subscriber: exports end on
  /// the saved confirmation and no paywall is ever shown. It also stops
  /// Superwall's entitlement stream from overwriting [isPremium], which would
  /// otherwise flip it back the moment the SDK reports "inactive".
  static const bool debugForcePremium = false;

  /// Whether Premium is active.
  ///
  /// The single switch the subscribed path reads. Superwall's entitlement
  /// stream drives it in a real build, so a purchase landing here needs no
  /// other change.
  static final ValueNotifier<bool> isPremium = ValueNotifier<bool>(debugForcePremium);
}
