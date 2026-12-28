import 'package:flutter/foundation.dart';

/// The editor's six tool tabs.
enum EditorTool { frames, crop, text, speed, effects, more }

/// Everything inside the "More Tools" grid.
enum MoreTool {
  resize,
  rotate,
  flipH,
  flipV,
  reverse,
  loop,
  boomerang,
  compress,
  canvas,
  overlay,
  watermark,
  info,
}

/// Where a Quick Tool should land the user: a tool tab, optionally with one of
/// the More options already open.
@immutable
class ToolTarget {
  const ToolTarget(this.tool, [this.more]);

  final EditorTool tool;
  final MoreTool? more;
}
