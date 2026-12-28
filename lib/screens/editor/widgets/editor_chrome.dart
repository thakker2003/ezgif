import 'package:flutter/material.dart';

import '../../../core/gif/gif_document.dart';
import '../../../core/gif/gif_frame.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/app_feedback.dart';
import '../../../widgets/pressable_scale.dart';
import '../editor_controller.dart';

String formatClock(int ms) {
  final int totalSeconds = (ms / 1000).round();
  final String mm = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final String ss = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$mm:$ss';
}

/// Back / title / undo / redo / Export.
class EditorHeader extends StatelessWidget {
  const EditorHeader({
    super.key,
    required this.controller,
    required this.onBack,
    required this.onRename,
    required this.onExport,
  });

  final EditorController controller;
  final VoidCallback onBack;
  final VoidCallback onRename;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: <Widget>[
          _SquareButton(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                AppFeedback.tap();
                onRename();
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      controller.document.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_outlined, size: 15, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
          _SquareButton(
            icon: Icons.undo_rounded,
            onTap: controller.undo,
            enabled: controller.canUndo,
          ),
          const SizedBox(width: 6),
          _SquareButton(
            icon: Icons.redo_rounded,
            onTap: controller.redo,
            enabled: controller.canRedo,
          ),
          const SizedBox(width: 8),
          PressableScale(
            onTap: onExport,
            pressedScale: 0.94,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[AppColors.accentBright, AppColors.accent],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: AppShadows.accentGlow(0.3),
              ),
              child: const Center(
                child: Text(
                  'Export',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.onTap, this.enabled = true});

  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: PressableScale(
        onTap: enabled ? onTap : () {},
        haptic: enabled,
        pressedScale: 0.9,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.control,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, size: 16, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

/// Play control, elapsed / total time and a scrubbable progress bar.
class PlaybackBar extends StatelessWidget {
  const PlaybackBar({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final int total = controller.durationMs;
    final double progress = (controller.positionMs / total).clamp(0.0, 1.0);

    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          PressableScale(
            onTap: controller.togglePlay,
            pressedScale: 0.9,
            child: Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppColors.controlRaised,
                shape: BoxShape.circle,
              ),
              child: Icon(
                controller.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: formatClock(controller.positionMs),
                        style: const TextStyle(color: AppColors.textPrimary),
                      ),
                      TextSpan(
                        text: ' / ${formatClock(total)}',
                        style: const TextStyle(color: AppColors.textTertiary),
                      ),
                    ],
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _ScrubBar(
                  progress: progress,
                  onSeek: (double value) => controller.seek((value * total).round()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScrubBar extends StatelessWidget {
  const _ScrubBar({required this.progress, required this.onSeek});

  final double progress;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        void handle(Offset local) => onSeek((local.dx / constraints.maxWidth).clamp(0.0, 1.0));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (TapDownDetails d) => handle(d.localPosition),
          onHorizontalDragUpdate: (DragUpdateDetails d) => handle(d.localPosition),
          child: SizedBox(
            height: 14,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0x1FFFFFFF),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: progress,
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(progress * 2 - 1, 0),
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Color(0x73000000), blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Horizontal filmstrip of every frame, with durations and the playhead.
class FrameStrip extends StatefulWidget {
  const FrameStrip({super.key, required this.controller, required this.onAddFrame});

  final EditorController controller;
  final VoidCallback onAddFrame;

  @override
  State<FrameStrip> createState() => _FrameStripState();
}

class _FrameStripState extends State<FrameStrip> {
  final ScrollController _scroll = ScrollController();
  int _lastFrame = -1;

  static const double _tileWidth = 54;
  static const double _gap = 8;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _keepVisible(int index) {
    if (!_scroll.hasClients || index == _lastFrame) return;
    _lastFrame = index;
    final double target = (index * (_tileWidth + _gap)) - 60;
    final double clamped = target.clamp(0, _scroll.position.maxScrollExtent);
    if ((clamped - _scroll.offset).abs() < 24) return;
    _scroll.animateTo(
      clamped,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final EditorController c = widget.controller;
    final GifDocument doc = c.document;
    final int current = c.displayFrame;
    WidgetsBinding.instance.addPostFrameCallback((_) => _keepVisible(current));

    return SizedBox(
      height: 76,
      child: Row(
        children: <Widget>[
          Expanded(
            child: ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              itemCount: doc.frames.length,
              separatorBuilder: (_, _) => const SizedBox(width: _gap),
              itemBuilder: (BuildContext context, int index) {
                final GifFrame frame = doc.frames[index];
                final bool selected = index == current;
                final bool checked = c.multiSelection.contains(frame.id);
                return _FrameTile(
                  frame: frame,
                  index: index,
                  width: _tileWidth,
                  selected: selected,
                  checked: c.multiSelect && checked,
                  showPlayhead: selected,
                  onTap: () {
                    AppFeedback.select();
                    c.selectFrame(index);
                  },
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          PressableScale(
            onTap: widget.onAddFrame,
            pressedScale: 0.92,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.control,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(Icons.add_rounded, size: 20, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({
    required this.frame,
    required this.index,
    required this.width,
    required this.selected,
    required this.checked,
    required this.showPlayhead,
    required this.onTap,
  });

  final GifFrame frame;
  final int index;
  final double width;
  final bool selected;
  final bool checked;
  final bool showPlayhead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected || checked ? AppColors.accentBright : AppColors.border,
            width: selected || checked ? 1.6 : 1,
          ),
          color: AppColors.control,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    RawImage(
                      image: frame.image,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                    ),
                    Positioned(
                      left: 2,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.glass,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (checked)
                      const Positioned(
                        right: 2,
                        top: 2,
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: AppColors.accentBright,
                        ),
                      ),
                    if (showPlayhead)
                      Align(
                        alignment: Alignment.center,
                        child: Container(width: 1.5, color: AppColors.accentBright),
                      ),
                  ],
                ),
              ),
              Container(
                height: 15,
                alignment: Alignment.center,
                color: AppColors.panel,
                child: Text(
                  '${(frame.durationMs / 1000).toStringAsFixed(2)}s',
                  style: TextStyle(
                    color: selected ? AppColors.accentBright : AppColors.textTertiary,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The six tool tabs.
class ToolTabBar extends StatelessWidget {
  const ToolTabBar({super.key, required this.controller});

  final EditorController controller;

  static const Map<EditorTool, ({IconData icon, String label})> _tabs =
      <EditorTool, ({IconData icon, String label})>{
        EditorTool.frames: (icon: Icons.grid_view_rounded, label: 'Frames'),
        EditorTool.crop: (icon: Icons.crop_rounded, label: 'Crop'),
        EditorTool.text: (icon: Icons.title_rounded, label: 'Text'),
        EditorTool.speed: (icon: Icons.speed_rounded, label: 'Speed'),
        EditorTool.effects: (icon: Icons.auto_awesome_outlined, label: 'Effects'),
        EditorTool.more: (icon: Icons.more_horiz_rounded, label: 'More'),
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 62,
      child: Row(
        children: <Widget>[
          for (final MapEntry<EditorTool, ({IconData icon, String label})> entry in _tabs.entries)
            Expanded(
              child: _ToolTab(
                icon: entry.value.icon,
                label: entry.value.label,
                selected: controller.tool == entry.key,
                onTap: () {
                  AppFeedback.select();
                  controller.selectTool(entry.key);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolTab extends StatelessWidget {
  const _ToolTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color tint = selected ? AppColors.accentBright : AppColors.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 40,
            height: 30,
            decoration: BoxDecoration(
              color: selected ? AppColors.accentWash : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: selected ? AppColors.accentEdge : Colors.transparent),
            ),
            child: Icon(icon, size: 19, color: tint),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tint,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}
