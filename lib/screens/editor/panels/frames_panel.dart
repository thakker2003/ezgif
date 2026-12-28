import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../editor_controller.dart';
import '../widgets/panel_kit.dart';

class FramesPanel extends StatelessWidget {
  const FramesPanel({super.key, required this.controller, required this.onAddFrame});

  final EditorController controller;
  final VoidCallback onAddFrame;

  @override
  Widget build(BuildContext context) {
    final List<int> targets = controller.targetFrames;
    final int duration = targets.isEmpty
        ? 100
        : controller.document.frames[targets.first].durationMs;
    final bool canDelete = controller.document.frames.length > targets.length;

    return PanelShell(
      title: 'Frames',
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: PanelTile(icon: Icons.add_box_outlined, label: 'Add Frame', onTap: onAddFrame),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PanelTile(
                icon: Icons.copy_all_outlined,
                label: 'Duplicate',
                onTap: controller.duplicateSelected,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PanelTile(
                icon: Icons.delete_outline_rounded,
                label: 'Delete',
                enabled: canDelete,
                onTap: controller.deleteSelected,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PanelTile(
                icon: Icons.select_all_rounded,
                label: 'Select',
                selected: controller.multiSelect,
                onTap: () => controller.setMultiSelect(!controller.multiSelect),
              ),
            ),
          ],
        ),
        PanelLabel(
          controller.multiSelect && controller.multiSelection.length > 1
              ? 'Frame Duration · ${controller.multiSelection.length} frames'
              : 'Frame Duration',
        ),
        PanelSlider(
          value: duration.toDouble(),
          min: 20,
          max: 1500,
          leading: PanelIconButton(
            icon: Icons.remove_rounded,
            size: 32,
            iconSize: 16,
            onTap: () => controller.setFrameDuration(duration - 10),
          ),
          trailing: PanelIconButton(
            icon: Icons.add_rounded,
            size: 32,
            iconSize: 16,
            onTap: () => controller.setFrameDuration(duration + 10),
          ),
          valueLabel: '${(duration / 1000).toStringAsFixed(2)} sec',
          onChanged: (double value) => controller.setFrameDuration(value.round(), history: false),
          onChangeEnd: (double value) => controller.setFrameDuration(value.round()),
        ),
        const PanelHelper('Set how long this frame shows in the GIF.'),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: ColoredBox(
            color: AppColors.divider,
            child: SizedBox(height: 1, width: double.infinity),
          ),
        ),
        PanelToggleRow(
          title: 'Select Multiple',
          subtitle: 'Tap multiple frames to edit them together.',
          value: controller.multiSelect,
          onChanged: controller.setMultiSelect,
        ),
      ],
    );
  }
}
