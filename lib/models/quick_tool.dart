import 'package:flutter/foundation.dart';

import '../core/gif/tools.dart';

/// Which line icon a quick tool draws (each one animates on tap).
enum ToolIcon { compress, resize, speed, crop, reverse, loop, text, frames }

@immutable
class QuickTool {
  const QuickTool({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.target,
  });

  final String title;
  final String subtitle;
  final ToolIcon icon;

  /// Where tapping this tool takes the user inside the editor.
  final ToolTarget target;

  String get id => title.toLowerCase().replaceAll(' ', '-');
}
