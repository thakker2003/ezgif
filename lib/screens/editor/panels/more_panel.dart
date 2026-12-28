import 'package:flutter/material.dart';

import '../../../core/gif/edit_state.dart';
import '../../../core/gif/gif_composer.dart';
import '../../../core/gif/gif_document.dart';
import '../../../theme/app_theme.dart';
import '../editor_controller.dart';
import '../widgets/editor_chrome.dart';
import '../widgets/panel_kit.dart';

class MorePanel extends StatefulWidget {
  const MorePanel({
    super.key,
    required this.controller,
    required this.onUnavailable,
    this.initialOpen,
  });

  final EditorController controller;
  final ValueChanged<String> onUnavailable;

  /// Opens straight onto one of the options (used by the Quick Tools).
  final MoreTool? initialOpen;

  @override
  State<MorePanel> createState() => _MorePanelState();
}

class _MorePanelState extends State<MorePanel> {
  MoreTool? _open;
  late final TextEditingController _watermarkField = TextEditingController(
    text: widget.controller.document.output.watermarkText,
  );

  @override
  void initState() {
    super.initState();
    _open = widget.initialOpen;
  }

  @override
  void dispose() {
    _watermarkField.dispose();
    super.dispose();
  }

  static const Map<MoreTool, ({IconData icon, String label})> _tools =
      <MoreTool, ({IconData icon, String label})>{
        MoreTool.resize: (icon: Icons.photo_size_select_large_rounded, label: 'Resize'),
        MoreTool.rotate: (icon: Icons.rotate_right_rounded, label: 'Rotate'),
        MoreTool.flipH: (icon: Icons.swap_horiz_rounded, label: 'Flip Horizontal'),
        MoreTool.flipV: (icon: Icons.swap_vert_rounded, label: 'Flip Vertical'),
        MoreTool.reverse: (icon: Icons.fast_rewind_rounded, label: 'Reverse'),
        MoreTool.loop: (icon: Icons.loop_rounded, label: 'Loop'),
        MoreTool.boomerang: (icon: Icons.compare_arrows_rounded, label: 'Boomerang'),
        MoreTool.compress: (icon: Icons.compress_rounded, label: 'Compress'),
        MoreTool.canvas: (icon: Icons.aspect_ratio_rounded, label: 'Canvas Size'),
        MoreTool.overlay: (icon: Icons.image_outlined, label: 'Overlay Image'),
        MoreTool.watermark: (icon: Icons.branding_watermark_outlined, label: 'Custom Watermark'),
        MoreTool.info: (icon: Icons.info_outline_rounded, label: 'GIF Info'),
      };

