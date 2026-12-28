import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gif_studio/core/gif/gif_document.dart';
import 'package:gif_studio/core/gif/gif_frame.dart';
import 'package:gif_studio/screens/editor/editor_controller.dart';
import 'package:gif_studio/screens/editor/editor_screen.dart';
import 'package:gif_studio/theme/app_theme.dart';

Future<ui.Image> _frame(Color color) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 120, 90), ui.Paint()..color = color);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(120, 90);
  picture.dispose();
  return image;
}

Future<GifDocument> _document({int frames = 3}) async {
  final List<GifFrame> list = <GifFrame>[];
  for (int i = 0; i < frames; i++) {
    list.add(GifFrame(
      id: 'f$i',
      image: await _frame(Color.lerp(const Color(0xFFEE3355), const Color(0xFF3355EE), i / frames)!),
      durationMs: 400,
    ));
  }
  return GifDocument.fromFrames(
    name: 'waterfall.gif',
    frames: list,
    origin: DocumentOrigin.gif,
  );
}

Future<void> _pumpEditor(WidgetTester tester, {EditorTool? tool, GifDocument? document}) async {
  tester.view
    ..physicalSize = const Size(430, 932) * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // A fresh key each time so initState (and initialTool) really re-runs.
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      home: EditorScreen(
        key: ValueKey<String>('editor-${tool?.name ?? 'default'}-${DateTime.now().microsecondsSinceEpoch}'),
        document: document ?? await _document(),
        initialTool: tool,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('EditorController', () {
    test('undo and redo walk the edit history', () async {
      final EditorController c = EditorController(
        document: await _document(),
        vsync: const TestVSync(),
      );
      expect(c.canUndo, isFalse);

      c.setSpeed(2);
      expect(c.document.speed.factor, 2);
      expect(c.canUndo, isTrue);

      c.undo();
      expect(c.document.speed.factor, 1);
      c.redo();
      expect(c.document.speed.factor, 2);
      c.dispose();
    });

    test('frame tools change the frame list', () async {
      final EditorController c = EditorController(
        document: await _document(),
        vsync: const TestVSync(),
      );
      expect(c.document.frames.length, 3);

      c.duplicateSelected();
      expect(c.document.frames.length, 4);

      c.deleteSelected();
      expect(c.document.frames.length, 3);

      // Boomerang appends the middle frames in reverse: 3 + 1 = 4.
      c.boomerang();
      expect(c.document.frames.length, 4);

      final String firstId = c.document.frames.first.id;
      c.reverseFrames();
      expect(c.document.frames.last.id, firstId);

      c.setFrameDuration(250);
      expect(c.document.frames[c.selectedFrame].durationMs, 250);
      c.dispose();
    });

    test('rotation and flips accumulate on the crop settings', () async {
      final EditorController c = EditorController(
        document: await _document(),
        vsync: const TestVSync(),
      );
      c.rotate(1);
      c.rotate(1);
      expect(c.document.crop.degrees, 180);
      c.flip(horizontal: true);
      expect(c.document.crop.flipH, isTrue);
      c.resetCrop();
      expect(c.document.crop.isIdentity, isTrue);
      c.dispose();
    });

    test('multi-select targets every checked frame', () async {
      final EditorController c = EditorController(
        document: await _document(),
        vsync: const TestVSync(),
      );
      c.setMultiSelect(true);
      c.selectFrame(1);
      c.selectFrame(2);
      expect(c.targetFrames.length, 3);
      c.setFrameDuration(300);
      expect(c.document.frames.every((GifFrame f) => f.durationMs == 300), isTrue);
      c.dispose();
    });
  });

  group('Editor screen', () {
    testWidgets('shows the header, filmstrip and all six tools', (WidgetTester tester) async {
      await _pumpEditor(tester);

      expect(find.text('waterfall.gif'), findsOneWidget);
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('0.40s'), findsNWidgets(3));
      for (final String label in <String>['Frames', 'Crop', 'Text', 'Speed', 'Effects', 'More']) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      // The playback row is on every tool now, not just Frames.
      expect(find.text('00:00 / 00:01'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('each tool panel renders its own controls', (WidgetTester tester) async {
      final Map<EditorTool, List<String>> expected = <EditorTool, List<String>>{
        EditorTool.frames: <String>['Add Frame', 'Duplicate', 'Frame Duration', 'Select Multiple'],
        EditorTool.crop: <String>['Original', '16:9', 'Rotation', 'Apply', 'Reset'],
        EditorTool.speed: <String>['0.5x', '1x', 'Slower', 'Faster', 'Duration', 'Original', 'New'],
        EditorTool.effects: <String>['All', 'Vintage', 'B&W', 'Intensity'],
        EditorTool.more: <String>[
          'Resize',
          'Flip Horizontal',
          'Boomerang',
          'Custom Watermark',
          'GIF Info',
        ],
      };

      for (final MapEntry<EditorTool, List<String>> entry in expected.entries) {
        await _pumpEditor(tester, tool: entry.key);
        for (final String label in entry.value) {
          expect(find.text(label), findsWidgets, reason: '${entry.key.name} → $label');
        }
        expect(tester.takeException(), isNull, reason: entry.key.name);
      }
    });

    testWidgets('text tool adds an overlay with full styling controls', (WidgetTester tester) async {
      await _pumpEditor(tester, tool: EditorTool.text);
      expect(find.text('Add text'), findsOneWidget);

      await tester.tap(find.text('Add text'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('EXPLORE'), findsWidgets);
      expect(find.text('Font'), findsOneWidget);
      expect(find.text('Montserrat Bold'), findsOneWidget);
      expect(find.text('Shadow'), findsOneWidget);
      expect(find.text('Appear'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('speed chips retime the GIF', (WidgetTester tester) async {
      await _pumpEditor(tester, tool: EditorTool.speed);
      // 3 frames x 400ms = 1.2s, so 2x should read back as 2.00x.
      await tester.tap(find.text('2x'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2.00x'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('More → Boomerang extends the filmstrip', (WidgetTester tester) async {
      await _pumpEditor(tester, tool: EditorTool.more);
      expect(find.text('0.40s'), findsNWidgets(3));

      await tester.tap(find.text('Boomerang'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('0.40s'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a Quick Tool target opens its panel directly', (WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(430, 932) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: EditorScreen(
            document: await _document(),
            initialTool: EditorTool.more,
            initialMoreOption: MoreTool.compress,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Compress lands with its colour options already open.
      expect(find.textContaining('Colours per frame'), findsOneWidget);
      expect(find.text('256'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Export opens the export sheet', (WidgetTester tester) async {
      await _pumpEditor(tester);
      await tester.tap(find.text('Export'));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Export GIF'), findsOneWidget);
      expect(find.text('Save to Photos'), findsOneWidget);
      // Tapping it now closes the sheet and hands the encode to the loading
      // screen — see test/export_flow_test.dart.
      expect(find.text('Share…'), findsOneWidget);
      // Summary of what will actually be written.
      expect(find.text('Colours'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
