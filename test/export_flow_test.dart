import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gif_studio/core/cloud/firebase_options.dart';
import 'package:gif_studio/core/cloud/firebase_rest.dart';
import 'package:gif_studio/core/gif/edit_state.dart';
import 'package:gif_studio/core/gif/gif_document.dart';
import 'package:gif_studio/core/gif/gif_frame.dart';
import 'package:gif_studio/core/media/media_gateway.dart';
import 'package:gif_studio/screens/editor/editor_controller.dart';
import 'package:gif_studio/screens/editor/editor_screen.dart';
import 'package:gif_studio/screens/export/export_loading_screen.dart';
import 'package:gif_studio/theme/app_theme.dart';
import 'package:gif_studio/utils/app_settings.dart';

Future<ui.Image> _frame(Color color) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 120, 90), ui.Paint()..color = color);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(120, 90);
  picture.dispose();
  return image;
}

Future<GifDocument> _document() async {
  return GifDocument.fromFrames(
    name: 'waterfall.gif',
    frames: <GifFrame>[
      GifFrame(id: 'f0', image: await _frame(const Color(0xFFEE3355)), durationMs: 400),
      GifFrame(id: 'f1', image: await _frame(const Color(0xFF3355EE)), durationMs: 400),
    ],
    origin: DocumentOrigin.gif,
  );
}

