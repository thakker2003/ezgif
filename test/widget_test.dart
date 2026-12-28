import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gif_studio/app.dart';
import 'package:gif_studio/screens/settings/settings_screen.dart';
import 'package:gif_studio/screens/splash/splash_screen.dart';
import 'package:gif_studio/utils/app_settings.dart';

/// Sizes we support: the design reference, a modern iPhone, the smallest
/// supported device and the widest.
const List<Size> _viewports = <Size>[
  Size(430, 932),
  Size(393, 852),
  Size(375, 667),
  Size(320, 568),
  Size(440, 956),
];

/// The hero preview and the video pulse loop forever, so `pumpAndSettle`
/// cannot be used while Home is on screen — advance time in fixed steps.
Future<void> _settle(WidgetTester tester, [int ms = 700]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Advances time in small steps so route pops, futures and SnackBars all land.
Future<void> _pumpSteps(WidgetTester tester, {int steps = 8, int ms = 150}) async {
  for (int i = 0; i < steps; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

/// Lets an open SnackBar time out so it cannot swallow the next tap.
Future<void> _clearToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 2));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _pumpHome(WidgetTester tester, {Size size = const Size(430, 932)}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const GifStudioApp());
  await _pastSplash(tester);
}

/// The app now opens on the splash, so every Home test has to run the hold and
/// the cross-fade out first.
Future<void> _pastSplash(WidgetTester tester) async {
  await tester.pump(SplashScreen.defaultHold);
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 900));
}

