import 'package:flutter/material.dart';

import '../../../core/gif/edit_state.dart';
import '../../../utils/app_feedback.dart';
import '../editor_controller.dart';
import '../widgets/panel_kit.dart';

class CropPanel extends StatelessWidget {
  const CropPanel({super.key, required this.controller, required this.onApply});

  final EditorController controller;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final CropSettings crop = controller.document.crop;

    void chooseAspect(CropAspect aspect) {
      if (aspect.id == 'original') {
        controller.updateCrop(
          crop.copyWith(rect: const Rect.fromLTRB(0, 0, 1, 1), aspectId: aspect.id, locked: false),
        );
        return;
      }
      if (aspect.ratio == null) {
        controller.updateCrop(crop.copyWith(aspectId: aspect.id, locked: false));
        return;
      }
      controller.updateCrop(
        crop.copyWith(
          rect: CropSettings.fitAspect(aspect.ratio!, controller.document.rotatedSize),
          aspectId: aspect.id,
          locked: true,
        ),
      );
    }

    return PanelShell(
      title: 'Crop',
      footer: Row(
        children: <Widget>[
          PanelSecondaryButton(label: 'Reset', onTap: controller.resetCrop),
          const SizedBox(width: 10),
          Expanded(
            child: PanelPrimaryButton(
              label: 'Apply',
              onTap: () {
                AppFeedback.select();
                onApply();
              },
            ),
          ),
        ],
      ),
      children: <Widget>[
        PanelChipRow<CropAspect>(
          values: CropAspect.all,
          labelOf: (CropAspect a) => a.label,
          isSelected: (CropAspect a) => a.id == crop.aspectId,
          onSelect: chooseAspect,
        ),
        const PanelLabel('Rotation'),
        Row(
          children: <Widget>[
            PanelIconButton(icon: Icons.rotate_left_rounded, onTap: () => controller.rotate(-1)),
            Expanded(
              child: Center(child: PanelValuePill(label: '${crop.degrees}°')),
            ),
            PanelIconButton(icon: Icons.rotate_right_rounded, onTap: () => controller.rotate(1)),
          ],
        ),
      ],
    );
  }
}