void _phoneView(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(430, 932) * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('Editor chrome', () {
    testWidgets('the play control is on every tool, not just Frames', (WidgetTester tester) async {
      _phoneView(tester);
      for (final EditorTool tool in EditorTool.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: EditorScreen(
              key: ValueKey<String>('editor-${tool.name}'),
              document: await _document(),
              initialTool: tool,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byIcon(Icons.play_arrow_rounded).evaluate().length +
              find.byIcon(Icons.pause_rounded).evaluate().length,
          greaterThan(0),
          reason: 'no playback control on ${tool.name}',
        );
        expect(find.text('00:00 / 00:01'), findsOneWidget, reason: tool.name);
        expect(tester.takeException(), isNull, reason: tool.name);
      }
    });

    testWidgets('Crop no longer offers the Aspect Ratio lock', (WidgetTester tester) async {
      _phoneView(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: EditorScreen(document: await _document(), initialTool: EditorTool.crop),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Aspect Ratio'), findsNothing);
      expect(find.text('Free'), findsNothing);
      expect(find.text('Lock'), findsNothing);
      // The ratio presets stay.
      expect(find.text('16:9'), findsOneWidget);
    });

    testWidgets('More opens a Custom Watermark editor', (WidgetTester tester) async {
      _phoneView(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: EditorScreen(
            document: await _document(),
            initialTool: EditorTool.more,
            initialMoreOption: MoreTool.watermark,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Show watermark'), findsOneWidget);
      expect(find.text('Watermark text'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'STUDIO 42');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Exports carry "STUDIO 42"'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Watermark text', () {
    test('falls back to the default when blank and caps runaway input', () {
      const OutputSettings blank = OutputSettings(watermarkText: '   ');
      expect(blank.resolvedWatermarkText, OutputSettings.defaultWatermark);

      const OutputSettings named = OutputSettings(watermarkText: '  studio 42 ');
      expect(named.resolvedWatermarkText, 'studio 42');

      final OutputSettings long = const OutputSettings().copyWith(watermarkText: 'x' * 80);
      expect(long.resolvedWatermarkText.length, OutputSettings.watermarkMaxLength);
    });
  });

  group('Export loading screen', () {
    /// Answers the channel the way a device would, so the encode and the write
    /// to Photos are both real.
    void mockPhotos(WidgetTester tester, List<MethodCall> calls) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('gif_studio/media'),
        (MethodCall call) async {
          calls.add(call);
          return call.method == 'saveGifToPhotos' ? true : null;
        },
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('gif_studio/media'), null);
      });
    }

    Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
      for (int i = 0; i < 80; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
        await tester.pump();
        if (finder.evaluate().isNotEmpty) return;
      }
    }

    Future<void> startExport(WidgetTester tester, GifDocument document) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => ExportLoadingScreen.run(
                context,
                document,
                minimumHold: const Duration(milliseconds: 600),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      // Let the push transition land before anything is asserted on.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }

    testWidgets('renders the GIF, writes it to Photos, then loops it',
        (WidgetTester tester) async {
      _phoneView(tester);
      final List<MethodCall> calls = <MethodCall>[];
      mockPhotos(tester, calls);
      final bool previous = AppSettings.isPremium.value;
      addTearDown(() => AppSettings.isPremium.value = previous);
      // Park on the saved ending so the assertions are about the work, not the
      // paywall.
      AppSettings.isPremium.value = true;

      await startExport(tester, await _document());
      expect(find.text('Rendering your GIF…'), findsOneWidget);

      await pumpUntil(tester, find.text('Saved to Photos'));

      expect(find.text('Saved to Photos'), findsWidgets);
      expect(calls.map((MethodCall c) => c.method), contains('saveGifToPhotos'));
      final String path = calls
          .firstWhere((MethodCall c) => c.method == 'saveGifToPhotos')
          .arguments['path'] as String;
      expect(path.endsWith('.gif'), isTrue);
      // The finished file is what loops in the preview.
      expect(find.byType(Image), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a subscriber ends on the saved confirmation', (WidgetTester tester) async {
      _phoneView(tester);
      mockPhotos(tester, <MethodCall>[]);
      final bool previous = AppSettings.isPremium.value;
      addTearDown(() => AppSettings.isPremium.value = previous);
      AppSettings.isPremium.value = true;

      await startExport(tester, await _document());
      await pumpUntil(tester, find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Saved to Photos'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('GIF READY'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('everyone else ends on the paywall', (WidgetTester tester) async {
      _phoneView(tester);
      mockPhotos(tester, <MethodCall>[]);
      // Explicit rather than inherited: AppSettings.debugForcePremium changes
      // the default, and this test is about the non-subscriber path.
      final bool previous = AppSettings.isPremium.value;
      addTearDown(() => AppSettings.isPremium.value = previous);
      AppSettings.isPremium.value = false;

      await startExport(tester, await _document());
      await pumpUntil(tester, find.text('GIF READY'));
      await tester.pumpAndSettle();

      expect(find.text('GIF READY'), findsOneWidget);
      expect(find.textContaining('Your GIF is saved'), findsOneWidget);
      expect(find.text('Unlock Premium'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Picker queue', () {
    testWidgets('overlapping picks run one at a time', (WidgetTester tester) async {
      int open = 0;
      int peak = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('gif_studio/media'),
        (MethodCall call) async {
          if (call.method != 'pick') return null;
          open++;
          peak = open > peak ? open : peak;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          open--;
          return <Object?>[];
        },
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('gif_studio/media'), null);
      });

      const MediaGateway gateway = MediaGateway();
      await tester.runAsync(() async {
        await Future.wait<List<PickedMedia>>(<Future<List<PickedMedia>>>[
          gateway.pick(source: PickSource.library, kind: MediaKind.image),
          gateway.pick(source: PickSource.files, kind: MediaKind.image),
          gateway.pick(source: PickSource.library, kind: MediaKind.video),
        ]);
      });

      expect(peak, 1, reason: 'a second picker was opened while one was already up');
    });
  });

  group('Firebase config', () {
    test('reads a GoogleService-Info.plist', () async {
      final String xml = await File(
        'assets/firebase/GoogleService-Info.example.plist',
      ).readAsString();
      final Map<String, String> values = FirebaseOptions.parsePlist(xml);

      expect(values['PROJECT_ID'], isNotEmpty);
      expect(values['STORAGE_BUCKET'], isNotEmpty);
      expect(values['API_KEY'], isNotEmpty);
      expect(values['BUNDLE_ID'], 'io.visiolab.gifStudio');
    });

    test('encodes Firestore values with their types', () {
      final Map<String, Object?> fields = FirebaseRest.encodeFields(<String, Object?>{
        'name': 'a.gif',
        'bytes': 2048,
        'ratio': 1.5,
        'clean': true,
      });

      expect(fields['name'], <String, Object?>{'stringValue': 'a.gif'});
      // Firestore takes integers as strings, which is easy to get wrong.
      expect(fields['bytes'], <String, Object?>{'integerValue': '2048'});
      expect(fields['ratio'], <String, Object?>{'doubleValue': 1.5});
      expect(fields['clean'], <String, Object?>{'booleanValue': true});
    });
  });
}
