import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:superwallkit_flutter/superwallkit_flutter.dart';

import '../../screens/settings/premium_sheet.dart';
import '../../utils/app_settings.dart';

/// The placement names EZGIF registers.
///
/// These strings are the contract with the Superwall dashboard: a campaign only
/// fires if one of its placements matches one of these exactly. Renaming one
/// here silently stops that paywall from ever showing, so they are constants
/// rather than literals at the call sites.
abstract final class Placements {
  /// Fired at the end of the export loading screen, once the GIF is encoded
  /// and written to Photos. Campaign: "Post-Export".
  static const String exportCompleted = 'export_completed';

  /// Fired when the Upgrade row in Settings is tapped. Campaign: "Settings".
  static const String settingsUpgradeTapped = 'settings_upgrade_tapped';

  static const List<String> all = <String>[exportCompleted, settingsUpgradeTapped];
}

/// Superwall, wrapped so the rest of the app never imports the SDK directly.
///
/// Every presentation falls back to the built-in [PremiumSheet] when Superwall
/// has nothing to show — no network, no campaign matching the placement, or the
/// SDK not configured (which is the case in tests). A user should always see a
/// paywall when the app decides to show one, even if the remote one is missing.
abstract final class Paywalls {
  /// Supplied at build time: `--dart-define=SUPERWALL_API_KEY=...`. Without it
  /// the SDK stays off and the built-in [PremiumSheet] is used instead.
  static const String apiKey = String.fromEnvironment('SUPERWALL_API_KEY');

  /// Backstop so a paywall that never reports back cannot wedge the flow.
  static const Duration _maxWait = Duration(seconds: 90);

  static bool _configured = false;
  static StreamSubscription<SubscriptionStatus>? _statusSub;

  @visibleForTesting
  static bool get isConfigured => _configured;

  /// Boots the SDK and keeps [AppSettings.isPremium] in step with the user's
  /// entitlements. Safe to call when the SDK is unavailable — it just leaves
  /// the app on the local paywall.
  static Future<void> configure() async {
    if (_configured) return;
    if (apiKey.isEmpty) {
      _note('no SUPERWALL_API_KEY supplied, using the built-in sheet');
      return;
    }
    try {
      final SuperwallOptions options = SuperwallOptions();
      // Superwall's own logs are the only way to see why a placement did or did
      // not present, so they stay on in debug builds.
      options.logging.level = kDebugMode ? LogLevel.debug : LogLevel.warn;
      Superwall.configure(apiKey, options: options);
      _configured = true;
      _note('configured');
    } on Object catch (error) {
      _configured = false;
      _log('configure', error);
      return;
    }

    // Anything past this point failing is not a reason to give up on Superwall:
    // the SDK is up, so placements must still be registered against it.
    try {
      _statusSub ??= Superwall.shared.subscriptionStatus.listen(
        (SubscriptionStatus status) {
          _note('subscription status → ${status.isActive ? 'active' : 'inactive'}');
          if (!AppSettings.debugForcePremium) AppSettings.isPremium.value = status.isActive;
        },
        onError: (Object error) => _log('subscription stream', error),
      );
      if (AppSettings.debugForcePremium) {
        _note('debugForcePremium is on — treating this user as a subscriber');
      } else {
        AppSettings.isPremium.value = (await Superwall.shared.getSubscriptionStatus()).isActive;
      }
    } on Object catch (error) {
      _log('subscription status', error);
    }
  }

  /// Ties Superwall's user to the anonymous Firebase user, so the two systems
  /// describe the same person.
  static Future<void> identify(String userId) async {
    if (!_configured || userId.isEmpty) return;
    try {
      await Superwall.shared.identify(userId);
    } on Object catch (error) {
      _log('identify', error);
    }
  }

  /// Shows the paywall for [placement], or [fallback] if Superwall has none.
  ///
  /// Returns once the paywall is gone, so callers can navigate afterwards.
  static Future<void> present(
    BuildContext context, {
    required String placement,
    required PremiumCampaign fallback,
    Map<String, Object>? params,
  }) async {
    if (!_configured) {
      _note('$placement → SDK not configured, using the built-in sheet');
      await _local(context, fallback);
      return;
    }
    _note('$placement → registering');

    final Completer<void> settled = Completer<void>();
    bool needsFallback = false;
    void finish() {
      if (!settled.isCompleted) settled.complete();
    }

    final PaywallPresentationHandler handler = PaywallPresentationHandler()
      ..onPresent((PaywallInfo info) => _note('$placement → presenting "${info.name}"'))
      ..onDismiss((PaywallInfo _, PaywallResult _) {
        _note('$placement → dismissed');
        finish();
      })
      ..onError((String message) {
        _log('present $placement', message);
        needsFallback = true;
        finish();
      })
      ..onSkip((PaywallSkippedReason reason) {
        // A holdout is the one deliberate "show nothing" — overriding it would
        // corrupt the experiment. Every other skip means the dashboard has no
        // paywall to serve this user, and showing none at all would be worse
        // than showing the built-in one.
        needsFallback = reason is! PaywallSkippedReasonHoldout;
        _note('$placement → skipped (${reason.runtimeType}), '
            'fallback: $needsFallback');
        finish();
      });

    try {
      await Superwall.shared.registerPlacement(
        placement,
        params: params,
        handler: handler,
        // Nothing in EZGIF is gated behind the paywall, so this only marks that
        // the user came out the other side with access.
        feature: () {
          _note('$placement → user has access');
          finish();
        },
      );
      await settled.future.timeout(_maxWait, onTimeout: () {});
    } on Object catch (error) {
      _log('register $placement', error);
      needsFallback = true;
    }

    if (needsFallback && context.mounted) await _local(context, fallback);
  }

  static Future<void> _local(BuildContext context, PremiumCampaign campaign) {
    // Never pitch a plan to someone who already pays for it.
    if (AppSettings.isPremium.value) {
      _note('built-in sheet skipped: user is already Premium');
      return Future<void>.value();
    }
    _note('showing the built-in ${campaign.name} sheet');
    return PremiumSheet.show(context, campaign: campaign);
  }

  static void _note(String message) {
    if (kDebugMode) debugPrint('[EZGIF paywall] $message');
  }

  static void _log(String what, Object error) {
    if (kDebugMode) debugPrint('[EZGIF paywall] $what FAILED: $error');
  }
}
