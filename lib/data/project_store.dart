import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/gif/gif_exporter.dart';
import '../core/media/media_gateway.dart';
import '../models/recent_gif.dart';

/// The GIFs this app has actually made. Home's Recent row only ever shows real
/// exports, never sample artwork.
///
/// Backed by a small index on disk beside the exports themselves, so Recent
/// survives a restart. Entries whose file has gone are dropped on load rather
/// than left as dead cards.
abstract final class ProjectStore {
  static final ValueNotifier<List<RecentGif>> projects = ValueNotifier<List<RecentGif>>(
    <RecentGif>[],
  );

  static const String _indexName = 'projects.json';

  static bool get isEmpty => projects.value.isEmpty;

  /// Reads the index back in. Call once at launch.
  static Future<void> load() async {
    try {
      final File index = await _indexFile();
      if (!index.existsSync()) return;
      final Object? raw = jsonDecode(await index.readAsString());
      if (raw is! List) return;

      final List<RecentGif> restored = <RecentGif>[];
      for (final Object? entry in raw) {
        if (entry is! Map) continue;
        final RecentGif? project = RecentGif.fromJson(entry.cast<String, Object?>());
        // A GIF whose file no longer exists cannot be opened, shared or
        // re-edited, so it has no business in the row.
        if (project?.filePath != null && File(project!.filePath!).existsSync()) {
          restored.add(project);
        }
      }
      projects.value = restored;
      if (restored.length != raw.length) await _save();
    } on Object catch (error) {
      debugPrint('[EZGIF] could not read the project index: $error');
    }
  }

  static RecentGif addExport(GifExportResult result, {required String name}) {
    final DateTime now = DateTime.now();
    final RecentGif project = RecentGif(
      id: result.path,
      title: _stripExtension(name),
      dateLabel: RecentGif.relativeLabel(now),
      duration: _clock(result.durationMs),
      thumbnail: result.path,
      filePath: result.path,
      createdAt: now,
    );
    _put(project);
    return project;
  }

  /// Copies the file so the duplicate survives independently.
  static Future<RecentGif?> duplicate(RecentGif project) async {
    final String? path = project.filePath;
    if (path == null) return null;
    final File source = File(path);
    if (!source.existsSync()) return null;
    final String stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final File copy = File(path.replaceFirst(RegExp(r'\.gif$'), '-copy-$stamp.gif'));
    await source.copy(copy.path);
    final DateTime now = DateTime.now();
    final RecentGif duplicated = RecentGif(
      id: copy.path,
      title: '${project.title} copy',
      dateLabel: RecentGif.relativeLabel(now),
      duration: project.duration,
      thumbnail: copy.path,
      filePath: copy.path,
      createdAt: now,
    );
    _put(duplicated);
    return duplicated;
  }

  static void rename(RecentGif project, String name) {
    final String clean = _stripExtension(name).trim();
    if (clean.isEmpty) return;
    projects.value = projects.value
        .map((RecentGif p) => p.id == project.id ? p.copyWith(title: clean) : p)
        .toList(growable: false);
    unawaited(_save());
  }

  static Future<void> remove(RecentGif project) async {
    projects.value = projects.value
        .where((RecentGif p) => p.id != project.id)
        .toList(growable: false);
    await _save();
    final String? path = project.filePath;
    if (path == null) return;
    final File file = File(path);
    if (file.existsSync()) {
      try {
        await file.delete();
      } on FileSystemException {
        // The copy in Photos is what matters; a stale file is harmless.
      }
    }
  }

  static void _put(RecentGif project) {
    projects.value = <RecentGif>[
      project,
      ...projects.value.where((RecentGif p) => p.id != project.id),
    ];
    unawaited(_save());
  }

  static Future<File> _indexFile() async {
    final String root = await const MediaGateway().appDirectory();
    await Directory(root).create(recursive: true);
    return File('$root/$_indexName');
  }

  static Future<void> _save() async {
    try {
      final File index = await _indexFile();
      await index.writeAsString(
        jsonEncode(projects.value.map((RecentGif p) => p.toJson()).toList()),
        flush: true,
      );
    } on Object catch (error) {
      debugPrint('[EZGIF] could not write the project index: $error');
    }
  }

  static String _stripExtension(String name) =>
      name.replaceAll(RegExp(r'\.gif$', caseSensitive: false), '');

  static String _clock(int ms) {
    final int seconds = (ms / 1000).round();
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
