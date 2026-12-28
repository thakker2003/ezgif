import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/cloud/cloud_gif_store.dart';
import 'data/project_store.dart';
import 'core/paywall/paywalls.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayStyle);
  // Neither is awaited: the app is fully usable with no network, and both
  // failing just leaves it on the built-in paywall.
  // Recent is read back off disk while the splash is still on screen.
  unawaited(ProjectStore.load());
  unawaited(_startServices());
  runApp(const GifStudioApp());
}

/// Superwall first, so the subscription status is known before the user can
/// reach an export; then the anonymous Firebase user, whose id ties the two
/// systems to the same person.
Future<void> _startServices() async {
  await Paywalls.configure();
  await CloudGifStore.ensureUser();
  final String? uid = CloudGifStore.userId.value;
  if (uid != null) await Paywalls.identify(uid);
}