void main() {
  testWidgets('lays out every section without scrolling or overflowing', (
    WidgetTester tester,
  ) async {
    for (final Size size in _viewports) {
      await _pumpHome(tester, size: size);

      expect(find.text('Edit GIF'), findsOneWidget, reason: 'at $size');
      expect(find.text('Create GIF'), findsOneWidget, reason: 'at $size');
      expect(find.text('Quick Tools'), findsOneWidget, reason: 'at $size');
      expect(find.text('Recent'), findsOneWidget, reason: 'at $size');
      expect(find.text('Video'), findsOneWidget, reason: 'at $size');
      expect(find.text('Photos'), findsOneWidget, reason: 'at $size');
      expect(find.text('Live Photo'), findsOneWidget, reason: 'at $size');
      expect(find.text('Compress'), findsOneWidget, reason: 'at $size');
      expect(find.text('No GIFs yet'), findsOneWidget, reason: 'at $size');
      // Home is a single fixed screen: no scrollables anywhere.
      expect(find.byType(Scrollable), findsNothing, reason: 'at $size');
      expect(tester.takeException(), isNull, reason: 'overflow at $size');
    }
  });

  testWidgets('the empty Recent row leads into the picker', (WidgetTester tester) async {
    await _pumpHome(tester);
    expect(find.textContaining('MB'), findsNothing);

    await tester.tap(find.text('No GIFs yet'));
    await _settle(tester);
    expect(find.text('Choose a GIF'), findsOneWidget);
    expect(find.text('Photo Library'), findsOneWidget);
  });

  testWidgets('settings offers premium, support and legal', (WidgetTester tester) async {
    // Settings is a Cupertino sheet now, so Home stays alive (and animating)
    // underneath it — pumpAndSettle would never return.
    final List<String> opened = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('gif_studio/media'),
      (MethodCall call) async {
        if (call.method == 'openUrl') opened.add(call.arguments['url'] as String);
        return call.method == 'openUrl';
      },
    );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('gif_studio/media'), null);
    });

    // The upgrade pitch is the non-subscriber path, and
    // AppSettings.debugForcePremium changes the default — so pin it here.
    final bool wasPremium = AppSettings.isPremium.value;
    addTearDown(() => AppSettings.isPremium.value = wasPremium);
    AppSettings.isPremium.value = false;

    await _pumpHome(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await _pumpSteps(tester);

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Upgrade to Premium'), findsOneWidget);
    expect(find.text('Contact Us'), findsOneWidget);
    expect(find.text('support@decentsoftwares.in'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    // Removed on request.
    expect(find.text('Terms and Conditions'), findsNothing);
    expect(find.text('EULA'), findsNothing);
    expect(find.text('Haptics'), findsNothing);
    expect(find.text('Quality'), findsNothing);
    expect(find.text('Appearance'), findsNothing);
    expect(find.text('Photo credits'), findsNothing);

    // Each legal row hands a real URL to the system instead of rendering
    // hardcoded copy in-app.
    await tester.tap(find.text('Privacy Policy'));
    await _pumpSteps(tester, steps: 4);
    expect(opened, <String>[LegalLinks.privacy]);
    expect(find.text('Settings'), findsOneWidget, reason: 'links leave Settings up');

    await tester.tap(find.text('Upgrade to Premium'));
    await _pumpSteps(tester);
    expect(find.text('Restore purchases'), findsOneWidget);
    expect(find.textContaining('without the limits'), findsOneWidget);
  });

  testWidgets('the settings banner reports an active subscription',
      (WidgetTester tester) async {
    final bool wasPremium = AppSettings.isPremium.value;
    addTearDown(() => AppSettings.isPremium.value = wasPremium);

    AppSettings.isPremium.value = true;
    await _pumpHome(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await _pumpSteps(tester);

    expect(find.text('Premium is active'), findsOneWidget);
    expect(find.text('Upgrade to Premium'), findsNothing);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    // A subscriber has nothing to buy, so the banner no longer opens a pitch.
    await tester.tap(find.text('Premium is active'));
    await _pumpSteps(tester);
    expect(find.text('Restore purchases'), findsNothing);

    // It follows the flag live, without reopening Settings.
    AppSettings.isPremium.value = false;
    await tester.pump();
    expect(find.text('Upgrade to Premium'), findsOneWidget);
    expect(find.text('Premium is active'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the hero opens the Choose GIF sheet', (WidgetTester tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('Edit GIF'));
    await _settle(tester);

    expect(find.text('Choose a GIF'), findsOneWidget);
    expect(find.text('Photo Library'), findsOneWidget);
  });

  testWidgets('the preview play control toggles', (WidgetTester tester) async {
    await _pumpHome(tester);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.play_arrow_rounded), findsWidgets);
  });

  testWidgets('every create card expands into a source picker', (WidgetTester tester) async {
    for (final String label in <String>['Video', 'Photos', 'Live Photo']) {
      await _pumpHome(tester);
      await tester.tap(find.text(label));
      await _settle(tester);

      expect(find.text('$label → GIF'), findsOneWidget);
      expect(find.text('Photo Library'), findsOneWidget);
      expect(find.text('Files'), findsOneWidget);

      // With no system picker behind it (widget tests have no platform side)
      // the flow simply returns to Home instead of blowing up.
      await tester.tap(find.text('Photo Library'));
      await _pumpSteps(tester);
      expect(find.text('Create GIF'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _clearToasts(tester);
    }
  });

  testWidgets('every quick tool asks for a GIF to work on', (WidgetTester tester) async {
    for (final String label in <String>['Compress', 'Resize', 'Speed']) {
      await _pumpHome(tester);
      await tester.tap(find.text(label));
      await _settle(tester);

      // The tool expands into the same source layer the Create cards use.
      expect(find.text('Photo Library'), findsOneWidget, reason: label);
      expect(find.textContaining('Choose a GIF to work on'), findsOneWidget, reason: label);

      await tester.tap(find.text('Cancel'));
      await _settle(tester);
    }

    await _pumpHome(tester);
    await tester.tap(find.text('See all').first);
    await _settle(tester);
    expect(find.text('All tools'), findsOneWidget);
    expect(find.text('Reverse'), findsOneWidget);

    // Picking a tool from the sheet starts the same flow.
    await tester.tap(find.text('Reverse'));
    await _settle(tester);
    expect(find.text('Photo Library'), findsOneWidget);
  });

  testWidgets('Recent See all lists the user\'s own GIFs', (WidgetTester tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('See all').last);
    await _settle(tester);
    expect(find.text('Your GIFs'), findsOneWidget);
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
  });

  testWidgets('reduced-motion viewers get the screen fully settled', (WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(430, 932) * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(const GifStudioApp());
    await _pastSplash(tester);
    await tester.pump();

    // No entrance fade to wait for, and nothing is left animating.
    expect(find.text('Edit GIF'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
