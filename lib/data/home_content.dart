import '../core/gif/tools.dart';
import '../models/quick_tool.dart';

/// Static content for the Home screen. Swapping this out for a repository
/// later does not touch any widget.
abstract final class HomeContent {
  static const List<QuickTool> quickTools = <QuickTool>[
    QuickTool(
      title: 'Compress',
      subtitle: 'Reduce file size',
      icon: ToolIcon.compress,
      target: ToolTarget(EditorTool.more, MoreTool.compress),
    ),
    QuickTool(
      title: 'Resize',
      subtitle: 'Change dimensions',
      icon: ToolIcon.resize,
      target: ToolTarget(EditorTool.more, MoreTool.resize),
    ),
    QuickTool(
      title: 'Speed',
      subtitle: 'Adjust animation',
      icon: ToolIcon.speed,
      target: ToolTarget(EditorTool.speed),
    ),
  ];

  /// Shown by "See all" — the Home screen itself stays at three tools.
  static const List<QuickTool> allTools = <QuickTool>[
    ...quickTools,
    QuickTool(
      title: 'Crop',
      subtitle: 'Reframe the canvas',
      icon: ToolIcon.crop,
      target: ToolTarget(EditorTool.crop),
    ),
    QuickTool(
      title: 'Reverse',
      subtitle: 'Play it backwards',
      icon: ToolIcon.reverse,
      target: ToolTarget(EditorTool.more, MoreTool.reverse),
    ),
    QuickTool(
      title: 'Loop',
      subtitle: 'Ping-pong or repeat',
      icon: ToolIcon.loop,
      target: ToolTarget(EditorTool.more, MoreTool.loop),
    ),
    QuickTool(
      title: 'Text',
      subtitle: 'Captions and stickers',
      icon: ToolIcon.text,
      target: ToolTarget(EditorTool.text),
    ),
    QuickTool(
      title: 'Frames',
      subtitle: 'Trim frame by frame',
      icon: ToolIcon.frames,
      target: ToolTarget(EditorTool.frames),
    ),
  ];
}
