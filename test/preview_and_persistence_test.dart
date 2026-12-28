import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gif_studio/data/project_store.dart';
import 'package:gif_studio/models/recent_gif.dart';
import 'package:gif_studio/screens/preview/gif_preview_screen.dart';
import 'package:gif_studio/theme/app_theme.dart';

/// Points the app directory at a scratch folder so the store writes its index
/// somewhere disposable.
Directory _isolatedAppDir(WidgetTester tester) {
  final Directory dir = Directory.systemTemp.createTempSync('ezgif-store');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('gif_studio/media'),
    (MethodCall call) async => call.method == 'appDirectory' ? dir.path : null,
  );
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('gif_studio/media'), null);
    dir.deleteSync(recursive: true);
    ProjectStore.projects.value = <RecentGif>[];
  });
  return dir;
}

RecentGif _project(File file, {String title = 'waterfall'}) => RecentGif(
  id: file.path,
  title: title,
  dateLabel: 'Just now',
  duration: '00:02',
  thumbnail: file.path,
  filePath: file.path,
  createdAt: DateTime.now(),
);

void main() {
  group('Recent survives a restart', () {
    testWidgets('the index is written and read back', (WidgetTester tester) async {
      final Directory dir = _isolatedAppDir(tester);
      final File gif = File('${dir.path}/made.gif')..writeAsBytesSync(<int>[0x47, 0x49, 0x46]);

      // Stand in for an export landing in the store. The write goes through a
      // platform channel, so it has to run on the real clock.
      await tester.runAsync(() async {
        ProjectStore.projects.value = <RecentGif>[_project(gif)];
        ProjectStore.rename(ProjectStore.projects.value.first, 'sunset');
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });

      final File index = File('${dir.path}/projects.json');
      expect(index.existsSync(), isTrue, reason: 'no index was written');

      // Wipe memory the way a cold launch does, then reload.
      ProjectStore.projects.value = <RecentGif>[];
      await tester.runAsync(ProjectStore.load);

      expect(ProjectStore.projects.value.length, 1);
      expect(ProjectStore.projects.value.first.title, 'sunset');
      expect(ProjectStore.projects.value.first.filePath, gif.path);
    });

    testWidgets('entries whose file is gone are dropped', (WidgetTester tester) async {
      final Directory dir = _isolatedAppDir(tester);
      final File gone = File('${dir.path}/deleted.gif');
      File('${dir.path}/projects.json').writeAsStringSync(
        jsonEncode(<Map<String, Object?>>[_project(gone).toJson()]),
      );

      await tester.runAsync(ProjectStore.load);
      expect(ProjectStore.projects.value, isEmpty);
    });
  });

  group('Recent date labels', () {
    test('read as ages, not a frozen "Just now"', () {
      final DateTime now = DateTime.now();
      expect(RecentGif.relativeLabel(now), 'Just now');
      expect(RecentGif.relativeLabel(now.subtract(const Duration(hours: 5))), '5h ago');
      expect(RecentGif.relativeLabel(now.subtract(const Duration(days: 1))), 'Yesterday');
      expect(RecentGif.relativeLabel(now.subtract(const Duration(days: 3))), '3 days ago');
    });
  });

  group('GIF preview', () {
    testWidgets('shows the GIF and an Edit button instead of the editor',
        (WidgetTester tester) async {
      final Directory dir = _isolatedAppDir(tester);
      final File gif = File('${dir.path}/made.gif')..writeAsBytesSync(<int>[0x47, 0x49, 0x46]);

      tester.view
        ..physicalSize = const Size(430, 932) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: GifPreviewScreen(project: _project(gif, title: 'sunset')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.text('sunset'), findsOneWidget);
      expect(find.text('Edit GIF'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      // The facts strip reports the file, not editor chrome.
      expect(find.text('Length'), findsOneWidget);
      expect(find.text('Size'), findsOneWidget);
      // None of the editor's tooling is on screen.
      expect(find.text('Export'), findsNothing);
      expect(find.text('Frames'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