  void _handle(MoreTool tool) {
    final EditorController c = widget.controller;
    switch (tool) {
      case MoreTool.rotate:
        c.rotate(1);
      case MoreTool.flipH:
        c.flip(horizontal: true);
      case MoreTool.flipV:
        c.flip();
      case MoreTool.reverse:
        c.reverseFrames();
      case MoreTool.boomerang:
        c.boomerang();
      case MoreTool.overlay:
        widget.onUnavailable('Overlay Image comes next');
      case MoreTool.watermark:
      case MoreTool.resize:
      case MoreTool.loop:
      case MoreTool.compress:
      case MoreTool.canvas:
      case MoreTool.info:
        setState(() => _open = _open == tool ? null : tool);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EditorController c = widget.controller;
    final OutputSettings output = c.document.output;
    final List<MoreTool> order = _tools.keys.toList();

    return PanelShell(
      title: 'More Tools',
      children: <Widget>[
        for (int row = 0; row < order.length; row += 4)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: <Widget>[
                for (int i = row; i < row + 4 && i < order.length; i++) ...<Widget>[
                  if (i > row) const SizedBox(width: 8),
                  Expanded(
                    child: PanelTile(
                      icon: _tools[order[i]]!.icon,
                      label: _tools[order[i]]!.label,
                      selected:
                          _open == order[i] || (order[i] == MoreTool.watermark && output.watermark),
                      onTap: () => _handle(order[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open == null ? const SizedBox.shrink() : _options(c, output),
        ),
      ],
    );
  }

  Widget _options(EditorController c, OutputSettings output) {
    switch (_open!) {
      case MoreTool.resize:
        final ComposedLayout box = GifComposer.layout(c.document);
        return _Section(
          label: 'Output size · ${box.canvas.width.round()} × ${box.canvas.height.round()}',
          child: PanelChipRow<int>(
            values: OutputSettings.edgePresets,
            labelOf: (int edge) => '${edge}p',
            isSelected: (int edge) => edge == output.maxEdge,
            onSelect: (int edge) => c.setOutput(output.copyWith(maxEdge: edge)),
          ),
        );
      case MoreTool.loop:
        return _Section(
          label: 'Loop',
          child: PanelChipRow<LoopMode>(
            values: LoopMode.values,
            labelOf: (LoopMode mode) => switch (mode) {
              LoopMode.forever => 'Forever',
              LoopMode.once => 'Once',
              LoopMode.three => '3 times',
            },
            isSelected: (LoopMode mode) => mode == output.loop,
            onSelect: (LoopMode mode) => c.setOutput(output.copyWith(loop: mode)),
          ),
        );
      case MoreTool.compress:
        return _Section(
          label: 'Colours per frame · fewer colours, smaller file',
          child: PanelChipRow<int>(
            values: OutputSettings.colorPresets,
            labelOf: (int colors) => '$colors',
            isSelected: (int colors) => colors == output.colors,
            onSelect: (int colors) => c.setOutput(output.copyWith(colors: colors)),
          ),
        );
      case MoreTool.watermark:
        return _Section(
          label: 'Custom watermark · your own mark, burned into every frame',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PanelToggleRow(
                title: 'Show watermark',
                subtitle: output.watermark
                    ? 'Exports carry "${output.resolvedWatermarkText}"'
                    : 'Exports go out clean',
                value: output.watermark,
                onChanged: (bool on) => c.setOutput(output.copyWith(watermark: on)),
              ),
              const PanelLabel('Watermark text', top: 10),
              _WatermarkField(
                controller: _watermarkField,
                // Typing is one continuous edit, so each keystroke updates the
                // preview without filling the undo stack; finishing commits it.
                onChanged: (String text) => c.setOutput(
                  c.document.output.copyWith(watermark: true, watermarkText: text),
                  history: false,
                ),
                onCommit: () => c.setOutput(
                  c.document.output.copyWith(watermark: true),
                ),
              ),
              const PanelHelper(
                'Sits in the bottom-right corner of the exported GIF. Leave it '
                'blank to fall back to ${OutputSettings.defaultWatermark}.',
              ),
            ],
          ),
        );
      case MoreTool.canvas:
        return _Section(
          label: 'Canvas',
          child: PanelChipRow<CanvasFit>(
            values: CanvasFit.all,
            labelOf: (CanvasFit fit) => fit.label,
            isSelected: (CanvasFit fit) => fit.id == output.canvasFitId,
            onSelect: (CanvasFit fit) => c.setOutput(output.copyWith(canvasFitId: fit.id)),
          ),
        );
      case MoreTool.info:
        final ComposedLayout box = GifComposer.layout(c.document);
        return _Section(
          label: 'GIF Info',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _InfoRow('Frames', '${c.document.frames.length}'),
              _InfoRow('Duration', formatClock(c.document.outputDurationMs)),
              _InfoRow('Output', '${box.canvas.width.round()} × ${box.canvas.height.round()}'),
              _InfoRow('Colours', '${output.colors}'),
              _InfoRow('Loop', switch (output.loop) {
                LoopMode.forever => 'Forever',
                LoopMode.once => 'Once',
                LoopMode.three => '3 times',
              }),
              _InfoRow('Source', switch (c.document.origin) {
                DocumentOrigin.gif => 'GIF',
                DocumentOrigin.still => 'Photo',
                DocumentOrigin.photos => 'Photos',
                DocumentOrigin.video => 'Video',
                DocumentOrigin.livePhoto => 'Live Photo',
              }),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

/// Single-line field for the user's own watermark text.
class _WatermarkField extends StatelessWidget {
  const _WatermarkField({
    required this.controller,
    required this.onChanged,
    required this.onCommit,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onCommit;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.control,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          onEditingComplete: onCommit,
          onTapOutside: (_) {
            FocusManager.instance.primaryFocus?.unfocus();
            onCommit();
          },
          maxLength: OutputSettings.watermarkMaxLength,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
          decoration: const InputDecoration(
            isDense: true,
            counterText: '',
            border: InputBorder.none,
            hintText: OutputSettings.defaultWatermark,
            hintStyle: TextStyle(color: AppColors.textTertiary, fontSize: 14),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 10),
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ),
        child,
        const SizedBox(height: 4),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Text(label, style: const TextStyle(color: AppColors.textTertiary, fontSize: 13)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
